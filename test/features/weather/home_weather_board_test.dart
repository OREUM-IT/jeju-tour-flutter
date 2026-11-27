import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/features/weather/entry.dart';
import 'package:jeju_tour_flutter/features/weather/home_weather_board.dart';
import 'package:jeju_tour_flutter/features/weather/home_weather_regions.dart';

import 'weather_harness.dart';

/// 2026-11-24 22:15 KST — the fixtures' observation time (22:11).
int clock() => DateTime.utc(2026, 11, 24, 13, 15).millisecondsSinceEpoch;

Widget board({bool? sheet}) => HomeWeatherBoard(clock: clock, sheetMode: sheet);

void main() {
  for (final width in [360.0, 1280.0]) {
    testWidgets('board at ${width.toInt()} px: 13 pins, no overflow', (
      tester,
    ) async {
      final api = await pumpWeather(
        tester,
        board(sheet: width < 768),
        width: width,
        scroll: true,
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
      for (final r in homeWeatherRegions) {
        expect(find.byKey(ValueKey('pin-${r.stn}')), findsOneWidget);
      }
      expect(find.text('오늘 제주 날씨'), findsOneWidget);
      expect(textContaining('제주 주요 지역 · 13'), findsOneWidget);
      // One /kma/now per region (13) through the shared cache.
      expect(api.nowCalls.toSet().length, 13);
      expect(api.calls, contains('/weather'));
      // KMA values on the pins → the board credits KMA.
      expect(textContaining('출처: 기상청'), findsWidgets);

      // Daily periods show min / max ranges and the daily credit.
      await tester.tap(find.byKey(const ValueKey('period-tomorrow')));
      await settle(tester, 2);
      expect(tester.takeException(), isNull);
      expect(textContaining('권역 예보'), findsOneWidget);
      await unpump(tester);
    });
  }

  testWidgets('narrow tap opens the bottom sheet with the detail', (
    tester,
  ) async {
    await pumpWeather(tester, board(sheet: true), width: 360, scroll: true);
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('pin-184')));
    await settle(tester, 4);
    expect(tester.takeException(), isNull);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('현재 관측'), findsOneWidget);
    expect(textContaining('관측소: 제주'), findsOneWidget);
    expect(textContaining('제주 기상특보'), findsOneWidget);
    // Close returns to the map.
    await tester.tap(find.byTooltip('닫기'));
    await settle(tester, 3);
    expect(find.byType(BottomSheet), findsNothing);
    await unpump(tester);
  });

  testWidgets('wide mouse layout opens a popover beside the pin', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      await pumpWeather(tester, board(), width: 1280, scroll: true);
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('pin-871')));
      await settle(tester, 3);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('wx-popover')), findsOneWidget);
      expect(textContaining('한라산은 윗세오름 관측값입니다.'), findsOneWidget);
      // Tapping the same pinned pin closes it.
      await tester.tap(
        find.byKey(const ValueKey('pin-871')),
        warnIfMissed: false,
      );
      await settle(tester, 2);
      expect(find.byKey(const ValueKey('wx-popover')), findsNothing);
      await unpump(tester);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('an open popover moves into the sheet when the window narrows', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      await pumpWeather(tester, board(), width: 1280, scroll: true);
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('pin-871')));
      await settle(tester, 3);
      expect(find.byKey(const ValueKey('wx-popover')), findsOneWidget);
      tester.view.physicalSize = const Size(360, 900);
      await settle(tester, 4);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('wx-popover')), findsNothing);
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(textContaining('한라산은 윗세오름 관측값입니다.'), findsOneWidget);
      await tester.tap(find.byTooltip('닫기'));
      await settle(tester, 3);
      expect(find.byType(BottomSheet), findsNothing);
      await unpump(tester);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets("warnings 'error' never reads as no warnings", (tester) async {
    final api = WeatherApi(
      overrides: {
        '/kma/warnings': {
          'success': true,
          'data': {
            'status': 'error',
            'message': '특보 조회 실패',
            'jeju': [],
            'checkedAt': '2026-11-24T13:10:00.000Z',
          },
        },
      },
    );
    await pumpWeather(
      tester,
      board(sheet: true),
      width: 360,
      api: api,
      scroll: true,
    );
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('pin-189')));
    await settle(tester, 4);
    expect(find.text('특보 조회 불가 — 특보 없음과 다릅니다.'), findsOneWidget);
    expect(find.text('제주 특보 없음'), findsNothing);
    expect(textContaining('출처: 기상청 기상특보'), findsNothing);
    await unpump(tester);
  });

  testWidgets('no KMA value on screen → no KMA credit', (tester) async {
    final api = WeatherApi(
      overrides: {
        '/kma/aws': {
          'success': true,
          'data': {'tm': null, 'stations': [], 'fetchedAt': ''},
        },
        '/kma/now': {
          'success': true,
          'data': {
            'point': {'nx': 1, 'ny': 1, 'lat': 33.4, 'lon': 126.5},
            'ncst': null,
            'fcst': null,
            'derived': null,
            'errors': ['x'],
            'fetchedAt': '',
          },
        },
        '/weather': {
          'success': true,
          'data': {'summit': {}, 'zones': {}},
        },
      },
    );
    await pumpWeather(
      tester,
      board(sheet: true),
      width: 360,
      api: api,
      scroll: true,
    );
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(textContaining('출처:'), findsNothing);
    expect(textContaining('기상청'), findsNothing);
    await unpump(tester);
  });

  testWidgets('실시간 기상 보기 opens the hike weather tab', (tester) async {
    final intents = FakeIntents();
    await pumpWeather(
      tester,
      const HomeWeatherBoardEntry(),
      width: 360,
      intents: intents,
      scroll: true,
    );
    await settle(tester, 2);
    await tester.tap(find.text('실시간 기상 보기'));
    expect(intents.hike, HikeTab.weather);
    await unpump(tester);
  });
}
