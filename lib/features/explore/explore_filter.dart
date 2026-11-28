/// The 지도 tab's filter rules (CourseMapTab.tsx filtered · unlocated ·
/// shown) as pure functions so they can be tested against the web cases.
library;

import '../../models/course_place.dart';
import '../../models/hub.dart';
import '../../stores/place_query.dart';
import 'place_search.dart';

/// BadgeFilter — 'pop' | CourseBadge | 'marked' | null.
sealed class BadgeFilter {
  const BadgeFilter();
  static const pop = _Pop();
  static const marked = _Marked();
  static BadgeFilter of(CourseBadge b) => BadgeKey(b);

  /// The chip key ('pop', 'unesco' …, 'marked').
  String get key;

  @override
  bool operator ==(Object other) => other is BadgeFilter && other.key == key;
  @override
  int get hashCode => key.hashCode;
}

class _Pop extends BadgeFilter {
  const _Pop();
  @override
  String get key => 'pop';
}

class _Marked extends BadgeFilter {
  const _Marked();
  @override
  String get key => 'marked';
}

class BadgeKey extends BadgeFilter {
  const BadgeKey(this.badge);
  final CourseBadge badge;
  @override
  String get key => badge.name;
}

/// BADGE_CHIPS — the second chip row, in the web order.
final List<({BadgeFilter key, String label})> badgeChips = [
  (key: BadgeFilter.pop, label: '인기 관광지'),
  (key: BadgeFilter.of(CourseBadge.unesco), label: '유네스코'),
  (key: BadgeFilter.of(CourseBadge.k100), label: '한국관광 100선'),
  (key: BadgeFilter.of(CourseBadge.drama), label: '드라마 배경'),
  (key: BadgeFilter.of(CourseBadge.bf), label: '열린관광지'),
  (key: BadgeFilter.of(CourseBadge.bfj), label: '무장애 여행지'),
  (key: BadgeFilter.marked, label: '관심'),
];

/// Hub-kind toggles (오름·캠핑·숙박·충전소·주유소).
const hubKindLabels = <HubKind, String>{
  HubKind.oreum: '오름',
  HubKind.camping: '캠핑',
  HubKind.lodging: '숙박',
  HubKind.charging: '충전소',
  HubKind.fuel: '주유소',
};

/// List paging: 10 rows, then +60 per tap.
const pageFirst = 10, pageMore = 60;

/// The current filter state of the tab.
class ExploreFilter {
  const ExploreFilter({
    this.cat,
    this.hubKind,
    this.badge,
    this.q = '',
    this.ai,
    this.marks = const [],
  });

  /// null = 전체.
  final CourseCat? cat;
  final HubKind? hubKind;
  final BadgeFilter? badge;
  final String q;
  final PlaceSearchResult? ai;
  final List<String> marks;

  /// fitResultsKey — `${q}|${cat}|${hubKind}|${badge}` ('all' for no cat).
  String get fitKey =>
      '$q|${cat?.name ?? 'all'}|${hubKind?.name ?? ''}|${badge?.key ?? ''}';
}

/// The badge part of the predicate: pop = popRank != null, marked =
/// bookmarks, drama = p.drama != null (85 places, not only the 11 badges),
/// otherwise the badge list.
bool matchesBadge(CoursePlace p, BadgeFilter? badge, List<String> marks) =>
    switch (badge) {
      null => true,
      _Pop() => p.popRank != null && p.popRank != 0,
      _Marked() => marks.contains(p.id),
      BadgeKey(badge: CourseBadge.drama) => p.drama != null,
      BadgeKey(:final badge) => p.badges.contains(badge),
    };

/// The category part: a category chip never shows fuel stations (fuel uses
/// cat 'activity' but belongs to 주유소).
bool matchesCat(CoursePlace p, CourseCat? cat) =>
    cat == null || (p.hub?.kind != HubKind.fuel && p.cat == cat);

/// filtered — the places on the map and in the list.
List<CoursePlace> filterPlaces(List<CoursePlace> places, ExploreFilter f) {
  final ai = f.ai;
  final aiIds = ai == null
      ? const <String>{}
      : {for (final h in ai.results) h.id};
  final candidates = ai == null
      ? places
      : places
            .where((p) => aiIds.contains(p.id) || matchesPlaceQuery(p, f.q))
            .toList();
  return candidates
      .where(
        (p) =>
            matchesCat(p, f.cat) &&
            matchesHubKind(p, f.hubKind) &&
            matchesBadge(p, f.badge, f.marks) &&
            (ai != null || matchesPlaceQuery(p, f.q)),
      )
      .toList();
}

/// shown — AI results in server order; 드라마 배경 by drama.order; otherwise
/// the server (score) order.
List<CoursePlace> orderShown(List<CoursePlace> filtered, ExploreFilter f) {
  final ai = f.ai;
  if (ai != null) {
    final order = {
      for (var i = 0; i < ai.results.length; i++) ai.results[i].id: i,
    };
    final indexed = [
      for (var i = 0; i < filtered.length; i++) (i, filtered[i]),
    ];
    indexed.sort((a, b) {
      final c = (order[a.$2.id] ?? 1000000).compareTo(
        order[b.$2.id] ?? 1000000,
      );
      return c != 0 ? c : a.$1.compareTo(b.$1);
    });
    return [for (final e in indexed) e.$2];
  }
  if (f.badge == BadgeFilter.of(CourseBadge.drama)) {
    final indexed = [
      for (var i = 0; i < filtered.length; i++) (i, filtered[i]),
    ];
    indexed.sort((a, b) {
      final c = (a.$2.drama?.order ?? 999).compareTo(b.$2.drama?.order ?? 999);
      return c != 0 ? c : a.$1.compareTo(b.$1);
    });
    return [for (final e in indexed) e.$2];
  }
  return filtered;
}

/// unlocated — address-only Hub records that match the filter (never with a
/// badge filter; category chips map stay→lodging, activity→charging,
/// heal→oreum/camping).
List<HubRecord> unlocatedRecords({
  required Iterable<HubRecord> records,
  required Map<String, CoursePlace> resolved,
  required Set<String> locatedIds,
  required ExploreFilter f,
}) {
  if (f.badge != null) return const [];
  bool catOk(HubRecord r) => switch (f.cat) {
    null => true,
    CourseCat.stay => r.apiKind == HubKind.lodging,
    CourseCat.activity => r.apiKind == HubKind.charging,
    CourseCat.heal =>
      r.apiKind == HubKind.oreum || r.apiKind == HubKind.camping,
    _ => false,
  };
  return records
      .where(
        (r) =>
            !resolved.containsKey(r.id) &&
            !locatedIds.contains(r.id) &&
            (f.hubKind == null || r.apiKind == f.hubKind) &&
            catOk(r) &&
            matchesPlaceQuery(r, f.q),
      )
      .toList();
}

/// Ids already on the map (place ids plus their Hub record ids).
Set<String> locatedIdsOf(Iterable<CoursePlace> places) => {
  for (final p in places) ...[p.id, ?p.hub?.recordId],
};

/// The silent auto-locate batch: a query of ≥ 2 characters and at most 5
/// locatable, not-yet-failed records — '' means nothing to do.
String pendingLocateKey(
  String q,
  List<HubRecord> unlocated,
  Map<String, String> errors,
) {
  final pending = unlocated
      .where((r) => hubRecordCanLocate(r) && (errors[r.id] ?? '').isEmpty)
      .toList();
  return q.trim().length >= 2 && pending.length <= 5
      ? pending.map((r) => r.id).join(',')
      : '';
}

/// Category chip counts — over all merged places (fuel included, like the web).
Map<CourseCat, int> catCounts(Iterable<CoursePlace> places) {
  final m = <CourseCat, int>{};
  for (final p in places) {
    m[p.cat] = (m[p.cat] ?? 0) + 1;
  }
  return m;
}
