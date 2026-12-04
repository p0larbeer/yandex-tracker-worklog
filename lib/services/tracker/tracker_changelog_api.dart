import 'dart:convert';

import '../../core/config/app_settings.dart';
import '../../models/issue_changelog_entry.dart';
import 'tracker_api_exception.dart';
import 'tracker_http.dart';

/// История изменений задачи (`issues/{key}/changelog`).
class TrackerChangelogApi {
  TrackerChangelogApi(this._http);

  final TrackerHttp _http;

  /// GET /v3/issues/{issueKey}/changelog — свежие события первыми (`sort=desc`).
  ///
  /// Пагинация по `id` последнего события страницы (Link+desc в API ненадёжен).
  /// Если задан [stopBefore], остановка когда самое старое событие страницы
  /// уже раньше этой границы (покрыли окно интереса).
  Future<List<IssueChangelogEntry>> listChangelog(
    AppSettings settings,
    String issueKey, {
    int perPage = 50,
    int maxPages = 4,
    DateTime? stopBefore,
  }) async {
    final key = issueKey.trim();
    if (key.isEmpty) return const [];

    final all = <IssueChangelogEntry>[];
    String? afterId;

    for (var page = 0; page < maxPages; page++) {
      final params = <String, String>{
        'perPage': '$perPage',
        'sort': 'desc',
        'id': ?afterId,
      };
      final uri = Uri.parse(
        '${TrackerHttp.baseUrl}/issues/${Uri.encodeComponent(key)}/changelog',
      ).replace(queryParameters: params);

      final response = await _http.execute(
        _http.client.get(uri, headers: _http.headers(settings)),
      );
      if (response.statusCode != 200) {
        throw TrackerApiException(
          statusCode: response.statusCode,
          body: response.body,
        );
      }
      final decoded = jsonDecode(response.body);
      final batch = IssueChangelogEntry.listFromJson(decoded);
      if (batch.isEmpty) break;

      all.addAll(batch);

      final oldest = batch.last.updatedAt;
      if (stopBefore != null && oldest.isBefore(stopBefore)) {
        break;
      }
      if (batch.length < perPage) break;
      afterId = batch.last.id;
      if (afterId.isEmpty) break;
    }

    return all;
  }
}
