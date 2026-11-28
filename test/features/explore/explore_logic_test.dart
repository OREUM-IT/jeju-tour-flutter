// clusterPlaces vs the web TS function (fixtures/clusters.json was produced
// by running client/features/course/map-clusters.ts in Node 24 over the
// 2026-11-24 /api/course/places + /api/course/catalogue/charging snapshot)
// and the 지도 tab filter predicate on the real catalogue.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/explore/explore_filter.dart';
import 'package:jeju_tour_flutter/features/explore/map_clusters.dart';
import 'package:jeju_tour_flutter/features/explore/place_search.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';
import 'package:jeju_tour_flutter/models/hub.dart';

CoursePlace _pt(String id, double lat, double lon) => CoursePlace(
  id: id,
  name: id,
  lat: lat,
  lon: lon,
  cat: CourseCat.sea,
  zone: 'JC',
);

void main() {
  group('clusterPlaces', () {
    final fx =
        jsonDecode(
              File(
                'test/features/explore/fixtures/clusters.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>;
    final points = [
      for (final p in fx['points'] as List)
        _pt(p[0] as String, (p[1] as num).toDouble(), (p[2] as num).toDouble()),
    ];

    test('fixture covers places + the charging catalogue', () {
      expect(points.length, greaterThan(4000));
      expect((fx['expected'] as List).length, greaterThanOrEqualTo(3));
    });

    for (final e in (fx['expected'] as List).cast<Map<String, dynamic>>()) {
      test('same groups as the TS function — ${e['name']}', () {
        final b = e['bounds'] as Map<String, dynamic>?;
        final r = clusterPlaces(
          points,
          (e['zoom'] as num).toDouble(),
          e['selectedId'] as String?,
          bounds: b == null
              ? null
              : MapBounds(
                  north: (b['north'] as num).toDouble(),
                  south: (b['south'] as num).toDouble(),
                  east: (b['east'] as num).toDouble(),
                  west: (b['west'] as num).toDouble(),
                ),
          max: (e['max'] as num?)?.toInt() ?? maxPins,
        );
        expect(r.length, e['groups']);
        final sizes = r.map((g) => g.places.length).toList()
          ..sort((a, b) => b.compareTo(a));
        expect(sizes, (e['sizes'] as List).cast<int>());
        expect(r.fold<int>(0, (s, g) => s + g.places.length), e['members']);
      });
    }

    test('never more than max markers (selected kept apart)', () {
      for (final z in [8.0, 12.0, 16.0, 19.0, 22.0]) {
        final r = clusterPlaces(points, z, points[7].id);
        expect(r.length, lessThanOrEqualTo(maxPins));
        expect(r.last.places.single.id, points[7].id);
        expect(
          r
              .take(r.length - 1)
              .any((g) => g.places.any((p) => p.id == points[7].id)),
          isFalse,
        );
      }
    });

    test('coincident points stay one group and count as same spot', () {
      final r = clusterPlaces(
        [_pt('a', 33.5, 126.5), _pt('b', 33.5, 126.5), _pt('c', 33.2, 126.2)],
        21,
        null,
      );
      final pair = r.firstWhere((g) => g.places.length == 2);
      expect(sameSpot(pair), isTrue);
    });

    test('points without coordinates are skipped', () {
      final r = clusterPlaces(
        [_pt('a', double.nan, double.nan), _pt('b', 33.5, 126.5)],
        10,
        'a',
      );
      expect(r.single.places.single.id, 'b');
    });
  });

  group('filter predicate (web cases)', () {
    final fx =
        jsonDecode(
              File(
                'test/features/explore/fixtures/places.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>;
    final places = CoursePlace.listFrom(fx['places']);

    test('category filters exclude fuel stations (cat activity)', () {
      final fuel = places.where((p) => p.hub?.kind == HubKind.fuel).toList();
      expect(fuel, isNotEmpty);
      expect(fuel.every((p) => p.cat == CourseCat.activity), isTrue);
      final act = filterPlaces(
        places,
        const ExploreFilter(cat: CourseCat.activity),
      );
      expect(act.length, 68);
      expect(act.any((p) => p.hub?.kind == HubKind.fuel), isFalse);
      // 전체 keeps them; the 주유소 toggle finds them.
      expect(filterPlaces(places, const ExploreFilter()).length, places.length);
      expect(
        filterPlaces(places, const ExploreFilter(hubKind: HubKind.fuel)).length,
        fuel.length,
      );
      // Chip counts include fuel (web quirk).
      expect(catCounts(places)[CourseCat.activity], 108);
    });

    test('드라마 배경 = p.drama != null (85), ordered by drama.order', () {
      final f = ExploreFilter(badge: BadgeFilter.of(CourseBadge.drama));
      final r = filterPlaces(places, f);
      expect(r.length, 85);
      expect(
        places.where((p) => p.badges.contains(CourseBadge.drama)).length,
        11,
      );
      final shown = orderShown(r, f);
      for (var i = 1; i < shown.length; i++) {
        expect(
          shown[i - 1].drama!.order,
          lessThanOrEqualTo(shown[i].drama!.order),
        );
      }
    });

    test('인기 관광지 = popRank != null', () {
      final r = filterPlaces(
        places,
        const ExploreFilter(badge: BadgeFilter.pop),
      );
      expect(r.length, 100);
      expect(r.every((p) => p.popRank != null), isTrue);
    });

    test('관심 = bookmarks', () {
      final marks = [places[3].id, places[10].id, 'gone'];
      final r = filterPlaces(
        places,
        ExploreFilter(badge: BadgeFilter.marked, marks: marks),
      );
      expect(r.map((p) => p.id), [places[3].id, places[10].id]);
    });

    test('other badges use the badge list', () {
      final r = filterPlaces(
        places,
        ExploreFilter(badge: BadgeFilter.of(CourseBadge.unesco)),
      );
      expect(r.length, 9);
    });

    test('an AI result keeps the server order and its ids', () {
      final ai = PlaceSearchResult.fromJson({
        'engine': 'gemini',
        'results': [
          {'id': places[20].id, 'reason': 'r1'},
          {'id': places[5].id, 'reason': '', 'semantic': true},
        ],
      });
      final f = ExploreFilter(ai: ai, q: 'zzzz-no-match');
      final r = orderShown(filterPlaces(places, f), f);
      expect(r.map((p) => p.id), [places[20].id, places[5].id]);
      expect(ai.semanticIds, {places[5].id});
      expect(ai.reasons, {places[20].id: 'r1'});
    });

    test('unlocated records: no badge, category mapping, query', () {
      HubRecord rec(String id, HubKind k, String name) => HubRecord(
        id: id,
        kind: k.name,
        name: name,
        source: 's',
        address: '제주시 1',
        asOf: '2026',
        apiKind: k,
      );
      final records = [
        rec('hub-lodging-1', HubKind.lodging, '바다 펜션'),
        rec('hub-charging-1', HubKind.charging, '충전소'),
        rec('hub-oreum-1', HubKind.oreum, '새별오름'),
      ];
      List<String> ids(ExploreFilter f) => unlocatedRecords(
        records: records,
        resolved: const {},
        locatedIds: const {},
        f: f,
      ).map((r) => r.id).toList();
      expect(ids(const ExploreFilter()).length, 3);
      expect(ids(const ExploreFilter(cat: CourseCat.stay)), ['hub-lodging-1']);
      expect(ids(const ExploreFilter(cat: CourseCat.activity)), [
        'hub-charging-1',
      ]);
      expect(ids(const ExploreFilter(cat: CourseCat.heal)), ['hub-oreum-1']);
      expect(ids(const ExploreFilter(cat: CourseCat.sea)), isEmpty);
      expect(ids(const ExploreFilter(badge: BadgeFilter.pop)), isEmpty);
      expect(ids(const ExploreFilter(q: '펜션')), ['hub-lodging-1']);
    });

    test('silent auto-locate only for ≤ 5 records and q ≥ 2', () {
      HubRecord rec(int i) => HubRecord(
        id: 'hub-oreum-$i',
        kind: 'oreum',
        name: 'x',
        source: 's',
        address: '주소',
        asOf: '',
        apiKind: HubKind.oreum,
      );
      final five = [for (var i = 0; i < 5; i++) rec(i)];
      expect(pendingLocateKey('오름', five, const {}), isNotEmpty);
      expect(pendingLocateKey('오', five, const {}), isEmpty);
      expect(pendingLocateKey('오름', [...five, rec(9)], const {}), isEmpty);
      expect(
        pendingLocateKey('오름', five, {'hub-oreum-0': '실패'}).split(',').length,
        4,
      );
    });
  });
}
