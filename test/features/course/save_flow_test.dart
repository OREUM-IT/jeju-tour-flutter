import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:jeju_tour_flutter/app/intents.dart';
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/auth/account_return.dart';
import 'package:jeju_tour_flutter/core/kst.dart';
import 'package:jeju_tour_flutter/features/course/assistant_view.dart';
import 'package:jeju_tour_flutter/features/course/course_page.dart';
import 'package:jeju_tour_flutter/features/course/engine/plans.dart';
import 'package:jeju_tour_flutter/features/course/engine/road_queue.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

class FakeIntents implements AppIntents {
  AccountReturn? opened;
  bool accountOpened = false;
  final sheets = <String>[];
  int homes = 0;
  @override
  void goHome() => homes++;

  @override
  void openAccount([AccountReturn? target]) {
    accountOpened = true;
    opened = target;
  }

  @override
  Future<void> openPlaceSheet(
    BuildContext context,
    String placeId, [
    PlaceSheetContext? ctx,
  ]) async => sheets.add(placeId);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class Session extends ChangeNotifier implements MemberSession {
  Session(this.userId);
  @override
  final String? userId;
  @override
  bool get loading => false;
  @override
  Future<Map<String, String>> headers(String owner) async => {
    'Content-Type': 'application/json',
    'Authorization': 'Bearer test-$owner',
  };
}

void main() {
  setUp(() {
    resetCourseLastTab();
    resetAssistantHistory();
    RoadLegs.resetShared();
  });

  testWidgets(
    'signed out: saving freezes the dates and opens sign-in with course-save',
    (tester) async {
      final intents = FakeIntents();
      await pumpCourse(
        tester,
        width: 360,
        height: 3000,
        tab: CourseTab.itinerary,
        prefs: {
          'oreum-course-draft': jsonEncode({
            'placeIds': ['p1', 'p3'],
          }),
        },
        overrides: [appIntentsProvider.overrideWithValue(intents)],
      );
      await tester.tap(find.text('로그인하고 저장 계속하기'));
      await settle(tester);
      expect(intents.accountOpened, isTrue);
      expect(intents.opened, AccountReturn.courseSave);
      final prefs = await SharedPreferences.getInstance();
      final draft = jsonDecode(prefs.getString('oreum-course-draft')!) as Map;
      expect(draft['startDate'], Kst.today());
      expect(draft['endDate'], Kst.today());
      expect((draft['name'] as String).endsWith('제주 여행'), isTrue);
      await unpump(tester);
    },
  );

  testWidgets(
    'signed in: save PUTs a UUID plan; overwrite and delete confirm',
    (tester) async {
      final log = <http.Request>[];
      await pumpCourse(
        tester,
        width: 360,
        height: 5200,
        tab: CourseTab.course,
        prefs: draftPrefs(ids: ['p1', 'p3']),
        log: log,
        session: Session('member-1'),
        overrides: [appIntentsProvider.overrideWithValue(FakeIntents())],
      );
      expect(find.text('내 여행에 저장'), findsWidgets);
      await tester.tap(find.widgetWithText(Container, '내 여행에 저장').last);
      await settle(tester);
      final put = log.lastWhere((r) => r.method == 'PUT');
      expect(
        RegExp(r'/api/course/plans/[0-9a-f-]{36}$').hasMatch(put.url.path),
        isTrue,
      );
      expect(put.headers['Authorization'], 'Bearer test-member-1');
      expect(find.text('내 여행에 저장했어요. 언제든 다시 열어 볼 수 있어요.'), findsOneWidget);
      expect(find.text('내 여행에 저장됨'), findsOneWidget);

      // Edit the name → the plan is no longer the same → overwrite appears.
      await tester.enterText(find.byType(TextField).first, '새 이름');
      await settle(tester);
      final over = find.textContaining('덮어쓰기');
      expect(over, findsOneWidget);
      await tester.tap(over);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('플랜을 지금 내용으로 덮어쓸까요?'), findsOneWidget);
      await tester.tap(find.text('취소'));
      await tester.pump(const Duration(milliseconds: 300));

      // Delete from the store list.
      await tester.tap(find.text('저장소 보기 (1)'));
      await settle(tester);
      await tester.tap(find.bySemanticsLabel(RegExp(r'삭제$')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('플랜을 삭제할까요? 되돌릴 수 없어요.'), findsOneWidget);
      await tester.tap(find.text('확인'));
      await settle(tester);
      expect(log.last.method, 'DELETE');
      expect(find.text('저장소 보기 (0)'), findsOneWidget);
      await unpump(tester);
    },
  );

  testWidgets('코스 만들기 back button goes home (App.tsx onBack=goHome)', (
    tester,
  ) async {
    final intents = FakeIntents();
    await pumpCourse(
      tester,
      width: 360,
      overrides: [appIntentsProvider.overrideWithValue(intents)],
    );
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pump();
    expect(intents.homes, 1);
    await unpump(tester);
  });
}
