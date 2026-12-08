// The header's two menus (언어 선택 and 화면 모드, both a HeaderPopover) from
// the keyboard, as the web's list that follows its button in the page
// (client/components/Header.tsx: Escape on `window`, lines 24-35; the list
// right after the button, lines 139-161): the open menu takes the focus,
// Tab goes through its rows in reading order and then leaves it, Esc closes
// it from a row or from the button, and the focus is back on the button.
// Before, the focus stayed on the button, Tab went on to the other header
// controls and Esc did nothing, however the menu had been opened.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/app.dart';
import 'package:jeju_tour_flutter/app/header.dart';
import 'package:jeju_tour_flutter/app/router.dart';
import 'package:jeju_tour_flutter/app/shell_state.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';
import 'package:jeju_tour_flutter/theme/app_theme.dart';
import 'package:jeju_tour_flutter/theme/theme_controller.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';
import 'package:jeju_tour_flutter/ui/pressable.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/rules/harness.dart';
import 'app_harness.dart';

Map<String, String>? _english;

/// The whole app at 360 × 640 in Korean, the English dictionary already in
/// the engine (no file or network loading under the test clock). With
/// [ownEngine] the app builds its own engine, which has the translation
/// service behind the 자동 번역 row.
Future<({I18n i18n, ProviderContainer container})> _pump(
  WidgetTester tester, {
  bool ownEngine = false,
  Size size = const Size(360, 640),
}) async {
  await loadPretendard();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final i18n = I18n(prefs: prefs);
  i18n.putDictionary(AppLocale.en, _english ??= dictionary(AppLocale.en));
  if (!ownEngine) I18n.install(i18n);
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      apiClientProvider.overrideWithValue(
        ApiClient(
          client: mockHttp(),
          cookies: CommunityCookieJar(storage: MemorySecretStorage()),
        ),
      ),
      initialLocationProvider.overrideWithValue('/home'),
      if (!ownEngine) i18nProvider.overrideWithValue(i18n),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const OreumApp(listenAppLinks: false),
    ),
  );
  await tester.pumpAndSettle();
  return (
    i18n: ownEngine ? container.read(i18nProvider) : i18n,
    container: container,
  );
}

/// The focus node of the header button that opens the menu of [type].
FocusNode _button(WidgetTester tester, Type type) => Focus.of(
  tester.element(
    find
        .descendant(
          of: find.byType(type),
          matching: find.byType(GestureDetector),
        )
        .first,
  ),
);

FocusNode get _primary => FocusManager.instance.primaryFocus!;

/// Whether the focus is on the open menu's panel itself (no row).
bool get _onPanel => _primary.debugLabel == 'header menu';

/// The texts inside the focused widget ('' when it is the panel or a scope).
String _focusedText() {
  if (_onPanel || _primary is FocusScopeNode) return '';
  final texts = <String>[];
  void visit(Element e) {
    final w = e.widget;
    if (w is Text && w.data != null) texts.add(w.data!);
    e.visitChildren(visit);
  }

  (_primary.context! as Element).visitChildren(visit);
  return texts.join(' | ');
}

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

Future<void> _shiftTab(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pump();
}

void main() {
  setUp(() {
    ShellState.resetForTest();
    ShellState.introSeen = true;
    ShellState.welcomeHandled = true;
  });
  tearDown(() {
    ShellState.resetForTest();
    I18n.install(I18n());
  });

  final languages = [for (final l in AppLocale.values) l.nativeName];
  Finder open(String row) => find.text(row);

  testWidgets('language menu opened with Enter: Tab goes through the twelve '
      'languages row by row, the 자동 번역 row, and then on to the next header '
      'button; Esc closes and the globe has the focus again', (tester) async {
    await _pump(tester);
    final globe = _button(tester, LocaleSwitch);
    globe.requestFocus();
    await tester.pump();
    expect(globe.hasPrimaryFocus, isTrue);

    await _key(tester, LogicalKeyboardKey.enter);
    expect(tester.takeException(), isNull);
    expect(open('English'), findsOneWidget);
    expect(_onPanel, isTrue, reason: 'the open menu took the focus');

    for (final name in languages) {
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focusedText(), name);
    }
    await _key(tester, LogicalKeyboardKey.tab);
    expect(_focusedText(), startsWith('자동 번역'));
    final mtRow = _primary;

    // Tab is not kept inside: the next stop is the header button after the
    // globe, the menu still open (the web's list sits there in the page).
    await _key(tester, LogicalKeyboardKey.tab);
    expect(open('English'), findsOneWidget);
    expect(_primary.hasPrimaryFocus && !mtRow.hasFocus, isTrue);
    expect(_primary.rect.top, lessThan(56), reason: 'a header control');
    expect(_primary.rect.left, greaterThanOrEqualTo(globe.rect.right - 0.01));
    expect(_focusedText(), isNot(anyOf(languages.map(equals).toList())));
    // … and back.
    await _shiftTab(tester);
    expect(mtRow.hasPrimaryFocus, isTrue);

    await _key(tester, LogicalKeyboardKey.escape);
    expect(tester.takeException(), isNull);
    expect(open('English'), findsNothing, reason: 'Esc closed the menu');
    expect(_button(tester, LocaleSwitch).hasPrimaryFocus, isTrue);
    await unpumpApp(tester);
  });

  testWidgets('language menu: Shift+Tab from the first language is the globe, '
      'Esc closes from there too, and Tab from the globe enters the menu', (
    tester,
  ) async {
    await _pump(tester);
    final globe = _button(tester, LocaleSwitch);
    globe.requestFocus();
    await tester.pump();
    await _key(tester, LogicalKeyboardKey.space);
    expect(open('English'), findsOneWidget);
    await _key(tester, LogicalKeyboardKey.tab);
    expect(_focusedText(), '한국어');
    await _shiftTab(tester);
    expect(globe.hasPrimaryFocus, isTrue);
    await _key(tester, LogicalKeyboardKey.tab);
    expect(_focusedText(), '한국어');
    await _shiftTab(tester);
    expect(globe.hasPrimaryFocus, isTrue);

    await _key(tester, LogicalKeyboardKey.escape);
    expect(open('English'), findsNothing);
    expect(globe.hasPrimaryFocus, isTrue);
    // Closed, Esc is no longer taken by the menu and Enter opens it again.
    await _key(tester, LogicalKeyboardKey.escape);
    await _key(tester, LogicalKeyboardKey.enter);
    expect(open('English'), findsOneWidget);
    expect(_onPanel, isTrue);
    // Enter on the panel activates nothing.
    await _key(tester, LogicalKeyboardKey.enter);
    expect(open('English'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unpumpApp(tester);
  });

  testWidgets('language menu opened by a tap: Esc closes it; a row reached '
      'with Tab and chosen with Enter changes the language and returns the '
      'focus to the globe', (tester) async {
    final app = await _pump(tester);
    await tester.tap(find.byType(LocaleSwitch));
    await tester.pumpAndSettle();
    expect(open('English'), findsOneWidget);
    expect(_onPanel, isTrue);
    await _key(tester, LogicalKeyboardKey.escape);
    expect(open('English'), findsNothing, reason: 'Esc closed the menu');
    expect(tester.takeException(), isNull);

    await tester.tap(find.byType(LocaleSwitch));
    await tester.pumpAndSettle();
    expect(open('English'), findsOneWidget);
    await _key(tester, LogicalKeyboardKey.tab);
    await _key(tester, LogicalKeyboardKey.tab);
    expect(_focusedText(), 'English');
    await _key(tester, LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(app.i18n.locale, AppLocale.en);
    expect(open('日本語'), findsNothing, reason: 'the menu closed');
    expect(_button(tester, LocaleSwitch).hasPrimaryFocus, isTrue);
    await unpumpApp(tester);
  });

  testWidgets('language menu used with the pointer only: no focus is left on '
      'the globe after an outside tap or a choice', (tester) async {
    final app = await _pump(tester);
    await tester.tap(find.byType(LocaleSwitch));
    await tester.pumpAndSettle();
    expect(_onPanel, isTrue);
    await tester.tapAt(const Offset(10, 500));
    await tester.pumpAndSettle();
    expect(open('English'), findsNothing);
    expect(_button(tester, LocaleSwitch).hasFocus, isFalse);
    expect(_primary, isA<FocusScopeNode>());

    await tester.tap(find.byType(LocaleSwitch));
    await tester.pumpAndSettle();
    await tester.tap(open('English'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(app.i18n.locale, AppLocale.en);
    expect(open('日本語'), findsNothing);
    expect(_button(tester, LocaleSwitch).hasFocus, isFalse);
    // A tap on the open menu's own button closes it (one toggle, not
    // close-then-reopen).
    await tester.tap(find.byType(LocaleSwitch));
    await tester.pumpAndSettle();
    expect(open('日本語'), findsOneWidget);
    await tester.tap(find.byType(LocaleSwitch));
    await tester.pumpAndSettle();
    expect(open('日本語'), findsNothing);
    await unpumpApp(tester);
  });

  testWidgets('on a 1280 px screen, where the menu hangs under its button, '
      'the keyboard order is the same', (tester) async {
    await _pump(tester, size: const Size(1280, 800));
    final globe = _button(tester, LocaleSwitch);
    globe.requestFocus();
    await tester.pump();
    await _key(tester, LogicalKeyboardKey.enter);
    expect(open('English'), findsOneWidget);
    expect(_onPanel, isTrue);
    for (final name in languages) {
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focusedText(), name);
    }
    await _key(tester, LogicalKeyboardKey.tab);
    expect(_focusedText(), startsWith('자동 번역'));
    await _key(tester, LogicalKeyboardKey.tab);
    expect(_primary.rect.top, lessThan(64), reason: 'a header control');
    expect(_primary.rect.left, greaterThanOrEqualTo(globe.rect.right - 0.01));
    await _shiftTab(tester);
    await _key(tester, LogicalKeyboardKey.escape);
    expect(tester.takeException(), isNull);
    expect(open('English'), findsNothing);
    expect(globe.hasPrimaryFocus, isTrue);
    await unpumpApp(tester);
  });

  testWidgets('the 자동 번역 row keeps the menu open and the focus when it is '
      'switched from the keyboard', (tester) async {
    final app = await _pump(tester, ownEngine: true);
    final globe = _button(tester, LocaleSwitch);
    globe.requestFocus();
    await tester.pump();
    await _key(tester, LogicalKeyboardKey.enter);
    for (var i = 0; i <= languages.length; i++) {
      await _key(tester, LogicalKeyboardKey.tab);
    }
    expect(_focusedText(), startsWith('자동 번역'));
    final row = _primary;
    final before = app.container.read(mtInfoProvider)!.on;
    await _key(tester, LogicalKeyboardKey.space);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(app.container.read(mtInfoProvider)!.on, !before);
    expect(open('English'), findsOneWidget, reason: 'still open');
    expect(row.hasPrimaryFocus, isTrue);
    await _key(tester, LogicalKeyboardKey.escape);
    expect(open('English'), findsNothing);
    await unpumpApp(tester);
  });

  testWidgets('screen-mode menu opened with Enter: Tab goes through 화이트 · '
      '블랙 · 한라봉, Esc closes and the button has the focus again; Enter on '
      'a row changes the mode', (tester) async {
    final app = await _pump(tester);
    final button = _button(tester, ThemeSwitch);
    button.requestFocus();
    await tester.pump();
    await _key(tester, LogicalKeyboardKey.enter);
    expect(tester.takeException(), isNull);
    expect(open('블랙'), findsOneWidget);
    expect(_onPanel, isTrue);
    for (final c in ThemeChoice.values) {
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focusedText(), c.label);
    }
    await _key(tester, LogicalKeyboardKey.escape);
    expect(open('블랙'), findsNothing, reason: 'Esc closed the menu');
    expect(_button(tester, ThemeSwitch).hasPrimaryFocus, isTrue);

    await _key(tester, LogicalKeyboardKey.enter);
    await _key(tester, LogicalKeyboardKey.tab);
    await _key(tester, LogicalKeyboardKey.tab);
    expect(_focusedText(), '블랙');
    await _key(tester, LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(app.container.read(themeControllerProvider), ThemeChoice.dark);
    expect(open('화이트'), findsNothing, reason: 'the menu closed');
    expect(_button(tester, ThemeSwitch).hasPrimaryFocus, isTrue);
    await unpumpApp(tester);
  });

  testWidgets('screen-mode menu opened by a tap: Esc closes it', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byType(ThemeSwitch));
    await tester.pumpAndSettle();
    expect(open('블랙'), findsOneWidget);
    expect(_onPanel, isTrue);
    await _key(tester, LogicalKeyboardKey.escape);
    expect(tester.takeException(), isNull);
    expect(open('블랙'), findsNothing, reason: 'Esc closed the menu');
    // Tab from the open menu's panel reaches its first row.
    await tester.tap(find.byType(ThemeSwitch));
    await tester.pumpAndSettle();
    await _key(tester, LogicalKeyboardKey.tab);
    expect(_focusedText(), '화이트');
    await _key(tester, LogicalKeyboardKey.escape);
    expect(open('블랙'), findsNothing);
    expect(_button(tester, ThemeSwitch).hasPrimaryFocus, isTrue);
    await unpumpApp(tester);
  });

  group('an outside tap on a text field', () {
    Future<FocusNode> pumpPopover(WidgetTester tester) async {
      final field = FocusNode();
      addTearDown(field.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildOreumTheme(ThemeChoice.light),
          home: Scaffold(
            body: Column(
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: HeaderPopover(
                    width: 176,
                    anchor: (context, open, toggle) => Pressable(
                      onTap: toggle,
                      builder: (_, _) => const SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(child: Text('menu')),
                      ),
                    ),
                    menu: (context, close) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final row in ['one', 'two'])
                          Pressable(
                            onTap: close,
                            builder: (_, _) =>
                                SizedBox(height: 44, child: Text(row)),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 300),
                TextField(focusNode: field),
              ],
            ),
          ),
        ),
      );
      return field;
    }

    testWidgets('keeps the focus that tap gave when the menu was opened by a '
        'tap', (tester) async {
      final field = await pumpPopover(tester);
      await tester.tap(find.text('menu'));
      await tester.pumpAndSettle();
      expect(find.text('one'), findsOneWidget);
      expect(_onPanel, isTrue);
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('one'), findsNothing, reason: 'the menu closed');
      expect(field.hasPrimaryFocus, isTrue);
    });

    testWidgets('keeps the focus that tap gave when the menu was opened from '
        'the keyboard (it is not pulled back to the button)', (tester) async {
      final field = await pumpPopover(tester);
      final button = Focus.of(
        tester.element(
          find.descendant(
            of: find.byType(HeaderPopover),
            matching: find.byType(GestureDetector),
          ),
        ),
      );
      button.requestFocus();
      await tester.pump();
      await _key(tester, LogicalKeyboardKey.enter);
      expect(find.text('one'), findsOneWidget);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focusedText(), 'one');
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('one'), findsNothing, reason: 'the menu closed');
      expect(field.hasPrimaryFocus, isTrue);
      expect(button.hasFocus, isFalse);

      // The field keeps its focus when the menu is opened by a tap and
      // closed again: only the open menu itself holds the focus meanwhile.
      await tester.tap(find.text('menu'));
      await tester.pumpAndSettle();
      expect(_onPanel, isTrue);
      await _key(tester, LogicalKeyboardKey.escape);
      expect(find.text('one'), findsNothing);
      expect(button.hasPrimaryFocus, isTrue, reason: 'Esc: a keyboard user');
    });
  });
}
