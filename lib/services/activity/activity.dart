/// Barrel: активность (лента следов учётки + списания по `start`).
///
/// **Куда смотреть при новом похожем функционале**
/// - Общее (брать из `core`): `mapWithConcurrency`, `nextLookbackRange` /
///   `mergeUniqueBy`, `NearEndScrollListener`.
/// - Domain Activity: `activity_author` («это я?»), `activity_queries`,
///   `activity_changelog_filter`, `activity_days_builder`.
/// - Оркестрация двухфазная: [ActivityService.loadWorklogBase] (быстрый UI) →
///   [ActivityService.enrichWithChangelog]; [ActivityService.loadRange] — сразу
///   полный chunk без partial.
/// - UI ленты: `features/browse` (providers + panel).
library;

export 'activity_author.dart';
export 'activity_changelog_filter.dart';
export 'activity_days_builder.dart';
export 'activity_models.dart';
export 'activity_queries.dart';
export 'activity_service.dart';
