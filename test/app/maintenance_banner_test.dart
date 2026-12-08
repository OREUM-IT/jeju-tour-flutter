// 점검 안내 띠 (src/shared/maintenance.ts maintenanceBannerHtml): shown while
// GET /api/maintenance answers on, in the three screen modes at 360 px, at
// the start of every page's scroll (the web puts it in the page flow above
// the sticky header, so it scrolls away) — on the 한라산 tabs before the hub
// header, which scrolls with the tab —, said once to a screen reader when
// maintenance turns on (a second after the intro has closed, when there was
// one), and taken down when the app comes back after the maintenance ended.
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/app/app.dart';
import 'package:jeju_tour_flutter/app/footer.dart';
import 'package:jeju_tour_flutter/app/header.dart';
import 'package:jeju_tour_flutter/app/intro_splash.dart';
import 'package:jeju_tour_flutter/app/router.dart';
import 'package:jeju_tour_flutter/app/shell.dart';
import 'package:jeju_tour_flutter/app/shell_state.dart';
import 'package:jeju_tour_flutter/core/maintenance.dart';
import 'package:jeju_tour_flutter/features/hike/hike_hub.dart';
import 'package:jeju_tour_flutter/features/route/entry.dart';
import 'package:jeju_tour_flutter/theme/theme_controller.dart';
import 'package:jeju_tour_flutter/ui/page_scroll.dart';

import 'app_harness.dart';

/// The harness backend, with /api/maintenance answered by [on] ([delay]
/// after it was asked) and every requested path kept in [asked].
MockClient backend({
  required bool Function() on,
  List<String>? asked,
  Duration? delay,
}) => MockClient((request) async {
  asked?.add(request.url.path);
  if (request.url.path.endsWith('/maintenance')) {
    if (delay != null) await Future<void>.delayed(delay);
    return http.Response(
      jsonEncode({
        'success': true,
        'data': {'on': on()},
      }),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
  return mockHttp().send(request).then(http.Response.fromStream);
});

final banner = find.byKey(const ValueKey('maintenance-banner'));
final header = find.byType(AppHeader);
final spoken = find.byKey(const ValueKey('maintenance-spoken'));
final intro = find.byType(IntroSplash);

const bothSentences = '$maintenanceMessage\n$maintenanceMessageEn';

/// Every announcement the app hands to the platform (SemanticsService).
List<String> recordAnnouncements(WidgetTester tester) {
  final said = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockDecodedMessageHandler<dynamic>(
    SystemChannels.accessibility,
    (dynamic message) async {
      final event = message as Map;
      if (event['type'] == 'announce') {
        said.add((event['data'] as Map)['message'] as String);
      }
      return null;
    },
  );
  addTearDown(
    () => messenger.setMockDecodedMessageHandler<dynamic>(
      SystemChannels.accessibility,
      null,
    ),
  );
  return said;
}

ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(AppShell).first));

Future<void> go(WidgetTester tester, String location) async {
  containerOf(tester).read(routerProvider).go(location);
  await tester.pumpAndSettle();
}

/// Lets [time] pass on the test clock, a frame every 50 ms: timers fire and
/// animations run as they would, and nothing waits in real time.
Future<void> pass(WidgetTester tester, Duration time) async {
  const step = Duration(milliseconds: 50);
  for (var left = time; left > Duration.zero; left -= step) {
    await tester.pump(left < step ? left : step);
  }
}

/// The app comes back to the foreground: the server is asked again.
void resume(WidgetTester tester) {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
}

/// The intro is up for this start (the file's setUp starts without one).
void withIntro() {
  ShellState.resetForTest();
  ShellState.welcomeHandled = true;
}

const ms = Duration(milliseconds: 1);

void main() {
  // Pretendard, so the strip and the pages are measured as on a device.
  setUpAll(() async {
    final loader = FontLoader('Pretendard')
      ..addFont(rootBundle.load('assets/fonts/PretendardVariable.ttf'));
    await loader.load();
  });

  setUp(() {
    ShellState.resetForTest(deep: true);
    ShellState.introSeen = true;
    ShellState.welcomeHandled = true;
  });

  testWidgets('no strip while the server says off', (tester) async {
    final asked = <String>[];
    await pumpApp(
      tester,
      client: backend(on: () => false, asked: asked),
    );
    await tester.pumpAndSettle();
    expect(asked.where((p) => p.endsWith('/maintenance')), hasLength(1));
    expect(banner, findsNothing);
    expect(
      find.textContaining('서비스 점검 중이에요', findRichText: true),
      findsNothing,
    );
    await unpumpApp(tester);
  });

  for (final mode in ['light', 'dark', 'orange']) {
    testWidgets('the strip shows both fixed lines at 360 px ($mode)', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpApp(
        tester,
        width: 360,
        prefs: {ThemeController.key: mode},
        client: backend(on: () => true),
      );
      await tester.pumpAndSettle();
      expect(banner, findsOneWidget);
      expect(
        find.descendant(
          of: banner,
          matching: find.text(
            '$maintenanceMessage\n$maintenanceMessageEn',
            findRichText: true,
          ),
        ),
        findsOneWidget,
      );
      // Right under the header, across the whole width, nothing cut off.
      final box = tester.getRect(banner);
      expect(box.left, 0);
      expect(box.width, 360);
      expect(box.top, tester.getRect(header).bottom);
      expect(tester.takeException(), isNull);
      // Ordinary content for a screen reader: both sentences can be read,
      // but the strip is not a live region (each page has its own, so every
      // move between pages would speak it again).
      final node = tester.getSemantics(banner);
      expect(node.flagsCollection.isLiveRegion, isFalse);
      expect(node.label, contains(maintenanceMessage));
      expect(node.label, contains(maintenanceMessageEn));
      // Readable on its background in this mode (WCAG AA for small text).
      final decoration =
          tester.widget<Container>(banner).decoration! as BoxDecoration;
      final text = tester.widget<RichText>(
        find.descendant(of: banner, matching: find.byType(RichText)),
      );
      expect(
        _contrast(text.text.style!.color!, decoration.color!),
        greaterThan(4.5),
      );
      handle.dispose();
      await unpumpApp(tester);
    });
  }

  testWidgets('back in the app after the maintenance ended: the strip goes', (
    tester,
  ) async {
    var on = true;
    final asked = <String>[];
    await pumpApp(
      tester,
      client: backend(on: () => on, asked: asked),
    );
    await tester.pumpAndSettle();
    expect(banner, findsOneWidget);
    final before = asked.where((p) => p.endsWith('/maintenance')).length;

    on = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(banner, findsOneWidget, reason: 'not asked while in the background');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(asked.where((p) => p.endsWith('/maintenance')).length, before + 1);
    expect(banner, findsNothing);

    // And up again when a maintenance starts while the app was away.
    on = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(banner, findsOneWidget);
    expect(tester.takeException(), isNull);
    await unpumpApp(tester);
  });

  for (final location in [
    '/?community',
    '/theme',
    '/theme/hike/cert',
    '/course',
    '/saved',
    // The second shell (내 계정 · 데이터 출처 · 규제 확인).
    '/account',
    '/data',
    '/rules',
  ]) {
    testWidgets('the strip starts the page on other screens too ($location)', (
      tester,
    ) async {
      await pumpApp(
        tester,
        location: location,
        client: backend(on: () => true),
      );
      await tester.pumpAndSettle();
      expect(banner, findsOneWidget);
      // The first thing in the page's own scroll, across the whole width.
      final page = find.ancestor(
        of: banner,
        matching: find.byType(CustomScrollView),
      );
      expect(page, findsOneWidget);
      expect(tester.getRect(banner).top, tester.getRect(page).top);
      expect(tester.getRect(banner).left, 0);
      expect(tester.getRect(banner).width, 360);
      expect(tester.takeException(), isNull);
      await unpumpApp(tester);
    });
  }

  testWidgets('the strip scrolls away with the page; the header stays', (
    tester,
  ) async {
    await pumpApp(
      tester,
      width: 360,
      height: 640,
      client: backend(on: () => true),
    );
    await tester.pumpAndSettle();
    final headerBox = tester.getRect(header);
    final strip = tester.getRect(banner);
    expect(strip.top, headerBox.bottom);
    expect(strip.height, greaterThan(40));
    // The page's own scroll starts right under the header: the strip is in
    // it, not a row above it that takes room from the page.
    final page = find.byWidget(
      tester.widget(
        find.ancestor(of: banner, matching: find.byType(CustomScrollView)),
      ),
    );
    expect(tester.getRect(page).top, headerBox.bottom);

    await tester.drag(page, Offset(0, -(strip.height + 120)));
    await tester.pumpAndSettle();
    expect(tester.getRect(header), headerBox);
    expect(banner, findsNothing, reason: 'scrolled out of view');
    expect(
      find.textContaining('서비스 점검 중이에요', findRichText: true),
      findsNothing,
    );

    // Back at the top of the page it is there again.
    await tester.drag(page, Offset(0, strip.height + 400));
    await tester.pumpAndSettle();
    expect(tester.getRect(banner), strip);
    expect(tester.takeException(), isNull);
    await unpumpApp(tester);
  });

  // The 한라산 hub is one page flow on every tab (HikeHub.tsx): the strip is
  // the first thing under the app header and the hub header (back link,
  // title, tab strip) follows it in the same scroll.
  testWidgets('한라산 경로 · 인증 · 날씨: the strip is at the start of the page '
      'as on 플래너, before the hub header; one strip on stage', (tester) async {
    await pumpApp(
      tester,
      width: 360,
      height: 640,
      location: '/theme/hike/plan',
      client: backend(on: () => true),
    );
    await tester.pumpAndSettle();
    expect(banner, findsOneWidget);
    final onPlan = tester.getRect(banner);
    // Under the app header (and the shell's line about the failed meta
    // request, which the harness backend causes on the hub).
    expect(onPlan.top, greaterThanOrEqualTo(tester.getRect(header).bottom));
    expect(onPlan.top, lessThan(tester.getRect(header).bottom + 60));

    for (final tab in ['route', 'cert', 'weather']) {
      await go(tester, '/theme/hike/$tab');
      // The planner (and after it 코스 그리기) stay mounted while hidden:
      // only the strip of the tab on stage is found.
      expect(banner, findsOneWidget, reason: tab);
      final strip = tester.getRect(banner);
      expect(strip, onPlan, reason: tab);
      final page = find.ancestor(
        of: banner,
        matching: find.byType(CustomScrollView),
      );
      expect(page, findsOneWidget, reason: tab);
      expect(tester.getRect(page).top, strip.top, reason: tab);
      // The hub header follows in the same scroll, with its top padding.
      expect(find.byType(HikeHubHeader), findsOneWidget, reason: tab);
      expect(
        find.descendant(of: page, matching: find.byType(HikeHubHeader)),
        findsOneWidget,
        reason: tab,
      );
      expect(
        tester.getRect(find.byType(HikeHubHeader)).top,
        strip.bottom + 24,
        reason: tab,
      );
      expect(tester.takeException(), isNull, reason: tab);
    }
    await unpumpApp(tester);
  });

  testWidgets('한라산 tabs without maintenance: the hub header scrolls with '
      'the tab and the footer ends the scroll', (tester) async {
    await pumpApp(
      tester,
      width: 360,
      height: 640,
      location: '/theme/hike/cert',
      client: backend(on: () => false),
    );
    await tester.pumpAndSettle();
    for (final tab in ['cert', 'weather', 'route']) {
      await go(tester, '/theme/hike/$tab');
      expect(banner, findsNothing);
      final tabs = find.byType(HikeTabs);
      expect(tabs, findsOneWidget, reason: tab);
      // (Found through the tab strip now; it has to be found without it
      // once the strip is scrolled away.)
      final page = find.byWidget(
        tester.widget(
          find.ancestor(of: tabs, matching: find.byType(CustomScrollView)),
        ),
      );
      expect(page, findsOneWidget, reason: tab);
      // The page's scroll is everything under the app header's area.
      final area = tester.getRect(page);
      expect(
        tester.getRect(find.byType(HikeHubHeader)).top,
        area.top + 24,
        reason: tab,
      );
      // Scrolled to its end: the hub header is gone and the footer is the
      // last thing on the page.
      final position = tester
          .state<ScrollableState>(
            find.descendant(of: page, matching: find.byType(Scrollable)).first,
          )
          .position;
      expect(position.maxScrollExtent, greaterThan(400), reason: tab);
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(find.byType(HikeTabs), findsNothing, reason: tab);
      final footer = find.descendant(
        of: page,
        matching: find.byType(AppFooter),
      );
      expect(footer, findsOneWidget, reason: tab);
      expect(tester.getRect(footer).bottom, area.bottom, reason: tab);
      expect(tester.takeException(), isNull, reason: tab);
    }
    await unpumpApp(tester);
  });

  testWidgets('코스 그리기 is back at its top when the tab is opened again: '
      'the tab strip is in view', (tester) async {
    await pumpApp(
      tester,
      width: 360,
      height: 640,
      location: '/theme/hike/route',
      client: backend(on: () => true),
    );
    await tester.pumpAndSettle();
    Finder page() =>
        find.ancestor(of: banner, matching: find.byType(CustomScrollView));
    // Where the strip and the tab strip are, measured from the page's top
    // (the shell's line about the failed meta request comes and goes above).
    double fromTop(Finder what) =>
        tester.getRect(what).top - tester.getRect(page()).top;
    expect(fromTop(banner), 0);
    final tabs = fromTop(find.byType(HikeTabs));
    expect(tabs, greaterThan(tester.getRect(banner).height));
    // What the hub gives the tab's page as its start (strip, hub header):
    // the nearest PageChrome above the tab; the shell's is the outermost.
    Finder chromes() => find.ancestor(
      of: find.byType(RouteEntry, skipOffstage: false),
      matching: find.byType(PageChrome, skipOffstage: false),
    );
    WidgetBuilder? start() => tester.widget<PageChrome>(chromes().first).top;
    final builder = start();
    expect(builder, isNotNull);
    expect(chromes(), findsNWidgets(2));
    expect(tester.widget<PageChrome>(chromes().last).top, isNot(same(builder)));

    await tester.drag(page(), const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(banner, findsNothing, reason: 'scrolled out of view');
    expect(find.byType(HikeTabs), findsNothing, reason: 'scrolled with it');

    // To the planner (코스 그리기 stays mounted, with its offset) and back.
    await go(tester, '/theme/hike/plan');
    expect(banner, findsOneWidget);
    expect(start(), same(builder));
    await go(tester, '/theme/hike/route');
    expect(banner, findsOneWidget);
    expect(fromTop(banner), 0);
    expect(find.byType(HikeTabs), findsOneWidget);
    expect(fromTop(find.byType(HikeTabs)), tabs);
    // The hub was rebuilt twice; the page was not told that its start
    // changed (PageChrome notifies when the builder is another one).
    expect(start(), same(builder));
    expect(tester.takeException(), isNull);
    await unpumpApp(tester);
  });

  testWidgets('landscape with a notch: the text keeps clear of the side '
      'insets, the colour runs from edge to edge', (tester) async {
    tester.view.padding = const FakeViewPadding(top: 24, left: 44, right: 44);
    tester.view.viewPadding = const FakeViewPadding(
      top: 24,
      left: 44,
      right: 44,
    );
    addTearDown(tester.view.reset);
    await pumpApp(
      tester,
      width: 640,
      height: 360,
      client: backend(on: () => true),
    );
    await tester.pumpAndSettle();
    final strip = tester.getRect(banner);
    expect(strip.left, 0);
    expect(strip.width, 640);
    final text = tester.getRect(
      find.descendant(of: banner, matching: find.byType(RichText)),
    );
    // The inset plus the page gutter (16 below 768) on each side.
    expect(text.left, greaterThanOrEqualTo(44 + 16));
    expect(text.right, lessThanOrEqualTo(640 - 44 - 16));
    await unpumpApp(tester);
  });

  // Large text, a small phone and the keyboard on 내 계정: with a fixed strip
  // the header and the strip were taller than what the keyboard leaves and
  // the shell overflowed; the page got no height at all.
  for (final (width, height, keyboard) in [
    (640.0, 360.0, 190.0),
    (360.0, 640.0, 290.0),
  ]) {
    testWidgets('large text and the keyboard on 내 계정 at '
        '${width.toInt()}×${height.toInt()}: nothing overflows and the '
        'e-mail field is in view', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.padding = const FakeViewPadding(top: 24);
      tester.view.viewPadding = const FakeViewPadding(top: 24);
      addTearDown(tester.view.reset);
      await pumpApp(
        tester,
        width: width,
        height: height,
        location: '/account',
        client: backend(on: () => true),
      );
      await tester.pumpAndSettle();
      expect(banner, findsOneWidget);
      expect(tester.takeException(), isNull);

      final email = find.byKey(const ValueKey('member-email'));
      await tester.ensureVisible(email);
      await tester.pumpAndSettle();
      await tester.tap(email);
      await tester.pump();
      // The keyboard comes up.
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // What is left for the page: from the header to the keyboard.
      final top = tester.getRect(header).bottom;
      final bottom = height - keyboard;
      final page = tester.getRect(
        find.ancestor(of: email, matching: find.byType(CustomScrollView)),
      );
      expect(page.top, top);
      expect(page.bottom, bottom);
      expect(page.height, greaterThan(60));
      final field = tester.getRect(email);
      final inView = math.min(field.bottom, bottom) - math.max(field.top, top);
      expect(inView, greaterThan(24), reason: 'field $field in $top–$bottom');
      await unpumpApp(tester);
    });
  }

  testWidgets('said once when maintenance turns on, not again on a move '
      'between the two shells', (tester) async {
    final handle = tester.ensureSemantics();
    final said = recordAnnouncements(tester);
    var on = false;
    await pumpApp(tester, client: backend(on: () => on));
    await tester.pumpAndSettle();
    expect(said, isEmpty);

    // Maintenance starts while the app was away.
    on = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(banner, findsOneWidget);
    expect(said, [bothSentences]);
    // Announced by the platform call: no extra live region is needed.
    expect(spoken, findsNothing);

    // 홈 → 내 계정 (the other shell) → 홈: a new strip each time, read as
    // ordinary content, and nothing is said again.
    await go(tester, '/account');
    expect(banner, findsOneWidget);
    expect(tester.getSemantics(banner).flagsCollection.isLiveRegion, isFalse);
    expect(tester.getSemantics(banner).label, contains(maintenanceMessage));
    await go(tester, '/rules');
    await go(tester, '/home');
    expect(banner, findsOneWidget);
    expect(tester.getSemantics(banner).flagsCollection.isLiveRegion, isFalse);
    expect(said, [bothSentences]);

    // Asking again while it is still on says nothing either.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(said, [bothSentences]);

    // Over, and on again later: that is a new notice.
    on = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(banner, findsNothing);
    on = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(said, [bothSentences, bothSentences]);
    expect(tester.takeException(), isNull);
    handle.dispose();
    await unpumpApp(tester);
  });

  testWidgets('maintenance already on at start is said once', (tester) async {
    final said = recordAnnouncements(tester);
    await pumpApp(tester, client: backend(on: () => true));
    await tester.pumpAndSettle();
    expect(said, [bothSentences]);
    await go(tester, '/account');
    await go(tester, '/home');
    expect(said, [bothSentences]);
    await unpumpApp(tester);
  });

  // Android has deprecated announcements (MediaQuery.supportsAnnounce is
  // false there): one live region that outlives the pages speaks instead.
  testWidgets('where the platform takes no announcement: one live region '
      'that stays the same across the two shells', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures();
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final handle = tester.ensureSemantics();
    final said = recordAnnouncements(tester);
    var on = false;
    await pumpApp(tester, client: backend(on: () => on));
    await tester.pumpAndSettle();
    expect(spoken, findsNothing);

    on = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(said, isEmpty);
    expect(spoken, findsOneWidget);
    final node = tester.getSemantics(spoken);
    expect(node.flagsCollection.isLiveRegion, isTrue);
    expect(node.label, bothSentences);
    expect(tester.getSemantics(banner).flagsCollection.isLiveRegion, isFalse);

    await go(tester, '/account');
    expect(tester.getSemantics(spoken).id, node.id);
    expect(tester.getSemantics(banner).flagsCollection.isLiveRegion, isFalse);
    await go(tester, '/home');
    expect(tester.getSemantics(spoken).id, node.id);
    expect(said, isEmpty);

    on = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(spoken, findsNothing);
    expect(tester.takeException(), isNull);
    handle.dispose();
    await unpumpApp(tester);
  });

  // A cold start has the intro (3 s and its fade) on stage when the answer
  // arrives. What is said then is cut off when the intro closes, so the
  // notice waits until a second after it.
  group('with the intro on stage', () {
    testWidgets('maintenance on at start: nothing is said while the intro is '
        'up, once a second after it has closed, and not again under '
        'REPLAY', (tester) async {
      withIntro();
      final handle = tester.ensureSemantics();
      final said = recordAnnouncements(tester);
      await pumpApp(tester, client: backend(on: () => true));
      await pass(tester, ms * 500);
      expect(intro, findsOneWidget);
      expect(containerOf(tester).read(maintenanceProvider).on, isTrue);
      expect(said, isEmpty);
      await pass(tester, ms * 2400);
      expect(intro, findsOneWidget);
      expect(said, isEmpty);

      // 3.5 s: the intro has closed (3 s and the 300 ms fade).
      await pass(tester, ms * 600);
      expect(intro, findsNothing);
      expect(banner, findsOneWidget);
      expect(said, isEmpty, reason: 'not in the moment the intro closes');
      await pass(tester, ms * 700);
      expect(said, isEmpty, reason: 'less than a second after the close');
      await pass(tester, ms * 300);
      expect(said, [bothSentences]);
      // The platform call is the notice: no live region next to it.
      expect(spoken, findsNothing);

      // REPLAY: the intro runs again, the notice is not said again.
      containerOf(tester).read(shellStateProvider).replayIntro();
      await pass(tester, ms * 500);
      expect(intro, findsOneWidget);
      await pass(tester, const Duration(seconds: 6));
      expect(intro, findsNothing);
      expect(said, [bothSentences]);
      expect(tester.takeException(), isNull);
      handle.dispose();
      await unpumpApp(tester);
    });

    testWidgets('where the platform takes no announcement: the answer '
        'neither starts the intro again nor mounts the live region under '
        'it; the region comes a second after the intro has closed and is '
        'the same node under REPLAY', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures();
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      withIntro();
      final handle = tester.ensureSemantics();
      final said = recordAnnouncements(tester);
      // The server answers one second into the intro.
      await pumpApp(
        tester,
        client: backend(on: () => true, delay: const Duration(seconds: 1)),
      );
      await pass(tester, ms * 500);
      final running = tester.state(intro);
      expect(containerOf(tester).read(maintenanceProvider).on, isFalse);
      await pass(tester, ms * 1000);
      expect(containerOf(tester).read(maintenanceProvider).on, isTrue);
      expect(tester.state(intro), same(running));
      expect(spoken, findsNothing);
      await pass(tester, ms * 1400);
      expect(tester.state(intro), same(running));

      // 3.5 s after the start — not after the answer — the intro is closed.
      await pass(tester, ms * 600);
      expect(intro, findsNothing);
      expect(spoken, findsNothing, reason: 'not in the frame the intro closes');
      await pass(tester, ms * 700);
      expect(spoken, findsNothing);
      await pass(tester, ms * 300);
      expect(spoken, findsOneWidget);
      final node = tester.getSemantics(spoken);
      expect(node.flagsCollection.isLiveRegion, isTrue);
      expect(node.label, bothSentences);
      final element = tester.element(spoken);

      // REPLAY: the region is not taken away and put back (it would be
      // spoken again), under the intro and after it.
      containerOf(tester).read(shellStateProvider).replayIntro();
      await pass(tester, ms * 500);
      expect(intro, findsOneWidget);
      expect(tester.element(spoken), same(element));
      expect(tester.getSemantics(spoken).id, node.id);
      await pass(tester, const Duration(seconds: 6));
      expect(intro, findsNothing);
      expect(tester.element(spoken), same(element));
      expect(tester.getSemantics(spoken).id, node.id);
      expect(said, isEmpty);
      expect(tester.takeException(), isNull);
      handle.dispose();
      await unpumpApp(tester);
    });

    for (final announce in [true, false]) {
      final platform = announce
          ? 'a platform that takes announcements'
          : 'a platform that takes none';

      /// Whether the notice has been given, the way of this platform.
      void expectNotice(
        List<String> said, {
        required bool given,
        String? reason,
      }) {
        if (announce) {
          expect(said, given ? [bothSentences] : isEmpty, reason: reason);
          expect(spoken, findsNothing);
        } else {
          expect(said, isEmpty);
          expect(spoken, given ? findsOneWidget : findsNothing, reason: reason);
        }
      }

      testWidgets('$platform: a maintenance that ends while the intro is up '
          'is not announced; one that starts later is, at once', (
        tester,
      ) async {
        if (!announce) {
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures();
          addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
          );
        }
        withIntro();
        final said = recordAnnouncements(tester);
        var on = true;
        await pumpApp(tester, client: backend(on: () => on));
        await pass(tester, ms * 500);
        expect(containerOf(tester).read(maintenanceProvider).on, isTrue);

        // Over before the intro is.
        on = false;
        resume(tester);
        await pass(tester, ms * 500);
        expect(intro, findsOneWidget);
        expect(containerOf(tester).read(maintenanceProvider).on, isFalse);
        await pass(tester, const Duration(seconds: 5));
        expect(intro, findsNothing);
        expectNotice(said, given: false);

        // No intro on stage now: a maintenance that starts is said at once.
        on = true;
        resume(tester);
        await pass(tester, ms * 100);
        expect(banner, findsOneWidget);
        expectNotice(said, given: true);
        await pass(tester, const Duration(seconds: 2));
        expectNotice(said, given: true);
        expect(tester.takeException(), isNull);
        await unpumpApp(tester);
      });

      testWidgets('$platform: a maintenance that ends in the second after '
          'the intro closed is not announced', (tester) async {
        if (!announce) {
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures();
          addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
          );
        }
        withIntro();
        final said = recordAnnouncements(tester);
        var on = true;
        await pumpApp(tester, client: backend(on: () => on));
        await pass(tester, ms * 3500);
        expect(intro, findsNothing);
        expect(banner, findsOneWidget);
        on = false;
        resume(tester);
        await pass(tester, const Duration(seconds: 3));
        expect(banner, findsNothing);
        expectNotice(said, given: false);
        expect(tester.takeException(), isNull);
        await unpumpApp(tester);
      });

      // The answer can also come just after the intro: a slow one at a cold
      // start (the request may take 4 s), or an ordinary one when the intro
      // was skipped. The second after the close is kept clear as well.
      testWidgets('$platform: an answer in the second after the intro '
          'closed is not announced at once, but when that second is over', (
        tester,
      ) async {
        if (!announce) {
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures();
          addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
          );
        }
        withIntro();
        final said = recordAnnouncements(tester);
        await pumpApp(
          tester,
          client: backend(on: () => true, delay: ms * 3500),
        );
        await pass(tester, ms * 3400);
        expect(intro, findsNothing, reason: 'closed at 3.3 s');
        expect(containerOf(tester).read(maintenanceProvider).on, isFalse);
        await pass(tester, ms * 200);
        // 3.6 s: the answer is here, 300 ms after the close.
        expect(containerOf(tester).read(maintenanceProvider).on, isTrue);
        expect(banner, findsOneWidget);
        expectNotice(said, given: false);
        await pass(tester, ms * 600);
        expectNotice(said, given: false);
        // 4.4 s: the second after the close (3.3 s) is over.
        await pass(tester, ms * 200);
        expectNotice(said, given: true);
        await pass(tester, const Duration(seconds: 3));
        expectNotice(said, given: true);
        expect(tester.takeException(), isNull);
        await unpumpApp(tester);
      });

      testWidgets('$platform: 건너뛰기 at once and the answer 200 ms after '
          'the intro closed: announced a second after the close', (
        tester,
      ) async {
        if (!announce) {
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures();
          addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
          );
        }
        withIntro();
        final said = recordAnnouncements(tester);
        await pumpApp(
          tester,
          client: backend(on: () => true, delay: ms * 500),
        );
        await tester.tap(find.text('건너뛰기'));
        // The 300 ms fade, then the intro is closed.
        await pass(tester, ms * 250);
        expect(intro, findsOneWidget);
        await pass(tester, ms * 100);
        expect(intro, findsNothing);
        expect(containerOf(tester).read(maintenanceProvider).on, isFalse);
        // 0.6 s: the answer came at 0.5 s.
        await pass(tester, ms * 250);
        expect(containerOf(tester).read(maintenanceProvider).on, isTrue);
        expect(banner, findsOneWidget);
        expectNotice(said, given: false);
        await pass(tester, ms * 600);
        expectNotice(said, given: false, reason: '0.9 s after the close');
        // 1.4 s: a second after the close (0.3 s).
        await pass(tester, ms * 200);
        expectNotice(said, given: true);
        await pass(tester, const Duration(seconds: 3));
        expectNotice(said, given: true);
        expect(tester.takeException(), isNull);
        await unpumpApp(tester);
      });

      // Off and on again inside that second: the second notice waits like
      // the first, and is the only one.
      testWidgets('$platform: a maintenance that ends and starts again in '
          'the second after the intro closed is announced once, when the '
          'second is over', (tester) async {
        if (!announce) {
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures();
          addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
          );
        }
        withIntro();
        final said = recordAnnouncements(tester);
        var on = true;
        await pumpApp(tester, client: backend(on: () => on));
        await pass(tester, ms * 3400);
        expect(intro, findsNothing, reason: 'closed at 3.3 s');
        on = false;
        resume(tester);
        await pass(tester, ms * 200);
        expect(containerOf(tester).read(maintenanceProvider).on, isFalse);
        on = true;
        resume(tester);
        await pass(tester, ms * 200);
        // 3.8 s.
        expect(containerOf(tester).read(maintenanceProvider).on, isTrue);
        expectNotice(said, given: false);
        await pass(tester, ms * 400);
        expectNotice(said, given: false);
        await pass(tester, ms * 200);
        expectNotice(said, given: true);
        await pass(tester, const Duration(seconds: 3));
        expectNotice(said, given: true);
        expect(tester.takeException(), isNull);
        await unpumpApp(tester);
      });
    }

    // REPLAY in the second after the close, and that intro skipped: the
    // second starts again at the new close.
    testWidgets('REPLAY and 건너뛰기 in the second after the intro closed: '
        'the notice comes a second after the second close', (tester) async {
      withIntro();
      final said = recordAnnouncements(tester);
      await pumpApp(tester, client: backend(on: () => true));
      await pass(tester, ms * 3400);
      expect(intro, findsNothing, reason: 'closed at 3.3 s');
      await pass(tester, ms * 400);
      expect(said, isEmpty);

      // 3.8 s: the intro again, skipped at once; closed at 4.1 s.
      containerOf(tester).read(shellStateProvider).replayIntro();
      await tester.pump();
      expect(intro, findsOneWidget);
      await tester.tap(find.text('건너뛰기'));
      await pass(tester, ms * 350);
      expect(intro, findsNothing);
      // 4.9 s: more than a second after the first close, less than one
      // after the second.
      await pass(tester, ms * 750);
      expect(said, isEmpty);
      await pass(tester, ms * 400);
      expect(said, [bothSentences]);
      await pass(tester, const Duration(seconds: 3));
      expect(said, [bothSentences]);
      expect(tester.takeException(), isNull);
      await unpumpApp(tester);
    });

    // REPLAY while the live region is mounted: the region goes when the
    // maintenance ends, and the layer in front of it — the intro — must stay
    // the widget it was (it started again from its first frame).
    testWidgets('the live region going or coming under a replayed intro '
        'leaves the intro running; a maintenance that starts under it waits '
        'for its end', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures();
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      var on = true;
      await pumpApp(tester, client: backend(on: () => on));
      await tester.pumpAndSettle();
      // No intro at this start: the region is there at once.
      expect(spoken, findsOneWidget);

      containerOf(tester).read(shellStateProvider).replayIntro();
      await pass(tester, ms * 500);
      final running = tester.state(intro);
      expect(spoken, findsOneWidget);

      on = false;
      resume(tester);
      await pass(tester, ms * 300);
      expect(spoken, findsNothing);
      expect(tester.state(intro), same(running));

      on = true;
      resume(tester);
      await pass(tester, ms * 300);
      expect(containerOf(tester).read(maintenanceProvider).on, isTrue);
      expect(spoken, findsNothing, reason: 'held while the intro is up');
      expect(tester.state(intro), same(running));

      // 3.6 s after REPLAY the intro is closed; the region a second later.
      await pass(tester, ms * 2500);
      expect(intro, findsNothing);
      expect(spoken, findsNothing);
      await pass(tester, ms * 1200);
      expect(spoken, findsOneWidget);
      expect(tester.takeException(), isNull);
      await unpumpApp(tester);
    });

    test('the notice waits one second after the intro, as Flutter\'s Form '
        'does before its own announcement', () {
      expect(maintenanceNoticeDelay, const Duration(seconds: 1));
    });
  });
}

double _luminance(Color c) => c.computeLuminance();

double _contrast(Color a, Color b) {
  final la = _luminance(a), lb = _luminance(b);
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + .05) / (lo + .05);
}
