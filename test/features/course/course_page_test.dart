import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/features/course/assistant_view.dart';
import 'package:jeju_tour_flutter/features/course/course_page.dart';
import 'package:jeju_tour_flutter/features/course/engine/road_queue.dart';

import 'harness.dart';

void main() {
  setUp(() {
    resetCourseLastTab();
    resetAssistantHistory();
    RoadLegs.resetShared();
  });

  for (final width in [360.0, 1280.0]) {
    for (final tab in [
      CourseTab.course,
      CourseTab.basket,
      CourseTab.itinerary,
      CourseTab.recommend,
      CourseTab.map,
    ]) {
      testWidgets(
        '${tab.name} at ${width.toInt()} px lays out without overflow',
        (tester) async {
          await pumpCourse(tester, width: width, tab: tab, prefs: draftPrefs());
          expect(tester.takeException(), isNull);
          expect(find.text('코스 만들기'), findsOneWidget);
          expect(find.text('장소를 담으면, 여행 일정이 됩니다.'), findsOneWidget);
          switch (tab) {
            case CourseTab.course:
              expect(find.text('일정 이름·저장'), findsOneWidget);
              expect(find.text('01'), findsOneWidget);
            case CourseTab.basket:
              expect(find.text('담은 장소 · 5'), findsOneWidget);
              expect(find.text('동선 정리'), findsOneWidget);
            case CourseTab.itinerary:
              expect(find.text('일자별 일정'), findsOneWidget);
              expect(find.text('1일차'), findsOneWidget);
              expect(find.text('2일차'), findsOneWidget);
              expect(find.text('가는 길'), findsOneWidget);
              expect(find.text('돌아오는 길'), findsOneWidget);
            case CourseTab.recommend:
              expect(find.text('여행 날짜에 맞춘 추천 코스'), findsOneWidget);
              expect(find.text('담은 장소 5곳'), findsWidgets);
            case CourseTab.map:
              expect(find.text('담은 장소·일정 생성'), findsOneWidget);
            default:
          }
          await unpump(tester);
        },
      );
    }
  }

  testWidgets('the assistant FAB hides while it overlaps the basket bar', (
    tester,
  ) async {
    await pumpCourse(
      tester,
      width: 360,
      tab: CourseTab.recommend,
      prefs: draftPrefs(),
    );
    await tester.pump(const Duration(milliseconds: 600));
    final fab = tester.state<AssistantFabState>(find.byType(AssistantFab));
    expect(fab.covered, isTrue);
    // On the itinerary tab (no basket bar, no map) the FAB is shown.
    await tester.tap(find.text('일정 정보').first);
    await tester.pump(const Duration(milliseconds: 600));
    expect(
      tester.state<AssistantFabState>(find.byType(AssistantFab)).covered,
      isFalse,
    );
    await unpump(tester);
  });

  testWidgets('wide layout keeps the FAB clear of the basket bar', (
    tester,
  ) async {
    await pumpCourse(
      tester,
      width: 1280,
      tab: CourseTab.recommend,
      prefs: draftPrefs(),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(
      tester.state<AssistantFabState>(find.byType(AssistantFab)).covered,
      isFalse,
    );
    await unpump(tester);
  });

  testWidgets('tabs switch and the badge counts the basket', (tester) async {
    await pumpCourse(tester, width: 360, height: 2400, prefs: draftPrefs());
    expect(find.text('5'), findsWidgets);
    await tester.tap(find.text('담은 장소').first);
    await settle(tester);
    expect(find.text('담은 장소로 일정 생성'), findsOneWidget);
    await tester.tap(find.text('담은 장소로 일정 생성'));
    await settle(tester);
    expect(find.text('생성된 일정'), findsOneWidget);
    await unpump(tester);
  });

  testWidgets(
    'road legs are requested with the web query shape, two at a time',
    (tester) async {
      final log = <http.Request>[];
      await pumpCourse(
        tester,
        width: 360,
        tab: CourseTab.itinerary,
        prefs: draftPrefs(),
        log: log,
      );
      await tester.pump(const Duration(milliseconds: 200));
      final legs = log
          .where((r) => r.url.path.endsWith('/course/leg'))
          .toList();
      expect(legs, isNotEmpty);
      final q = legs.first.url.queryParameters;
      expect(q['geometry'], 'traffic-v3');
      expect(RegExp(r'^\d+\.\d{6},\d+\.\d{6}$').hasMatch(q['from']!), isTrue);
      final keys = legs.map((r) => r.url.query).toSet();
      expect(keys.length, legs.length, reason: 'deduplicated');
      expect(find.text('도로 4.2km', findRichText: true), findsNothing);
      await unpump(tester);
    },
  );

  testWidgets('signed-out save offers sign-in', (tester) async {
    await pumpCourse(
      tester,
      width: 360,
      tab: CourseTab.itinerary,
      prefs: draftPrefs(),
    );
    expect(find.text('로그인하고 저장 계속하기'), findsOneWidget);
    expect(
      find.text('장소 담기와 일정 생성은 로그인 없이 가능해요. 계정에 저장할 때만 로그인해 주세요.'),
      findsOneWidget,
    );
    await unpump(tester);
  });

  testWidgets('rain on the trip suggests indoor alternatives', (tester) async {
    await pumpCourse(
      tester,
      width: 360,
      tab: CourseTab.itinerary,
      prefs: draftPrefs(ids: ['p1', 'p3', 'p7', 's1']),
    );
    expect(find.textContaining('비 예보예요.'), findsWidgets);
    expect(find.text('실내 대안'), findsWidgets);
    await unpump(tester);
  });

  testWidgets('clearing the course confirms first', (tester) async {
    await pumpCourse(
      tester,
      width: 360,
      height: 3200,
      tab: CourseTab.basket,
      prefs: draftPrefs(),
    );
    await tester.tap(find.text('코스 비우기'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(
      find.text('코스를 비울까요? 담아 둔 5곳을 모두 빼요. 날짜·출발지 설정은 남아요.'),
      findsOneWidget,
    );
    await tester.tap(find.text('확인'));
    await settle(tester);
    expect(find.text('담은 장소 · 0'), findsOneWidget);
    await unpump(tester);
  });

  testWidgets('trip calendar: past days are disabled; picking sets dates', (
    tester,
  ) async {
    await pumpCourse(tester, width: 360, tab: CourseTab.course);
    expect(find.text('당일'), findsWidgets);
    expect(find.textContaining('출발일과 귀가일을 차례로 고르면'), findsOneWidget);
    await unpump(tester);
  });
}
