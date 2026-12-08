// Start through "/" on the web build: Flutter asks for the first focusable
// widget as soon as the browser gives the view focus, and that is before the
// first layout (the first build's autofocus makes the engine focus the view).
// The intro's 건너뛰기 button and the Navigator are siblings outside every
// route's focus scope, so the start-up layer must order them without reading
// their boxes — the console said "Bad state: RenderBox was not laid out".
import 'dart:ui' show ViewFocusDirection, ViewFocusEvent, ViewFocusState;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/app.dart';
import 'package:jeju_tour_flutter/app/intro_splash.dart';
import 'package:jeju_tour_flutter/app/router.dart';
import 'package:jeju_tour_flutter/app/shell_state.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_harness.dart';

/// The app as [pumpApp] builds it.
Future<Widget> _app({String location = '/home'}) async {
  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(preferences),
      apiClientProvider.overrideWithValue(
        ApiClient(
          client: mockHttp(),
          cookies: CommunityCookieJar(storage: MemorySecretStorage()),
        ),
      ),
      initialLocationProvider.overrideWithValue(location),
    ],
    child: const OreumApp(listenAppLinks: false),
  );
}

/// What runApp does before the first frame: the tree is built, nothing is
/// laid out yet.
void _buildWithoutLayout(WidgetTester tester, Widget app) {
  final binding = tester.binding;
  binding.attachRootWidget(binding.wrapWithDefaultView(app));
  binding.buildOwner!.buildScope(binding.rootElement!);
}

ViewFocusEvent _viewFocused(
  WidgetTester tester,
  ViewFocusDirection direction,
) => ViewFocusEvent(
  viewId: tester.view.viewId,
  state: ViewFocusState.focused,
  direction: direction,
);

void main() {
  setUp(ShellState.resetForTest);

  for (final direction in [
    ViewFocusDirection.forward,
    ViewFocusDirection.backward,
  ]) {
    testWidgets('the view takes focus (${direction.name}) before the first '
        'layout while the intro is up: nothing reads an unlaid box', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      _buildWithoutLayout(tester, await _app());
      // The condition of the defect: the intro is in the tree, not laid out.
      // (Finders that skip offstage widgets need a laid-out tree.)
      final intro = find.byType(IntroSplash, skipOffstage: false);
      expect(intro, findsOneWidget);
      expect(tester.renderObject(intro).debugNeedsLayout, isTrue);

      // The binding catches what an observer throws and reports it, so the
      // call itself always returns: the reported error is what to look at.
      tester.binding.handleViewFocusChanged(_viewFocused(tester, direction));
      expect(tester.takeException(), isNull);

      // The first frame, the intro, and then the app as before.
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('건너뛰기'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.byType(IntroSplash), findsNothing);
      await unpumpApp(tester);
    });
  }

  testWidgets('with everything laid out the intro\'s 건너뛰기 is still part of '
      'the traversal: last of the two layers, the app first', (tester) async {
    await pumpApp(tester, width: 390, height: 844);
    await tester.pump();
    expect(find.byType(IntroSplash), findsOneWidget);
    final skip = Focus.of(tester.element(find.text('건너뛰기')));

    tester.binding.handleViewFocusChanged(
      _viewFocused(tester, ViewFocusDirection.backward),
    );
    await tester.pump();
    expect(skip.hasPrimaryFocus, isTrue);

    tester.binding.handleViewFocusChanged(
      _viewFocused(tester, ViewFocusDirection.forward),
    );
    await tester.pump();
    expect(skip.hasFocus, isFalse);

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    await unpumpApp(tester);
  });

  testWidgets('the pages and the intro keep the reading order: only the two '
      'layers themselves are taken as written', (tester) async {
    await pumpApp(tester, width: 390, height: 844);
    await tester.pump();
    // A Navigator hands the policy of the group around it to its routes.
    for (final inside in [
      find.byType(Navigator).first,
      find.byType(Scaffold).first,
      find.text('건너뛰기'),
    ]) {
      expect(
        FocusTraversalGroup.maybeOf(tester.element(inside)),
        isA<ReadingOrderTraversalPolicy>(),
      );
    }
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(
      FocusTraversalGroup.maybeOf(tester.element(find.byType(Scaffold).first)),
      isA<ReadingOrderTraversalPolicy>(),
    );
    await unpumpApp(tester);
  });
}
