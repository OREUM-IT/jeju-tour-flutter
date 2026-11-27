import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/core/kst.dart';
import 'package:jeju_tour_flutter/features/course/assistant_view.dart';
import 'package:jeju_tour_flutter/features/course/course_page.dart';
import 'package:jeju_tour_flutter/features/course/engine/road_queue.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

void main() {
  setUp(() {
    resetCourseLastTab();
    resetAssistantHistory();
    RoadLegs.resetShared();
  });

  for (final width in [360.0, 1280.0]) {
    testWidgets(
      'assistant replace confirms, then sets the dates (${width.toInt()} px)',
      (tester) async {
        final log = <http.Request>[];
        await pumpCourse(
          tester,
          width: width,
          tab: CourseTab.itinerary,
          prefs: draftPrefs(ids: ['p1', 'p3']),
          log: log,
        );
        await tester.tap(find.text('✨ 여행 비서'));
        await settle(tester);
        expect(
          find.text('어떤 여행을 원하세요? 날짜·함께 가는 사람·하고 싶은 것을 말해 주세요.'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('혼잡 예상인 곳은 덜 붐비는 곳으로 바꿔 줘'));
        await settle(tester);
        final post = log.lastWhere((r) => r.url.path.endsWith('/assistant'));
        final body = jsonDecode(post.body) as Map;
        expect((body['course'] as Map)['placeIds'], ['p1', 'p3']);
        expect(body['locale'], 'ko');
        expect(body['days'], isNotEmpty);
        expect(find.text('동쪽 바다 코스를 짰어요.'), findsOneWidget);
        final apply = find.textContaining('이 코스로 바꾸기 (2곳)');
        expect(apply, findsOneWidget);
        await tester.tap(apply);
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('지금 코스 2곳을 비서가 짠 코스 2곳으로 바꿀까요?'), findsOneWidget);
        await tester.tap(find.text('확인'));
        await settle(tester);
        final prefs = await SharedPreferences.getInstance();
        final draft = jsonDecode(prefs.getString('oreum-course-draft')!) as Map;
        expect(draft['placeIds'], ['p4', 'p10']);
        expect(draft['startDate'], Kst.addDays(Kst.today(), 3));
        expect(draft['endDate'], Kst.addDays(Kst.today(), 4));
        expect(find.textContaining('적용했어요'), findsWidgets);
        expect(tester.takeException(), isNull);
        await unpump(tester);
      },
    );
  }
}
