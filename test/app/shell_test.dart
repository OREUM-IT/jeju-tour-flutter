import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/bottom_nav.dart';
import 'package:jeju_tour_flutter/app/footer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jeju_tour_flutter/app/header.dart';
import 'package:jeju_tour_flutter/app/intents.dart';
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/app/shell_state.dart';
import 'package:jeju_tour_flutter/features/community/entry.dart';
import 'package:jeju_tour_flutter/features/hike/entry.dart';
import 'package:jeju_tour_flutter/features/hike/plan/plan_page.dart';
import 'package:jeju_tour_flutter/features/theme/entry.dart';

import 'app_harness.dart';

/// Scrolls the page until the footer (the end of every page) is built.
Future<void> scrollToFooter(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.byType(AppFooter),
    600,
    scrollable: find.byType(Scrollable).first,
    maxScrolls: 100,
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    ShellState.resetForTest();
    // Shell tests start after the intro and without the welcome modal.
    ShellState.introSeen = true;
    ShellState.welcomeHandled = true;
  });

  for (final width in [360.0, 768.0, 1280.0]) {
    testWidgets('shell renders at $width px without overflow', (tester) async {
      await pumpApp(tester, width: width);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(AppHeader), findsOneWidget);
      expect(find.text('오름잇'), findsWidgets);
      final desktop = width >= 1280;
      expect(
        find.byType(AppBottomNav),
        desktop ? findsNothing : findsOneWidget,
      );
      // 5 menus: in the header from 1280, in the bottom nav below.
      for (final label in ['홈', '테마', '코스 만들기', '내 여행', '커뮤니티']) {
        expect(find.text(label), findsWidgets, reason: label);
      }
      // The footer ends the page scroll.
      await scrollToFooter(tester);
      expect(find.byType(AppFooter), findsOneWidget);
      expect(find.text('REPLAY'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await unpumpApp(tester);
    });
  }

  for (final width in [360.0, 1280.0]) {
    testWidgets('menus navigate at $width px', (tester) async {
      await pumpApp(tester, width: width);
      await tester.pumpAndSettle();

      Finder menu(String label) => width >= 1280
          ? find.descendant(
              of: find.byType(AppHeader),
              matching: find.text(label),
            )
          : find.descendant(
              of: find.byType(AppBottomNav),
              matching: find.text(label),
            );

      await tester.tap(menu('테마'));
      await tester.pumpAndSettle();
      expect(find.byType(ThemeEntry), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 테마 › 한라산 (the 한라산 poster calls goHike) on the planner tab.
      ProviderScope.containerOf(
        tester.element(find.byType(ThemeEntry)),
      ).read(appIntentsProvider).goHike(HikeTab.plan);
      await tester.pumpAndSettle();
      expect(find.byType(HikeHubEntry), findsOneWidget);
      expect(find.text('등반 플래너'), findsWidgets);
      expect(tester.takeException(), isNull);

      // Tab switch keeps the hub (one page for every tab).
      final hub = tester.state(find.byType(HikeHubEntry));
      await tester.tap(find.text(width >= 640 ? '코스 그리기' : '그리기').first);
      await tester.pumpAndSettle();
      expect(tester.state(find.byType(HikeHubEntry)), same(hub));
      expect(tester.takeException(), isNull);

      await tester.tap(menu('코스 만들기'));
      await tester.pumpAndSettle();
      expect(find.byType(HikeHubEntry), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.tap(menu('내 여행'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(menu('커뮤니티'));
      await tester.pumpAndSettle();
      expect(find.byType(CommunityEntry), findsOneWidget);
      expect(find.text('함께 나누면, 더 좋은 제주'), findsOneWidget);

      await tester.tap(menu('홈'));
      await tester.pumpAndSettle();
      expect(find.text('제주 날씨'), findsWidgets);

      // Footer link → 규제 확인 (outside the menu shell).
      await scrollToFooter(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(AppFooter),
          matching: find.text('규제 확인'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('규제 확인'), findsWidgets);
      expect(find.byType(AppHeader), findsOneWidget);
      expect(tester.takeException(), isNull);
      await unpumpApp(tester);
    });
  }

  testWidgets('leaving the 한라산 hub keeps the planner input (App.tsx hidden '
      'HikeHub)', (tester) async {
    await pumpApp(tester, width: 1280);
    await tester.pumpAndSettle();
    final intents = ProviderScope.containerOf(
      tester.element(find.byType(AppHeader)),
    ).read(appIntentsProvider);
    intents.goHike(HikeTab.plan);
    await tester.pumpAndSettle();
    final first = tester.state<PlanPageState>(find.byType(PlanPage));
    first.form = first.form.copyWith(nights: '2', hub: 'seogwipo');
    final edited = first.form;

    intents.go(AppView.theme);
    await tester.pumpAndSettle();
    expect(find.byType(PlanPage), findsNothing);
    intents.goHike(HikeTab.plan);
    await tester.pumpAndSettle();
    final again = tester.state<PlanPageState>(find.byType(PlanPage));
    expect(again, isNot(same(first)));
    expect(again.form.nights, edited.nights);
    expect(again.form.hub, edited.hub);
    expect(again.form.startDate, edited.startDate);
    expect(tester.takeException(), isNull);
    await unpumpApp(tester);
  });

  testWidgets('web addresses open the matching screen', (tester) async {
    await pumpApp(tester, width: 1280, location: '/?theme&quiz=1');
    await tester.pumpAndSettle();
    final theme = tester.widget<ThemeEntry>(find.byType(ThemeEntry));
    expect(theme.openQuiz, isTrue);
    await unpumpApp(tester);
  });

  testWidgets('a web address with a broken percent-escape still opens its '
      'screen (the web reads it with URLSearchParams)', (tester) async {
    await pumpApp(tester, width: 1280, location: '/?%FF=1&community=5');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final post = tester.widget<CommunityEntry>(find.byType(CommunityEntry));
    expect(post.postId, '5');
    await unpumpApp(tester);
  });

  testWidgets('guide slides open from 설명 and page through 9 slides', (
    tester,
  ) async {
    await pumpApp(tester, width: 1280);
    await tester.pumpAndSettle();
    await tester.tap(find.text('설명'));
    await tester.pumpAndSettle();
    expect(find.text('이용안내'), findsOneWidget);
    expect(find.text('1 / 9'), findsOneWidget);
    for (var i = 2; i <= 9; i++) {
      await tester.tap(find.text('다음'));
      await tester.pumpAndSettle();
      expect(find.text('$i / 9'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.text('홈으로 시작하기'));
    await tester.pumpAndSettle();
    expect(find.text('이용안내'), findsNothing);
    await unpumpApp(tester);
  });

  testWidgets('theme and language popovers', (tester) async {
    await pumpApp(tester, width: 360);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ThemeSwitch));
    await tester.pumpAndSettle();
    expect(find.text('블랙'), findsOneWidget);
    await tester.tap(find.text('블랙'));
    await tester.pumpAndSettle();
    expect(find.text('블랙'), findsNothing);
    await tester.tap(find.byType(LocaleSwitch));
    await tester.pumpAndSettle();
    expect(find.text('English'), findsOneWidget);
    expect(find.text('자동 번역'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tapAt(const Offset(10, 500));
    await tester.pumpAndSettle();
    expect(find.text('English'), findsNothing);
    await unpumpApp(tester);
  });
}
