import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/core/kst.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:jeju_tour_flutter/features/course/assistant_view.dart';
import 'package:jeju_tour_flutter/features/course/course_page.dart';
import 'package:jeju_tour_flutter/features/course/engine/road_queue.dart';
import 'package:jeju_tour_flutter/features/course/transport_view.dart';
import 'package:jeju_tour_flutter/features/course/trip_calendar.dart';
import 'package:jeju_tour_flutter/theme/app_theme.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

void main() {
  airlineTableTests();
  setUp(() {
    resetCourseLastTab();
    resetAssistantHistory();
    RoadLegs.resetShared();
  });

  test('pickDate and the 14-day rule', () {
    expect(pickDate(null, null, '2026-12-01'), ('2026-12-01', null));
    expect(pickDate('2026-12-01', null, '2026-12-01'), (
      '2026-12-01',
      '2026-12-01',
    ));
    expect(pickDate('2026-12-05', null, '2026-12-01'), (
      '2026-12-01',
      '2026-12-05',
    ));
    expect(pickDate('2026-12-01', null, '2026-12-03'), (
      '2026-12-01',
      '2026-12-03',
    ));
    expect(pickDate('2026-12-01', '2026-12-03', '2026-12-09'), (
      '2026-12-09',
      null,
    ));
    expect(tooLong('2026-12-01', null, '2026-12-14'), isFalse);
    expect(tooLong('2026-12-01', null, '2026-12-15'), isTrue);
    expect(tooLong('2026-12-01', '2026-12-02', '2026-12-30'), isFalse);
  });

  testWidgets(
    'transport lookups run only on demand; ferries never auto-query',
    (tester) async {
      final log = <http.Request>[];
      await pumpCourse(
        tester,
        width: 360,
        height: 6000,
        tab: CourseTab.course,
        log: log,
      );
      bool transport() =>
          log.any((r) => r.url.path.contains('/course/transport/'));
      expect(transport(), isFalse);
      await tester.tap(find.text('배').first);
      await settle(tester);
      expect(find.text('배편 운항 확인'), findsOneWidget);
      expect(transport(), isFalse);
      await tester.tap(find.text('항공').first);
      await settle(tester);
      await tester.tap(find.text('운항정보 조회'));
      await settle(tester);
      final r = log.lastWhere((r) => r.url.path.contains('/course/transport/'));
      expect(r.url.path, '/api/course/transport/flights');
      expect(r.url.queryParameters, {
        'date': Kst.today(),
        'direction': 'in',
        'airport': 'GMP',
      });
      expect(tester.takeException(), isNull);
      await unpump(tester);
    },
  );
}

void airlineTableTests() {
  testWidgets('제주 항공 노선 통계: 방향별 노선 table and 연도별 header', (tester) async {
    tester.view.physicalSize = const Size(1280, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          theme: buildOreumTheme(ThemeChoice.light),
          home: const Scaffold(
            body: SingleChildScrollView(child: AirlineStatisticsView()),
          ),
        ),
      ),
    );
    for (var i = 0; i < 10 && find.byType(StatsTable).evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
    }
    expect(find.textContaining('방향별 노선'), findsOneWidget);
    expect(find.text('노선'), findsOneWidget);
    final tables = tester.widgetList<StatsTable>(find.byType(StatsTable));
    final routes = tables.first;
    expect(routes.head, ['노선', '운항 횟수 (편)', '이용자 수 (명)', '화물량 (톤)']);
    expect(routes.rows, isNotEmpty);
    expect(routes.rows.every((r) => r.first.endsWith('→ 제주')), isTrue);
    // Most flights first.
    int flights(List<String> r) =>
        int.tryParse(r[1].replaceAll(RegExp(r'[^0-9]'), '')) ?? -1;
    for (var i = 1; i < routes.rows.length; i++) {
      expect(flights(routes.rows[i - 1]) >= flights(routes.rows[i]), isTrue);
    }
    await tester.tap(find.text('연도별 추이 및 원본 출처'));
    await tester.pump(const Duration(milliseconds: 400));
    final years = tester.widgetList<StatsTable>(find.byType(StatsTable)).last;
    expect(years.head.first, '통계 연도');
    expect(years.head.length, 4);
    expect(tester.takeException(), isNull);
  });
}
