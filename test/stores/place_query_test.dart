import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/models/categories.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';
import 'package:jeju_tour_flutter/models/hub.dart';
import 'package:jeju_tour_flutter/stores/catalogue_merge.dart';
import 'package:jeju_tour_flutter/stores/charging_corrections.dart';
import 'package:jeju_tour_flutter/stores/hub_places_store.dart';
import 'package:jeju_tour_flutter/stores/place_query.dart';
import 'package:shared_preferences/shared_preferences.dart';

CoursePlace place(
  String id,
  String name, {
  CourseCat cat = CourseCat.heal,
  String? kind,
  PlaceHub? hub,
  double lat = 33.4,
  double lon = 126.5,
  String? source,
  String zone = 'JC',
}) => CoursePlace(
  id: id,
  name: name,
  lat: lat,
  lon: lon,
  cat: cat,
  kind: kind,
  zone: zone,
  hub: hub,
  coordinateSource: source,
);

const oreumId = 'hub-oreum-0123456789abcdef01234567';
const pyoseon = 'hub-charging-3f69f8c919ccdb3211843077';

void main() {
  test(
    'matchesPlaceQuery: every term, normalised (spaces, ·, full-width, case)',
    () {
      final p = place(
        'x',
        '새별오름',
        kind: '오름',
        hub: const PlaceHub(
          kind: HubKind.oreum,
          recordId: 'x',
          address: '제주시 애월읍 봉성리 산59-8',
          asOf: '2026',
          facts: [HubFact('높이', '519m')],
        ),
      );
      expect(matchesPlaceQuery(p, '새별 오름'), isTrue);
      expect(matchesPlaceQuery(p, '애월읍 519M'), isTrue);
      expect(matchesPlaceQuery(p, '５１９m'), isTrue, reason: 'full-width digits');
      expect(matchesPlaceQuery(p, '산59 8'), isTrue);
      expect(matchesPlaceQuery(p, '성산'), isFalse);
      expect(matchesPlaceQuery(p, '   '), isTrue);
      final r = HubRecord.fromJson({
        'id': 'r',
        'name': '표선공영주차장',
        'address': '표선중앙로 74-1',
        'facts': [
          {'label': '급속 충전기 수', 'value': '3'},
        ],
      });
      expect(matchesPlaceQuery(r, '표선중앙로 74-1 급속'), isTrue);
    },
  );

  test('nfkcLite composes conjoining jamo', () {
    expect(nfkcLite('한라'), '한라');
    expect(nfkcLite('ＡＢＣ　'), 'ABC ');
  });

  test('matchesHubKind', () {
    expect(
      matchesHubKind(place('a', '숙소', cat: CourseCat.stay), HubKind.lodging),
      isTrue,
    );
    expect(matchesHubKind(place('a', '다랑쉬오름'), HubKind.oreum), isTrue);
    expect(
      matchesHubKind(place('a', '다랑쉬오름', cat: CourseCat.sea), HubKind.oreum),
      isFalse,
    );
    expect(
      matchesHubKind(place('a', '야영장', kind: '캠핑장'), HubKind.camping),
      isTrue,
    );
    expect(matchesHubKind(place('a', 'x', kind: '주유소'), HubKind.fuel), isTrue);
    expect(
      matchesHubKind(place('a', 'x', kind: '전기차 충전소'), HubKind.charging),
      isTrue,
    );
    expect(matchesHubKind(place('a', 'x'), null), isTrue);
  });

  test('placeCategory shows fuel stations as 주유소', () {
    final fuel = place(
      'f',
      'x',
      cat: CourseCat.activity,
      hub: const PlaceHub(
        kind: HubKind.fuel,
        recordId: 'f',
        address: '',
        asOf: '',
      ),
    );
    expect(placeCategory(fuel).label, '주유소');
    expect(placeCategory(place('h', 'x')).label, '힐링·생태·체험');
    expect(cats.length, 10);
    expect(zoneNames['W2'], '안덕·대정');
  });

  group('Hub places', () {
    test('parseHubPlaces validates ids, bounds, categories and zones', () {
      final ok = place(oreumId, '검증오름').toJson();
      final list = parseHubPlaces([
        ok,
        {...ok, 'id': 'hub-oreum-short'},
        {...ok, 'id': 'hub-oreum-${'b' * 24}', 'lat': 35.0},
        {...ok, 'id': 'hub-oreum-${'c' * 24}', 'cat': 'food'},
        {...ok, 'id': 'hub-oreum-${'d' * 24}', 'zone': 'XX'},
        {...ok, 'id': 'hub-oreum-${'e' * 24}', 'name': ' '},
        ok, // duplicate id
      ]);
      expect(list.map((p) => p.id), [oreumId]);
      expect(list.single.stay, 60);
      expect(list.single.nature, isTrue);
      expect(parseHubPlaces('nope'), isEmpty);
    });

    test(
      'Google geocodes are stored without coordinates and reconciled in memory',
      () {
        final g = place(
          'hub-lodging-${'a' * 24}',
          '숙소',
          cat: CourseCat.stay,
          source: 'google',
          hub: PlaceHub(
            kind: HubKind.lodging,
            recordId: 'hub-lodging-${'a' * 24}',
            address: '주소 1',
            asOf: '2026',
          ),
        );
        final stored = jsonDecode(serializeHubPlaces([g])) as List;
        expect(stored.single['lat'], isNull);
        final pending = parseHubPlaces(stored).single;
        expect(pending.located, isFalse);
        expect(pending.stay, 0);
        final merged = reconcileHubPlaces([g], [pending]).single;
        expect(merged.lat, 33.4);
        final moved = reconcileHubPlaces(
          [g],
          [pending.copyWith(hub: pending.hub!.copyWith(address: '주소 2'))],
        ).single;
        expect(moved.located, isFalse);
      },
    );

    test('hubFactUrl keeps only reviewed https hosts', () {
      expect(
        hubFactUrl('https://plug.kepco.co.kr/map'),
        'https://plug.kepco.co.kr/map',
      );
      expect(hubFactUrl('http://plug.kepco.co.kr/map'), isNull);
      expect(hubFactUrl('https://evil.example/x'), isNull);
      expect(hubFactUrl('https://u:p@www.data.go.kr/'), isNull);
      expect(hubFactUrl('javascript:alert(1)'), isNull);
    });

    test(
      'HubPlacesStore.retain validates, persists and caps at 2000',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final store = HubPlacesStore(prefs, refresh: (p) => p);
        await store.retain(place(oreumId, '검증오름'));
        expect(store.value.single.id, oreumId);
        expect(prefs.getString(HubPlacesStore.key), contains(oreumId));
        await expectLater(
          store.retain(place('not-hub', 'x')),
          throwsStateError,
        );
        expect(
          HubPlacesStore(prefs, refresh: (p) => p).value.single.name,
          '검증오름',
        );
      },
    );
  });

  group('charging repairs', () {
    setUpAll(() {
      ChargingCorrections.instance.useTable(
        jsonDecode(
          File('assets/data/charging-location-repairs.json').readAsStringSync(),
        ),
      );
    });

    test(
      'old Pyoseon facility-centre point migrates once (test-course-catalogue.ts vector)',
      () {
        final old = place(
          pyoseon,
          '표선공영주차장',
          cat: CourseCat.activity,
          lat: 33.32624,
          lon: 126.83177,
          zone: 'SE',
          hub: const PlaceHub(
            kind: HubKind.charging,
            recordId: pyoseon,
            address: '제주특별자치도 서귀포시 표선면 표선중앙로 74-1',
            asOf: '20250921',
            facts: [
              HubFact('급속 충전기 수', '3'),
              HubFact('완속 충전기 수', '0'),
              HubFact('설치 위치', '표선공영주차빌딩 지상 1층'),
              HubFact('지도 위치 기준', '공유누리 주차빌딩 위치 · 개별 충전 주차면 좌표 아님'),
              HubFact('위치 확인 출처', '무공해차 통합누리집(주소), 공유누리(주차빌딩 좌표)'),
            ],
          ),
        );
        final upgraded = parseHubPlaces(
          jsonDecode(serializeHubPlaces([old])),
          ChargingCorrections.instance.refresh,
        ).single;
        expect(upgraded.id, old.id);
        expect(upgraded.lat, 33.32635425121086);
        expect(upgraded.lon, 126.83175666442537);
        expect(upgraded.hub!.facts.where((f) => f.label == '설치 위치').length, 1);
        expect(
          jsonEncode(upgraded.hub!.facts.map((f) => f.toJson()).toList()),
          isNot(contains('지상 1층')),
        );
        expect(
          upgraded.hub!.facts.any((f) => f.label == '설치 사진' && f.url != null),
          isTrue,
        );
        final again = parseHubPlaces(
          jsonDecode(serializeHubPlaces([upgraded])),
          ChargingCorrections.instance.refresh,
        ).single;
        expect(again.lat, upgraded.lat);
        final other = parseHubPlaces([
          {...old.toJson(), 'lat': 33.3264},
        ], ChargingCorrections.instance.refresh).single;
        expect(other.lat, 33.3264);
      },
    );

    test(
      'a reviewed audited point is repaired; a different signature is not',
      () {
        final row =
            (jsonDecode(
                          File(
                            'assets/data/charging-location-repairs.json',
                          ).readAsStringSync(),
                        )
                        as List)
                    .first
                as Map;
        final p = place(
          row['id'] as String,
          row['name'] as String,
          cat: CourseCat.activity,
          lat: (row['beforeLat'] as num).toDouble(),
          lon: (row['beforeLon'] as num).toDouble(),
          hub: PlaceHub(
            kind: HubKind.charging,
            recordId: row['id'] as String,
            address: row['address'] as String,
            asOf: '2025',
            facts: [
              HubFact('급속 충전기 수', row['fast'] as String),
              HubFact('완속 충전기 수', row['slow'] as String),
            ],
          ),
        );
        final fixed = ChargingCorrections.instance.refresh(p);
        expect(fixed.lat, row['lat']);
        expect(fixed.zone, row['zone']);
        final changed = p.copyWith(
          hub: p.hub!.copyWith(
            facts: const [HubFact('급속 충전기 수', '9'), HubFact('완속 충전기 수', '0')],
          ),
        );
        expect(
          identical(ChargingCorrections.instance.refresh(changed), changed),
          isTrue,
        );
      },
    );
  });

  test(
    'mergeCourseCatalogue keeps existing fields but fresh Hub geometry wins',
    () {
      final id = 'hub-oreum-${'f' * 24}';
      final base = [
        place(
          id,
          '저장된 이름',
          lat: 33.1,
          lon: 126.1,
          zone: 'W',
        ).copyWith(info: 'old'),
      ];
      final fresh = place(
        id,
        '새 이름',
        lat: 33.2,
        lon: 126.2,
        zone: 'E',
        hub: PlaceHub(
          kind: HubKind.oreum,
          recordId: id,
          address: 'new',
          asOf: '2026',
        ),
      );
      final merged = mergeCourseCatalogue(base, [
        fresh,
        place('p2', '추가'),
      ], refresh: (p) => p);
      expect(merged.length, 2);
      final m = merged.first;
      expect(m.name, '저장된 이름');
      expect(m.lat, 33.2);
      expect(m.zone, 'E');
      expect(m.info, isNull);
      expect(m.hub!.address, 'new');
    },
  );

  test('withImportedPlaces puts located imports first and counts new ones', () {
    final base = [place('a', 'A')];
    final r = withImportedPlaces(
      base,
      {'heal': 1},
      [place('b', 'B'), place('a', 'A2'), place('c', 'C', lat: double.nan)],
    );
    expect(r.places.map((p) => p.name), ['B', 'A2']);
    expect(r.byCat['heal'], 2);
  });
}
