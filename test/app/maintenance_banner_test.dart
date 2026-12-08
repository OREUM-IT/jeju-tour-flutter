// 점검 안내 띠 in the shell (src/shared/maintenance.ts maintenanceBannerHtml):
// shown while GET /api/maintenance answers on, in the three screen modes at
// 360 px, announced as a live region, and taken down when the app comes
// back after the maintenance ended.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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

void main() {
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
      // Under the header, across the whole width, nothing cut off.
      final box = tester.getRect(banner);
      expect(box.left, 0);
      expect(box.width, 360);
      expect(box.top, greaterThan(0));
      expect(tester.takeException(), isNull);
      // role="status": announced when it appears.
      final node = tester.getSemantics(banner);
      expect(node.flagsCollection.isLiveRegion, isTrue);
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

  testWidgets('the strip is also there on other screens of the shell', (
    tester,
  ) async {
    await pumpApp(
      tester,
      location: '/?community',
      client: backend(on: () => true),
    );
    await tester.pumpAndSettle();
    expect(banner, findsOneWidget);
    expect(tester.takeException(), isNull);
    await unpumpApp(tester);
  });
}

double _luminance(Color c) => c.computeLuminance();

double _contrast(Color a, Color b) {
  final la = _luminance(a), lb = _luminance(b);
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + .05) / (lo + .05);
}
