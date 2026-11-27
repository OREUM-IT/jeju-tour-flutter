/// AI 검색 — POST /api/course/search {q, locale} (PlaceSearchResult).
library;

import '../../core/api/api_client.dart';
import '../../models/course_place.dart';
import '../../models/json.dart';

class PlaceSearchIntent {
  const PlaceSearchIntent(this.raw);
  final JsonMap raw;
  List<CourseCat> get cats => asList(raw['cats'])
      .map((c) => enumByName(CourseCat.values, c))
      .whereType<CourseCat>()
      .toList();
  List<String> get zones => asStrings(raw['zones']);
  bool? get indoor => asBoolOrNull(raw['indoor']);
  bool get nature => asBool(raw['nature']);
  List<CourseBadge> get badges => asList(raw['badges'])
      .map((b) => enumByName(CourseBadge.values, b))
      .whereType<CourseBadge>()
      .toList();
  List<String> get keywords => asStrings(raw['keywords']);
  bool get accessible => asBool(raw['accessible']);
}

class PlaceSearchHit {
  const PlaceSearchHit(this.id, this.reason, this.semantic);
  final String id;
  final String reason;
  final bool semantic;
}

class PlaceSearchResult {
  const PlaceSearchResult(this.raw, this.results);
  final JsonMap raw;
  final List<PlaceSearchHit> results;

  /// 'gemini' | 'keyword'.
  String get engine => asString(raw['engine']);
  String get summary => asString(raw['summary']);
  PlaceSearchIntent get intent => PlaceSearchIntent(asMap(raw['intent']));

  factory PlaceSearchResult.fromJson(Object? json) {
    final m = asMap(json);
    return PlaceSearchResult(m, [
      for (final h in asMaps(m['results']))
        if (asText(h['id']) != null)
          PlaceSearchHit(
            asString(h['id']),
            asString(h['reason']),
            h['semantic'] == true,
          ),
    ]);
  }

  /// id → reason (empty reasons dropped).
  Map<String, String> get reasons => {
    for (final h in results)
      if (h.reason.isNotEmpty) h.id: h.reason,
  };
  Set<String> get semanticIds => {
    for (final h in results)
      if (h.semantic) h.id,
  };
}

/// runAi — only from the button; the client requires a trimmed length ≥ 2.
Future<PlaceSearchResult> searchPlaces(
  ApiClient api,
  String q,
  String locale, {
  CancelToken? cancel,
}) async => PlaceSearchResult.fromJson(
  await api.post('/course/search', {
    'q': q.trim(),
    'locale': locale,
  }, cancel: cancel),
);
