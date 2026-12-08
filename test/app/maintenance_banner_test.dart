// 점검 안내 띠 (src/shared/maintenance.ts maintenanceBannerHtml): shown while
// GET /api/maintenance answers on, in the three screen modes at 360 px, at
// the start of every page's scroll (the web puts it in the page flow above
// the sticky header, so it scrolls away), said once to a screen reader when
// maintenance turns on, and taken down when the app comes back after the
// maintenance ended.
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/app/header.dart';
import 'package:jeju_tour_flutter/app/router.dart';
import 'package:jeju_tour_flutter/app/shell.dart';
import 'package:jeju_tour_flutter/app/shell_state.dart';
import 'package:jeju_tour_flutter/core/maintenance.dart';
import 'package:jeju_tour_flutter/theme/theme_controller.dart';

import 'app_harness.dart';

/// The harness backend, with /api/maintenance answered by [on] and every
/// requested path kept in [asked].
MockClient backend({required bool Function() on, List<String>? asked}) =>
    MockClient((request) async {
      asked?.add(request.url.path);
      if (request.url.path.endsWith('/maintenance')) {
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

Future<void> go(WidgetTester tester, String location) async {
  ProviderScope.containerOf(
    tester.element(find.byType(AppShell)),
  ).read(routerProvider).go(location);
  await tester.pumpAndSettle();
}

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
}

double _luminance(Color c) => c.computeLuminance();

double _contrast(Color a, Color b) {
  final la = _luminance(a), lb = _luminance(b);
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + .05) / (lo + .05);
}
