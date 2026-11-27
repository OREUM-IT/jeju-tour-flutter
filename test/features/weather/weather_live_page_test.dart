import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' show FlutterMap, TileLayer;
import 'package:jeju_tour_flutter/ui/map/oreum_map.dart' show MapTiles;
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/weather/weather_live_map.dart';
import 'package:jeju_tour_flutter/features/weather/weather_live_page.dart';

import 'weather_harness.dart';

class FakeLocator implements WeatherLocator {
  FakeLocator(this.pos);
  final PickPos pos;
  final stream = StreamController<PickPos>.broadcast();
  @override
  Future<PickPos> current() async => pos;
  @override
  Stream<PickPos> watch() => stream.stream;
}

Map<String, Object?> warnings(String status, [String message = '']) => {
  'success': true,
  'data': {
    'status': status,
    'message': message,
    'jeju': [],
    'checkedAt': '2026-11-24T13:10:00.000Z',
  },
};

void main() {
  for (final width in [360.0, 1280.0]) {
    testWidgets('live page at ${width.toInt()} px renders without overflow', (
      tester,
    ) async {
      final api = await pumpWeather(
        tester,
        const WeatherLivePage(),
        width: width,
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('실시간 기상'), findsOneWidget);
      expect(find.text('한라산 관측소 (AWS)'), findsOneWidget);
      expect(find.text('윗세오름'), findsWidgets);
      expect(
        api.calls,
        containsAll(['/kma/status', '/kma/aws', '/kma/warnings']),
      );
      expect(api.nowCalls, isEmpty);

      await tester.ensureVisible(find.text('백록담'));
      await tester.tap(find.text('백록담'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(api.nowCalls, ['/kma/now?lat=33.36170&lon=126.52920']);
      expect(find.text('조회 지점 기상'), findsOneWidget);
      expect(find.text('기온 (실황)'), findsOneWidget);
      expect(find.text('초단기예보 6시간'), findsOneWidget);
      expect(find.text('가까운 관측소'), findsOneWidget);
      expect(
        textContaining('출처: 기상청 초단기실황 — 오름잇 재가공(고도 보정·체감온도·이슬점·운고 계산)'),
        findsOneWidget,
      );
      expect(textContaining('출처: 기상청 AWS 매분자료'), findsWidgets);
      await unpump(tester);
    });
  }

  testWidgets('taps outside the Jeju box never call /kma/now and show a hint', (
    tester,
  ) async {
    final api = await pumpWeather(tester, const WeatherLivePage(), width: 1280);
    await settle(tester);
    final map = tester.widget<WeatherLiveMap>(find.byType(WeatherLiveMap));
    for (final (lat, lon) in [
      (32.99, 126.5),
      (33.76, 126.5),
      (33.4, 125.89),
      (33.4, 127.11),
    ]) {
      map.onPick(lat, lon);
      await settle(tester, 2);
    }
    expect(api.nowCalls, isEmpty);
    expect(
      find.text('제주 범위(위도 33.0–33.75, 경도 125.9–127.1) 밖입니다'),
      findsOneWidget,
    );
    expect(find.text('지점 기상'), findsOneWidget);
    // Inside the box queries the point.
    map.onPick(33.0, 125.9);
    await settle(tester, 2);
    expect(api.nowCalls, ['/kma/now?lat=33.00000&lon=125.90000']);
    await unpump(tester);
  });

  testWidgets('map taps move the camera without recreating the map', (
    tester,
  ) async {
    final api = await pumpWeather(tester, const WeatherLivePage(), width: 1280);
    await settle(tester);
    final mapFinder = find.byType(FlutterMap);
    final before = tester.state(mapFinder);
    final controller = tester.widget<FlutterMap>(mapFinder).mapController!;
    expect(controller.camera.zoom, 10);
    await tester.tapAt(tester.getCenter(mapFinder) + const Offset(150, 150));
    await settle(tester, 3);
    expect(api.nowCalls, hasLength(1));
    expect(identical(tester.state(mapFinder), before), isTrue);
    expect(controller.camera.zoom, 12);
    expect(find.byKey(const ValueKey('wx-pos')), findsOneWidget);
    expect(find.text('조회 지점 기상'), findsOneWidget);
    // A preset far from the view pans the same map.
    await tester.tap(find.text('서귀포'));
    await settle(tester, 3);
    expect(identical(tester.state(mapFinder), before), isTrue);
    expect(controller.camera.center.latitude, closeTo(33.2462, 1e-6));
    await unpump(tester);
  });

  testWidgets('without MAP_SATELLITE_URL the map draws the road tiles', (
    tester,
  ) async {
    await pumpWeather(tester, const WeatherLivePage(), width: 1280);
    await settle(tester);
    expect(MapTiles.satelliteUrl, isEmpty);
    final layer = tester.widget<TileLayer>(find.byType(TileLayer));
    expect(layer.urlTemplate, MapTiles.url);
    // {s} must resolve to a real subdomain, never 'https://.basemaps…'.
    if (layer.urlTemplate!.contains('{s}')) {
      expect(layer.subdomains, isNotEmpty);
      expect(layer.subdomains.every((d) => d.isNotEmpty), isTrue);
      final host = Uri.parse(
        layer.urlTemplate!.replaceAll('{s}', layer.subdomains.first),
      ).host;
      expect(host.startsWith('.'), isFalse);
    }
    await unpump(tester);
  });

  testWidgets('GPS button queries the device position', (tester) async {
    final api = await pumpWeather(
      tester,
      WeatherLivePage(
        locator: FakeLocator(
          const PickPos(33.3851, 126.6194, PickSrc.gps, accuracy: 12),
        ),
      ),
      width: 360,
    );
    await settle(tester);
    await tester.tap(find.text('내 위치 기상'));
    await settle(tester);
    expect(api.nowCalls, ['/kma/now?lat=33.38510&lon=126.61940']);
    expect(textContaining('GPS ±12 m'), findsOneWidget);
    await unpump(tester);
  });

  const stale =
      '기상청 특보 목록을 새로 받지 못해 쓰지 않음 — 마지막 목록 22:00 KST(10분 전) · 그때 특보: 없음';
  final cases = [
    // error keeps the fixed note and adds the server's stale-list detail.
    ('error', stale, '특보 조회 불가 — 특보 없음과 다릅니다. $stale'),
    ('error', '', '특보 조회 불가 — 특보 없음과 다릅니다.'),
    ('not_authorized', '활용신청 필요', '특보 API 활용신청 필요'),
    // no_key shows the server's message, as WeatherLivePage.tsx.
    ('no_key', 'KMA_API_KEY 없음', 'KMA_API_KEY 없음'),
  ];
  for (final e in cases) {
    final (status, message, shown) = e;
    testWidgets("warnings '$status' ('$message') is not shown as no warnings", (
      tester,
    ) async {
      await pumpWeather(
        tester,
        const WeatherLivePage(),
        width: 360,
        api: WeatherApi(
          overrides: {'/kma/warnings': warnings(status, message)},
        ),
      );
      await settle(tester);
      expect(find.text(shown), findsOneWidget);
      expect(find.text('제주 특보 없음'), findsNothing);
      expect(textContaining('기상특보 —'), findsNothing);
      expect(textContaining('출처: 기상청 기상특보'), findsNothing);
      await unpump(tester);
    });
  }

  testWidgets('ok with no Jeju warnings shows the green badge and credit', (
    tester,
  ) async {
    await pumpWeather(
      tester,
      const WeatherLivePage(),
      width: 360,
      api: WeatherApi(
        overrides: {
          '/kma/warnings': {
            'success': true,
            'data': {
              'status': 'ok',
              'message': '',
              'jeju': [],
              'checkedAt': '2026-11-24T13:10:00.000Z',
            },
          },
        },
      ),
    );
    await settle(tester);
    expect(find.text('제주 특보 없음'), findsOneWidget);
    expect(textContaining('출처: 기상청 기상특보'), findsOneWidget);
    await unpump(tester);
  });

  testWidgets('no KMA key: buttons disabled, no KMA credit', (tester) async {
    final api = await pumpWeather(
      tester,
      const WeatherLivePage(),
      width: 360,
      api: WeatherApi(
        overrides: {
          '/kma/status': {
            'success': true,
            'data': {'configured': false, 'hub': '', 'note': ''},
          },
        },
      ),
    );
    await settle(tester);
    expect(textContaining('기상청 API허브 키가 없습니다.'), findsOneWidget);
    expect(api.calls, isNot(contains('/kma/aws')));
    expect(textContaining('출처:'), findsNothing);
    await unpump(tester);
  });
}
