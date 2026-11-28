// The place sheet at 360 (bottom sheet) and 1280 (dialog): every section
// with 2026-11-24 API snapshots, no overflow; KMA attribution next to the
// forecast; /api/course/tour never asked for hub-* ids; closing the sheet
// stops speech and audio; island ferry D+2..6 only after the button.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/data/static/island_ferry.dart';
import 'package:jeju_tour_flutter/features/place/entry.dart';
import 'package:jeju_tour_flutter/features/place/media.dart';

import 'harness.dart';

Object? fx(String name) {
  final j = jsonDecode(
    File('test/features/place/fixtures/$name').readAsStringSync(),
  );
  return j is Map && j.containsKey('success') ? j['data'] : j;
}

const hubId = 'hub-oreum-0123456789abcdef01234567';

Map<String, Object?> placesData() {
  final d = Map<String, Object?>.from(fx('places_small.json')! as Map);
  d['places'] = [
    ...(d['places']! as List),
    placeJson(
      hubId,
      name: '새별오름',
      cat: 'heal',
      lat: 33.366,
      lon: 126.357,
      zone: 'W',
      extra: {
        'kind': '오름',
        'hub': {
          'kind': 'oreum',
          'recordId': hubId,
          'address': '제주시 애월읍 봉성리 산59-8',
          'asOf': '2026-11-01',
          'facts': [
            {'label': '표고', 'value': '519m'},
            {
              'label': '출처',
              'value': '제주데이터허브',
              'url': 'https://jejudatahub.net/data/view/data/1',
            },
          ],
        },
      },
    ),
    placeJson('test-gapado', name: '가파도', cat: 'sea', lat: 33.17, lon: 126.27),
  ];
  return d;
}

Map<String, Object?> weatherData() {
  final w = Map<String, Object?>.from(fx('weather.json')! as Map);
  final zones = Map<String, Object?>.from(w['zones']! as Map);
  // KMA short-range values for the 성산 zone today.
  final e = Map<String, Object?>.from(zones['E']! as Map);
  e['2026-11-24'] = {...(e['2026-11-24']! as Map), 'src': 'kma+open-meteo'};
  zones['E'] = e;
  w['zones'] = zones;
  return w;
}

FakeApi fakeApi() => FakeApi({
  '/course/places': placesData(),
  '/weather': weatherData(),
  '/course/tour/status': {'configured': true},
  '/course/tour/cur-16': fx('tour_cur16_ko.json'),
  '/course/crowd': fx('crowd.json'),
  '/course/public-data/place/cur-16': fx('public_place_cur16.json'),
  '/course/bf/bf-704': fx('bf_704.json'),
  '/bus/nearby': fx('bus-nearby.json'),
  '/naver-search/status': {'configured': false},
  '/course/transport/island-ferry': fx('ferry_gapado.json'),
  '/course/drama/clips/cur-16': {'source': 'none', 'clips': [], 'query': null},
});

class _Opener extends StatelessWidget {
  const _Opener(this.id, [this.ctx]);
  final String id;
  final PlaceSheetContext? ctx;
  @override
  Widget build(BuildContext context) => Center(
    child: TextButton(
      onPressed: () => openPlaceSheet(context, id, ctx),
      child: const Text('open'),
    ),
  );
}

Future<FakeApi> openSheet(
  WidgetTester tester,
  String id, {
  double width = 360,
  PlaceSheetContext? ctx,
}) async {
  setView(tester, width, 900);
  final api = fakeApi();
  await pumpWithProviders(tester, api: api, child: _Opener(id, ctx));
  await settle(tester);
  await tester.tap(find.text('open'));
  await settle(tester, rounds: 8);
  return api;
}

Future<void> scrollThrough(WidgetTester tester) async {
  final scroll = find.byType(Scrollable).last;
  for (var i = 0; i < 12; i++) {
    await tester.drag(scroll, const Offset(0, -500), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 50));
    expectNoOverflow(tester);
  }
}

void main() {
  late FakeSpeech speech;
  setUp(() {
    speech = FakeSpeech();
    PlaceMedia.speechFactory = () => speech;
    PlaceMedia.audioFactory = FakeAudio.new;
    FakeAudio.all.clear();
  });

  for (final width in [360.0, 1280.0]) {
    testWidgets('sheet at $width: every section, no overflow', (tester) async {
      final api = await openSheet(tester, 'cur-16', width: width);
      expectNoOverflow(tester);
      expect(find.text('성산일출봉'), findsWidgets);
      expect(find.text('더 알아보기'), findsOneWidget);
      // KMA values on screen → the attribution line.
      expect(find.textContaining('기상청'), findsWidgets);
      expect(find.textContaining('오디오 해설'), findsOneWidget);
      expect(find.text('일정에 담기'), findsOneWidget);
      expect(api.count('/course/tour/cur-16'), 1);
      await scrollThrough(tester);
      final bus = find.text('🚏 가까운 버스 정류장 · 실시간 도착');
      await tester.scrollUntilVisible(
        bus,
        -300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(bus);
      await settle(tester, rounds: 2);
      await tester.pump(const Duration(milliseconds: 200));
      expectNoOverflow(tester);
      expect(api.count('/bus/nearby'), 1);
      if (width > 640) {
        expect(find.byType(Dialog), findsOneWidget);
      } else {
        expect(find.byType(BottomSheet), findsOneWidget);
      }
      await unpump(tester);
    });
  }

  testWidgets('hub places never ask /api/course/tour', (tester) async {
    final api = await openSheet(tester, hubId);
    expectNoOverflow(tester);
    expect(find.text('새별오름'), findsWidgets);
    expect(find.text('제주데이터허브 장소 정보'), findsOneWidget);
    expect(api.paths.where((p) => p.startsWith('/api/course/tour')), isEmpty);
    expect(
      api.paths.where((p) => p.startsWith('/api/course/public-data')),
      isEmpty,
    );
    await scrollThrough(tester);
    await unpump(tester);
  });

  testWidgets('closing the sheet stops speech and audio', (tester) async {
    await openSheet(tester, 'cur-16');
    final read = find.text('읽어 주기');
    await tester.scrollUntilVisible(
      read,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(read);
    await tester.pump(const Duration(milliseconds: 50));
    expect(speech.spoken, isNotEmpty);
    final stopsBefore = speech.stops;
    // Close (as the scrim / Esc / back would).
    Navigator.of(tester.element(find.text('더 알아보기'))).pop();
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('더 알아보기'), findsNothing);
    expect(speech.stops, greaterThan(stopsBefore));
    await unpump(tester);
  });

  testWidgets('island ferry: D+2 waits for the button', (tester) async {
    final api = await openSheet(
      tester,
      'test-gapado',
      ctx: const PlaceSheetContext(date: '2026-11-27'),
    );
    expect(ferryIslandsOf(33.17, 126.27), [FerryIsland.gapado]);
    expect(find.text('가파도 배편'), findsWidgets);
    expect(api.count('/course/transport/island-ferry'), 0);
    final btn = find.text('이 날짜 운항 스케줄 조회');
    await tester.scrollUntilVisible(
      btn,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(btn);
    await tester.pump(const Duration(milliseconds: 200));
    expect(api.count('/course/transport/island-ferry'), 1);
    expectNoOverflow(tester);
    await unpump(tester);
  });

  testWidgets('island ferry: today loads automatically', (tester) async {
    final api = await openSheet(tester, 'test-gapado');
    expect(api.count('/course/transport/island-ferry'), 1);
    await scrollThrough(tester);
    await unpump(tester);
  });
}
