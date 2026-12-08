// 한라산, left scrolled for another menu and opened again: the hub is at its
// top, on every tab.
//
// The web scrolls to the top on every go() (client/App.tsx go:
// `window.scrollTo(0, 0)`). In the app the hub page stays mounted behind the
// other menus (StatefulShellRoute.indexedStack, one page for all four tabs)
// and each tab keeps its scroll offset — and the hub header with the back
// link and the tab strip is part of that scroll, so a hub that came back
// where it was left had neither on screen. Only the scroll moves: the drawn
// route and the planner's form are what they were.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/intents.dart';
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/app/router.dart';
import 'package:jeju_tour_flutter/app/shell.dart';
import 'package:jeju_tour_flutter/app/shell_state.dart';
import 'package:jeju_tour_flutter/features/challenge/entry.dart';
import 'package:jeju_tour_flutter/features/hike/hike_hub.dart';
import 'package:jeju_tour_flutter/features/hike/plan/plan_page.dart';
import 'package:jeju_tour_flutter/features/route/entry.dart';
import 'package:jeju_tour_flutter/features/route/route_page.dart';
import 'package:jeju_tour_flutter/features/weather/entry.dart';
import 'package:jeju_tour_flutter/ui/page_scroll.dart';

import 'app_harness.dart';

final tabs = find.byType(HikeTabs);

ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(AppShell).first));

AppIntents intentsOf(WidgetTester tester) =>
    containerOf(tester).read(appIntentsProvider);

String locationOf(WidgetTester tester) => containerOf(
  tester,
).read(routerProvider).routerDelegate.currentConfiguration.uri.path;

/// The vertical scroll of the tab on stage (the one its tab strip is in).
ScrollPosition pageOf(WidgetTester tester) =>
    Scrollable.of(tester.element(tabs), axis: Axis.vertical).position;

/// The tab strip is on stage, whole, inside the page's window (under the
/// app header, in the 640 px high view).
void expectTabsInView(WidgetTester tester) {
  expect(tabs, findsOneWidget);
  final rect = tester.getRect(tabs);
  final window = tester.getRect(
    find.ancestor(of: tabs, matching: find.byType(CustomScrollView)),
  );
  expect(rect.top, greaterThanOrEqualTo(window.top));
  expect(rect.bottom, lessThanOrEqualTo(640));
}

/// Scrolls the tab on stage until its tab strip is gone — above the view, or
/// not built any more —; the position stays the same object for as long as
/// the tab is not built anew.
Future<ScrollPosition> scrollAway(WidgetTester tester) async {
  expectTabsInView(tester);
  final page = pageOf(tester);
  expect(page.pixels, 0);
  await tester.drag(
    find.ancestor(of: tabs, matching: find.byType(CustomScrollView)),
    const Offset(0, -700),
  );
  await tester.pumpAndSettle();
  expect(page.pixels, greaterThan(400));
  expectTabsGone(tester);
  return page;
}

void expectTabsGone(WidgetTester tester) {
  if (tabs.evaluate().isEmpty) return;
  expect(tester.getRect(tabs).bottom, lessThan(0), reason: 'above the view');
}

/// 홈 from the bottom bar, then 한라산 as the home tile opens it (the tab
/// last shown).
Future<void> leaveAndReturn(WidgetTester tester, String location) async {
  final intents = intentsOf(tester);
  intents.goMenu(AppView.home);
  await tester.pumpAndSettle();
  expect(locationOf(tester), '/home');
  expect(tabs, findsNothing);
  intents.goHike();
  await tester.pumpAndSettle();
  expect(locationOf(tester), location);
}

void main() {
  setUp(() {
    ShellState.resetForTest(deep: true);
    ShellState.introSeen = true;
    ShellState.welcomeHandled = true;
  });

  testWidgets('코스 그리기, scrolled, left for 홈 and opened again: at its '
      'top with the tab strip, the drawn route still there', (tester) async {
    await pumpApp(
      tester,
      width: 360,
      height: 640,
      location: '/theme/hike/plan',
    );
    await tester.pumpAndSettle();
    // The tab is opened from the strip: the shell remembers it.
    intentsOf(tester).goHike(HikeTab.route);
    await tester.pumpAndSettle();
    expect(locationOf(tester), '/theme/hike/route');

    final route = tester.state<RoutePlannerPageState>(
      find.byType(RoutePlannerPage),
    );
    route.onMapTap((lat: 33.4996, lon: 126.5312));
    route.onMapTap((lat: 33.5101, lon: 126.4914));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(route.points, hasLength(2));

    // What the hub gives the tab's page as its start (hub header): the
    // nearest PageChrome above the tab.
    WidgetBuilder? start() => tester
        .widget<PageChrome>(
          find
              .ancestor(
                of: find.byType(RouteEntry, skipOffstage: false),
                matching: find.byType(PageChrome, skipOffstage: false),
              )
              .first,
        )
        .top;
    final builder = start();
    expect(builder, isNotNull);

    final page = await scrollAway(tester);
    await leaveAndReturn(tester, '/theme/hike/route');

    expectTabsInView(tester);
    expect(pageOf(tester), same(page), reason: 'the page was not built anew');
    expect(page.pixels, 0);
    expect(
      tester.state<RoutePlannerPageState>(find.byType(RoutePlannerPage)),
      same(route),
    );
    expect(route.points, [
      (lat: 33.4996, lon: 126.5312),
      (lat: 33.5101, lon: 126.4914),
    ]);
    expect(start(), same(builder), reason: 'the page start did not change');
    expect(tester.takeException(), isNull);
    await unpumpApp(tester);
  });

  testWidgets('등반 플래너, scrolled, left for 홈 and opened again: at its top '
      'with the tab strip, the form as it was', (tester) async {
    await pumpApp(
      tester,
      width: 360,
      height: 640,
      location: '/theme/hike/plan',
    );
    await tester.pumpAndSettle();
    final planner = tester.state<PlanPageState>(find.byType(PlanPage));
    final challenge = find.text('0 to 1947 챌린지 참여').first;
    await tester.ensureVisible(challenge);
    await tester.pumpAndSettle();
    expect(find.text('5단계 모두'), findsNothing);
    await tester.tap(challenge);
    await tester.pumpAndSettle();
    expect(find.text('5단계 모두', skipOffstage: false), findsWidgets);
    pageOf(tester).jumpTo(0);
    await tester.pumpAndSettle();

    final page = await scrollAway(tester);
    await leaveAndReturn(tester, '/theme/hike/plan');

    expectTabsInView(tester);
    expect(pageOf(tester), same(page));
    expect(page.pixels, 0);
    expect(tester.state<PlanPageState>(find.byType(PlanPage)), same(planner));
    await tester.ensureVisible(challenge);
    await tester.pumpAndSettle();
    expect(find.text('5단계 모두', skipOffstage: false), findsWidgets);
    expect(tester.takeException(), isNull);
    await unpumpApp(tester);
  });

  for (final (tab, entry) in [
    (HikeTab.cert, CertEntry),
    (HikeTab.weather, WeatherLiveEntry),
  ]) {
    testWidgets('${tab.name}, scrolled, left for 홈 and opened again: at its '
        'top with the tab strip, the same page', (tester) async {
      await pumpApp(
        tester,
        width: 360,
        height: 640,
        location: '/theme/hike/plan',
      );
      await tester.pumpAndSettle();
      intentsOf(tester).goHike(tab);
      await tester.pumpAndSettle();
      final element = tester.element(find.byType(entry));

      final page = await scrollAway(tester);
      await leaveAndReturn(tester, '/theme/hike/${tab.name}');

      expectTabsInView(tester);
      expect(pageOf(tester), same(page));
      expect(page.pixels, 0);
      expect(tester.element(find.byType(entry)), same(element));
      expect(tester.takeException(), isNull);
      await unpumpApp(tester);
    });
  }

  testWidgets('only an entry moves the scroll: the hub stays where it is '
      'when the shell changes for something else, and is at its top at the '
      'first build whatever was opened before', (tester) async {
    await pumpApp(tester, width: 360, height: 640, location: '/home');
    await tester.pumpAndSettle();
    final intents = intentsOf(tester);
    // 한라산 was entered a few times before the hub is built at all.
    final shell = containerOf(tester).read(shellStateProvider);
    intents.goHike(HikeTab.route);
    await tester.pumpAndSettle();
    expect(shell.hikeVisit, 1);
    expectTabsInView(tester);

    final page = await scrollAway(tester);
    final at = page.pixels;
    // The guide opens and closes, the planner hands over a result, a saved
    // trip changes: the shell tells its listeners, the hub is rebuilt.
    shell.bump((s) => s.homeTick++);
    await tester.pumpAndSettle();
    intents.setLastPlan(null);
    shell.bump((_) {});
    await tester.pumpAndSettle();
    expect(shell.hikeVisit, 1);
    expect(page.pixels, at);
    expectTabsGone(tester);

    // The address alone (a link, the browser's back) is not an entry through
    // go(): the tab change inside the hub still opens a tab at its top.
    final router = containerOf(tester).read(routerProvider);
    router.go('/theme/hike/plan');
    await tester.pumpAndSettle();
    router.go('/theme/hike/route');
    await tester.pumpAndSettle();
    expect(shell.hikeVisit, 1);
    expectTabsInView(tester);
    expect(pageOf(tester), same(page));
    expect(page.pixels, 0);
    expect(tester.takeException(), isNull);
    await unpumpApp(tester);
  });
}
