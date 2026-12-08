// The twelve-language menu, the header and the trip calendar with Russian ·
// Spanish · Vietnamese on screen (client/components/Header.tsx LocaleSwitch,
// features/course/TripCalendar.tsx). Text is measured with the bundled
// Pretendard and the bundled dictionaries.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/app.dart';
import 'package:jeju_tour_flutter/app/header.dart';
import 'package:jeju_tour_flutter/app/router.dart';
import 'package:jeju_tour_flutter/app/shell_state.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:jeju_tour_flutter/features/course/trip_calendar.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';
import 'package:jeju_tour_flutter/ui/pressable.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/app_harness.dart';
import '../features/rules/harness.dart';

const _newLocales = [AppLocale.ru, AppLocale.es, AppLocale.vi];

final _dictionaries = <AppLocale, Map<String, String>>{};

/// Pumps the whole app with the bundled dictionaries already in the engine
/// (no file or network loading under the test clock).
Future<({I18n i18n, SharedPreferences prefs})> _pump(
  WidgetTester tester, {
  required double width,
  double height = 640,
  AppLocale locale = AppLocale.ko,
}) async {
  await loadPretendard();
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({
    if (locale != AppLocale.ko) I18n.localeKey: locale.code,
  });
  final prefs = await SharedPreferences.getInstance();
  final i18n = I18n(prefs: prefs);
  for (final l in [AppLocale.en, ..._newLocales]) {
    i18n.putDictionary(l, _dictionaries[l] ??= dictionary(l));
  }
  I18n.install(i18n);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        apiClientProvider.overrideWithValue(
          ApiClient(
            client: mockHttp(),
            cookies: CommunityCookieJar(storage: MemorySecretStorage()),
          ),
        ),
        initialLocationProvider.overrideWithValue('/home'),
        i18nProvider.overrideWithValue(i18n),
      ],
      child: const OreumApp(listenAppLinks: false),
    ),
  );
  await tester.pumpAndSettle();
  return (i18n: i18n, prefs: prefs);
}

ScrollPosition _menuScroll(WidgetTester tester) {
  final view = find.ancestor(
    of: find.text('English'),
    matching: find.byType(SingleChildScrollView),
  );
  return tester
      .state<ScrollableState>(
        find.descendant(of: view.first, matching: find.byType(Scrollable)),
      )
      .position;
}

void main() {
  setUp(() {
    ShellState.resetForTest();
    // Start after the intro and without the welcome modal.
    ShellState.introSeen = true;
    ShellState.welcomeHandled = true;
  });
  tearDown(() => I18n.install(I18n()));

  const names = [
    '한국어',
    'English',
    '日本語',
    '简体中文',
    '繁體中文',
    '廣東話',
    'ไทย',
    'Bahasa Indonesia',
    'Bahasa Melayu',
    'Русский',
    'Español',
    'Tiếng Việt',
  ];

  /// The tappable cell of a language.
  Rect cell(WidgetTester tester, String name) => tester.getRect(
    find.ancestor(of: find.text(name), matching: find.byType(Pressable)).first,
  );

  Rect panelRect(WidgetTester tester) => tester.getRect(
    find
        .ancestor(
          of: find.text('English'),
          matching: find.byType(SingleChildScrollView),
        )
        .first,
  );

  /// The web's grid (Header.tsx `w-72 grid-cols-2 gap-0.5`, rows `min-h-11`):
  /// two equal columns in row-major order, 44 px rows 2 px apart.
  void expectGrid(WidgetTester tester) {
    for (final n in names) {
      expect(find.text(n), findsOneWidget, reason: n);
    }
    final cells = [for (final n in names) cell(tester, n)];
    for (var i = 0; i < cells.length; i += 2) {
      final left = cells[i], right = cells[i + 1];
      expect(left.top, right.top, reason: '${names[i]} | ${names[i + 1]}');
      expect(left.left, cells[0].left, reason: names[i]);
      expect(right.left, cells[1].left, reason: names[i + 1]);
      expect(left.width, closeTo(right.width, 0.01), reason: names[i]);
      expect(right.left - left.right, 2, reason: names[i]);
      expect(left.height, 44, reason: names[i]);
      expect(right.height, 44, reason: names[i + 1]);
      if (i >= 2) {
        expect(left.top - cells[i - 2].top, 46, reason: names[i]);
      }
    }
    // The divider and the translation switch use both columns.
    final mt = tester.getRect(
      find
          .ancestor(of: find.text('자동 번역'), matching: find.byType(Pressable))
          .first,
    );
    expect(mt.left, cells[0].left);
    expect(mt.right, cells[1].right);
    expect(mt.top, greaterThan(cells.last.bottom));
    expect(mt.height, greaterThanOrEqualTo(44));
    final divider = tester.getRect(find.byType(Divider).last);
    expect(divider.left, cells[0].left);
    expect(divider.right, cells[1].right);
    expect(divider.top, greaterThan(cells.last.bottom));
    expect(divider.bottom, lessThan(mt.top));
  }

  testWidgets('the language menu is the web\'s two-column grid of the twelve '
      'languages, all on screen on a 360 × 640 phone', (tester) async {
    final app = await _pump(tester, width: 360);
    await tester.tap(find.byType(LocaleSwitch));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    expect([for (final l in AppLocale.values) l.nativeName], names);
    expectGrid(tester);

    // A 288 px panel, 12 px from the right edge, wholly on the screen.
    final panel = panelRect(tester);
    // (The list sits inside the panel's 1 px border and 4 px padding.)
    expect(panel.width, 288 - 2 * 5);
    expect(panel.right, 360 - 12 - 5);
    expect(panel.left, greaterThanOrEqualTo(0));
    expect(panel.bottom, lessThanOrEqualTo(640));
    // Nothing to scroll: the twelve languages and the switch are in view.
    expect(_menuScroll(tester).maxScrollExtent, 0);
    for (final n in names) {
      expect(find.text(n).hitTestable(), findsOneWidget, reason: n);
      expect(cell(tester, n).bottom, lessThanOrEqualTo(panel.bottom));
    }
    expect(find.text('자동 번역').hitTestable(), findsOneWidget);
    expect(
      tester.getRect(find.text('자동 번역')).bottom,
      lessThanOrEqualTo(panel.bottom),
    );

    await tester.tap(find.text('Tiếng Việt'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(app.i18n.locale, AppLocale.vi);
    expect(app.prefs.getString('oreum-locale'), 'vi');
    expect(find.text('English'), findsNothing, reason: 'the menu closed');
    expect(
      find.bySemanticsLabel('Chọn ngôn ngữ, hiện tại: Tiếng Việt'),
      findsOneWidget,
    );
    await unpumpApp(tester);
  });

  testWidgets('on a phone held sideways (640 × 360) all twelve languages show '
      'without scrolling and the translation switch is one scroll away', (
    tester,
  ) async {
    final app = await _pump(tester, width: 640, height: 360);
    await tester.tap(find.byType(LocaleSwitch));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expectGrid(tester);

    final panel = panelRect(tester);
    expect(panel.left, greaterThanOrEqualTo(0));
    expect(panel.right, lessThanOrEqualTo(640));
    expect(panel.bottom, lessThanOrEqualTo(360));
    final scroll = _menuScroll(tester);
    expect(scroll.pixels, 0);
    for (final n in names) {
      expect(find.text(n).hitTestable(), findsOneWidget, reason: n);
      final c = cell(tester, n);
      expect(c.top, greaterThanOrEqualTo(panel.top), reason: n);
      expect(c.bottom, lessThanOrEqualTo(panel.bottom), reason: n);
    }
    // The panel is capped at the screen height − 72 and scrolls for the rest.
    expect(scroll.maxScrollExtent, greaterThan(0));
    await tester.ensureVisible(find.text('자동 번역'));
    await tester.pumpAndSettle();
    expect(scroll.pixels, greaterThan(0));
    expect(find.text('자동 번역').hitTestable(), findsOneWidget);
    expect(
      tester.getRect(find.text('자동 번역')).bottom,
      lessThanOrEqualTo(panel.bottom),
    );

    // A language of the last row is chosen straight away after scrolling
    // back (no hunting below a fold).
    await tester.ensureVisible(find.text('Русский'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Русский'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(app.i18n.locale, AppLocale.ru);
    await unpumpApp(tester);
  });

  testWidgets('on a tall screen the same menu needs no scrolling', (
    tester,
  ) async {
    await _pump(tester, width: 360, height: 900);
    await tester.tap(find.byType(LocaleSwitch));
    await tester.pumpAndSettle();
    expect(_menuScroll(tester).maxScrollExtent, 0);
    expectGrid(tester);
    expect(find.text('Tiếng Việt').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unpumpApp(tester);
  });

  testWidgets('the header keeps its size in Russian · Spanish · Vietnamese '
      '(the control shows a fixed label, never the language name)', (
    tester,
  ) async {
    for (final width in [360.0, 640.0, 1280.0]) {
      await _pump(tester, width: width);
      final korean = tester.getSize(find.byType(LocaleSwitch));
      await unpumpApp(tester);
      for (final l in _newLocales) {
        final app = await _pump(tester, width: width, locale: l);
        final reason = '${l.code} at $width';
        expect(tester.takeException(), isNull, reason: reason);
        expect(app.i18n.locale, l, reason: reason);
        expect(tester.getSize(find.byType(LocaleSwitch)), korean);
        expect(
          find.descendant(
            of: find.byType(LocaleSwitch),
            matching: find.text(l.nativeName),
          ),
          findsNothing,
          reason: reason,
        );
        expect(
          find.bySemanticsLabel(
            app.i18n.t('언어 선택, 지금 {name}', {'name': l.nativeName}),
          ),
          findsOneWidget,
          reason: reason,
        );
        // The menu opens in that language without overflowing.
        await tester.tap(find.byType(LocaleSwitch));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: reason);
        expect(find.text(l.nativeName), findsOneWidget, reason: reason);
        expect(find.text(app.i18n.t('자동 번역')), findsOneWidget);
        expect(app.i18n.t('자동 번역'), isNot('자동 번역'));
        await unpumpApp(tester);
      }
    }
  });

  group('trip calendar', () {
    const headers = {
      AppLocale.ru: ['вс', 'пн', 'вт', 'ср', 'чт', 'пт', 'сб'],
      AppLocale.es: ['dom', 'lun', 'mar', 'mié', 'jue', 'vie', 'sáb'],
      AppLocale.vi: ['CN', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7'],
    };
    // es · vi have no「{y}년 {m}월」of their own: English, as on the web.
    const titles = {
      AppLocale.ru: '11.2026',
      AppLocale.es: '2026 Year 11 Month',
      AppLocale.vi: '2026 Year 11 Month',
    };
    for (final l in _newLocales) {
      testWidgets('weekday header in ${l.code} at 360 px', (tester) async {
        await loadPretendard();
        await pumpRules(
          tester,
          SingleChildScrollView(
            child: TripCalendar(
              start: '2026-11-16',
              end: '2026-11-18',
              today: '2026-11-10',
              onChanged: (_, _) {},
            ),
          ),
          width: 360,
          height: 800,
          locale: l,
        );
        expect(tester.takeException(), isNull);
        final xs = <double>[];
        for (final w in headers[l]!) {
          expect(find.text(w), findsOneWidget, reason: '${l.code} $w');
          xs.add(tester.getCenter(find.text(w)).dx);
        }
        // Sunday first, left to right.
        expect(xs, [...xs]..sort());
        expect(find.text(titles[l]!), findsOneWidget);
      });
    }
  });
}
