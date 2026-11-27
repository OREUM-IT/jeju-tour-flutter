import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/home/home_parts.dart';
import 'package:jeju_tour_flutter/features/theme/custom_theme_editor.dart';
import 'package:jeju_tour_flutter/features/theme/entry.dart';
import 'package:jeju_tour_flutter/features/theme/themes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../home/harness.dart';

void main() {
  for (final width in [360.0, 1280.0]) {
    testWidgets('theme page renders posters and categories at $width px', (
      tester,
    ) async {
      await pumpWp1(tester, width: width, height: 1600, location: '/theme');
      expect(find.byType(ThemeEntry), findsOneWidget);
      expectClean(tester);
      expect(find.text('테마로 고르는 제주 여행'), findsOneWidget);
      expect(find.text('테마 고르기'), findsOneWidget);
      expect(find.text('8개'), findsOneWidget);
      expect(jejuThemes, hasLength(8));
      for (final tab in [
        '해양',
        '힐링',
        '맛집 기행',
        '레저',
        '문화',
        '드라마 배경',
        '한라산',
        '자전거',
      ]) {
        expect(find.text(tab), findsWidgets, reason: tab);
      }
      expect(find.text('나만의 테마'), findsOneWidget);
      expect(find.text('분류로 찾기'), findsOneWidget);
      // Categories not covered by a poster, plus 전체 장소.
      for (final c in [
        '예술·전시',
        '테마파크·체험',
        '맛집·시장',
        '카페·베이커리',
        '숙박',
        '올레·한라산',
        '전체 장소',
      ]) {
        expect(find.text(softBreak(c)), findsWidgets, reason: c);
      }
      expect(find.text(softBreak('해양·자연경관')), findsNothing);
      // Signed out.
      expect(find.text('로그인하면 나만의 테마를 만들고 다른 기기에서도 볼 수 있어요.'), findsOneWidget);
      await unpumpWp1(tester);
    });
  }

  testWidgets('signed out 만들기 opens the account screen with theme-create', (
    tester,
  ) async {
    final prefs = await pumpWp1(
      tester,
      width: 1280,
      height: 2400,
      location: '/theme',
    );
    await tester.tap(find.text('나만의 테마 만들기'));
    await settle(tester);
    expect(find.byType(ThemeEntry), findsNothing);
    expect(prefs.getString('oreum-account-return'), contains('theme-create'));
    expectClean(tester);
    await unpumpWp1(tester);
  });

  for (final width in [360.0, 1280.0]) {
    testWidgets('editor asks before discarding changes at $width px', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      bool? result;
      await tester.pumpWidget(
        themed(
          prefs: prefs,
          Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  result = await showCustomThemeEditor(context),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('나만의 테마 만들기'), findsOneWidget);
      // The editor reads the catalogue live (loaded after it opened).
      await settle(tester);
      expect(find.text('장소를 불러오는 중…'), findsNothing);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('pick-'),
        ),
        findsWidgets,
      );
      expectClean(tester);
      // Clean: 취소 closes at once.
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(find.text('나만의 테마 만들기'), findsNothing);
      expect(result, isFalse);

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '바다 하루');
      await tester.pump();
      expect(find.text('5/40'), findsOneWidget);
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(find.text('저장하지 않은 변경사항을 버릴까요?'), findsOneWidget);
      await tester.tap(find.text('계속 편집'));
      await tester.pumpAndSettle();
      expect(find.text('저장하지 않은 변경사항을 버릴까요?'), findsNothing);
      // Saving without places explains what is missing.
      await tester.tap(find.text('테마 저장'));
      await tester.pumpAndSettle();
      expect(find.text('테마 이름과 한 곳 이상의 장소를 선택해 주세요.'), findsOneWidget);
      // The system back / scrim asks too.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('저장하지 않은 변경사항을 버릴까요?'), findsOneWidget);
      await tester.tap(find.text('변경사항 버리기'));
      await tester.pumpAndSettle();
      expect(find.text('나만의 테마 만들기'), findsNothing);
      expectClean(tester);
    });
  }
}
