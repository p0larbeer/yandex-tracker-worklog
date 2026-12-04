import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_settings.dart';
import '../../core/config/settings_providers.dart';
import '../../core/utils/date_lookback.dart';
import '../../services/activity/activity.dart';
import '../../services/tracker_api.dart';
import '../../services/worklog_service.dart';
import '../worklog/worklog_pending.dart';

final activityServiceProvider = Provider<ActivityService>((ref) {
  return ActivityService(
    ref.watch(trackerApiProvider),
    ref.watch(worklogServiceProvider),
  );
});

class ActivityFeedState {
  const ActivityFeedState({
    required this.days,
    required this.loadedFrom,
    required this.loadedTo,
    this.loadingMore = false,
    this.enriching = false,
    this.hasMore = true,
    this.error,
  });

  final List<ActivityDayGroup> days;

  /// Самый старый загруженный календарный день (включительно).
  final DateTime loadedFrom;

  /// Самый новый загруженный календарный день (включительно).
  final DateTime loadedTo;

  final bool loadingMore;

  /// Фоновая догрузка changelog поверх уже показанных списаний.
  final bool enriching;
  final bool hasMore;
  final Object? error;

  ActivityFeedState copyWith({
    List<ActivityDayGroup>? days,
    DateTime? loadedFrom,
    DateTime? loadedTo,
    bool? loadingMore,
    bool? enriching,
    bool? hasMore,
    Object? error,
    bool clearError = false,
  }) {
    return ActivityFeedState(
      days: days ?? this.days,
      loadedFrom: loadedFrom ?? this.loadedFrom,
      loadedTo: loadedTo ?? this.loadedTo,
      loadingMore: loadingMore ?? this.loadingMore,
      enriching: enriching ?? this.enriching,
      hasMore: hasMore ?? this.hasMore,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class ActivityFeedNotifier extends AsyncNotifier<ActivityFeedState> {
  static const _maxLookbackDays = 365;

  /// Отмена устаревшего enrich после refresh / dispose.
  int _epoch = 0;
  int _enrichInFlight = 0;

  @override
  Future<ActivityFeedState> build() async {
    ref.watch(worklogRevisionProvider);
    ref.watch(pendingWorklogsProvider);
    ref.onDispose(() => _epoch++);
    return _loadInitial();
  }

  Future<ActivityFeedState> _loadInitial() async {
    final settings = await ref.read(settingsProvider.future);
    if (!settings.isConfigured) {
      throw const ActivityNotConfiguredException();
    }
    if (settings.login.trim().isEmpty) {
      throw const ActivityAuthorRequiredException();
    }

    final today = calendarDayKey(DateTime.now());
    final page = nextLookbackRange(
      anchorTo: today,
      pageDays: ActivityService.pageDays,
      maxLookbackDays: _maxLookbackDays,
    )!;
    final pending = ref.read(pendingWorklogsProvider);
    final service = ref.read(activityServiceProvider);

    final base = await service.loadWorklogBase(
      settings,
      rangeStart: page.rangeStart,
      rangeEnd: page.rangeEnd,
      pending: pending,
    );

    final epoch = ++_epoch;
    unawaited(_enrichRange(epoch: epoch, settings: settings, base: base));

    return ActivityFeedState(
      days: base.chunk.days,
      loadedFrom: page.rangeStart,
      loadedTo: page.rangeEnd,
      hasMore: page.hasMore,
      enriching: true,
    );
  }

  Future<void> refresh() async {
    _epoch++;
    state = await AsyncValue.guard(_loadInitial);
  }

  Future<void> loadMore() async {
    final current = state.asData?.value;
    if (current == null || current.loadingMore || !current.hasMore) return;

    final settings = ref.read(settingsProvider).asData?.value;
    if (settings == null || !settings.isConfigured) return;

    state = AsyncData(
      current.copyWith(loadingMore: true, clearError: true),
    );

    try {
      final page = nextLookbackRange(
        anchorTo: current.loadedTo,
        loadedFrom: current.loadedFrom,
        pageDays: ActivityService.pageDays,
        maxLookbackDays: _maxLookbackDays,
      );
      if (page == null) {
        state = AsyncData(
          current.copyWith(loadingMore: false, hasMore: false),
        );
        return;
      }

      final pending = ref.read(pendingWorklogsProvider);
      final service = ref.read(activityServiceProvider);
      final base = await service.loadWorklogBase(
        settings,
        rangeStart: page.rangeStart,
        rangeEnd: page.rangeEnd,
        pending: pending,
      );

      final latest = state.asData?.value ?? current;
      final days = mergeUniqueBy(
        [...latest.days, ...base.chunk.days],
        (g) => calendarDayKey(g.day),
      );

      state = AsyncData(
        ActivityFeedState(
          days: days,
          loadedFrom: page.rangeStart,
          loadedTo: latest.loadedTo,
          loadingMore: false,
          enriching: true,
          hasMore: page.hasMore,
        ),
      );

      unawaited(
        _enrichRange(epoch: _epoch, settings: settings, base: base),
      );
    } catch (e) {
      final latest = state.asData?.value ?? current;
      state = AsyncData(
        latest.copyWith(loadingMore: false, error: e),
      );
    }
  }

  Future<void> _enrichRange({
    required int epoch,
    required AppSettings settings,
    required ActivityRangeBase base,
  }) async {
    _enrichInFlight++;
    try {
      final chunk = await ref
          .read(activityServiceProvider)
          .enrichWithChangelog(settings, base);
      if (epoch != _epoch) return;

      final current = state.asData?.value;
      if (current == null) return;

      final from = base.fromDay;
      final to = base.toDay;
      final outside = current.days.where((g) {
        final d = calendarDayKey(g.day);
        return d.isBefore(from) || d.isAfter(to);
      });

      final days = mergeUniqueBy(
        [...chunk.days, ...outside],
        (g) => calendarDayKey(g.day),
      )..sort((a, b) => b.day.compareTo(a.day));

      state = AsyncData(
        current.copyWith(
          days: days,
          enriching: _enrichInFlight > 1,
          clearError: true,
        ),
      );
    } catch (e) {
      if (epoch != _epoch) return;
      final current = state.asData?.value;
      if (current == null) return;
      state = AsyncData(
        current.copyWith(
          enriching: _enrichInFlight > 1,
          error: e,
        ),
      );
    } finally {
      _enrichInFlight--;
    }
  }
}

final activityFeedProvider =
    AsyncNotifierProvider.autoDispose<ActivityFeedNotifier, ActivityFeedState>(
  ActivityFeedNotifier.new,
);

String activityErrorMessage(Object error) {
  if (error is ActivityNotConfiguredException ||
      error is ActivityAuthorRequiredException ||
      error is WorklogAuthorRequiredException) {
    return 'Сначала настройте подключение к Tracker '
        '(токен, организация и логин).';
  }
  return userFacingErrorMessage(error);
}

class ActivityNotConfiguredException implements Exception {
  const ActivityNotConfiguredException();
}

class ActivityAuthorRequiredException implements Exception {
  const ActivityAuthorRequiredException();
}
