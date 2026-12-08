// 담기 · 빼기 알림 against the bottom tabs. The web places the toast at fixed
// distances from the screen bottom (HomePage.tsx:260 `bottom-24` /
// `bottom-40` above the basket bar, `xl:bottom-8` / `xl:bottom-24`), written
// for its 56 px tabs with a fixed 12 px label. The app's tabs grow with the
// system text size (test/app/bottom_nav_labels_test.dart: Russian at 360 px
// is 107 px tall at 1.3 and 147 px at 2.0), so the toast keeps 16 px above
// them: max(96, tabs + 16), the same excess added to the 160. Measured with
// the real AppBottomNav, the bundled Pretendard and the bundled dictionaries.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/bottom_nav.dart';
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';
import 'package:jeju_tour_flutter/theme/app_theme.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';
import 'package:jeju_tour_flutter/ui/toast.dart';

import '../features/rules/harness.dart';

const _screen = 640.0;

/// The system text size and whether the page has its bar: both changeable
/// while a toast is shown.
final _scale = ValueNotifier<double>(1);
final _withBar = ValueNotifier<bool>(true);

/// A page with [bar] under it (the real tabs unless given; none when
/// [withBar] is false); returns the page's context.
Future<BuildContext> _pump(
  WidgetTester tester, {
  double width = 360,
  AppLocale locale = AppLocale.ko,
  double textScale = 1,
  double inset = 0,
  bool withBar = true,
  Widget bar = const AppBottomNav(view: AppView.home),
  VoidCallback? onPageTap,
}) async {
  await loadPretendard();
  tester.view.physicalSize = Size(width, _screen);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = FakeViewPadding(bottom: inset);
  tester.view.viewPadding = FakeViewPadding(bottom: inset);
  addTearDown(tester.view.reset);
  addTearDown(OreumToast.hide);
  _scale.value = textScale;
  _withBar.value = withBar;
  final i18n = i18nFor(locale);
  final page = GlobalKey();
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: buildOreumTheme(ThemeChoice.orange),
        builder: (context, child) => ValueListenableBuilder<double>(
          valueListenable: _scale,
          builder: (context, scale, _) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: I18nScope(i18n: i18n, child: child!),
          ),
        ),
        home: ValueListenableBuilder<bool>(
          valueListenable: _withBar,
          builder: (context, withBar, _) => Scaffold(
            body: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onPageTap,
              child: SizedBox.expand(key: page),
            ),
            bottomNavigationBar: withBar ? bar : null,
          ),
        ),
      ),
    ),
  );
  return page.currentContext!;
}

final _pill = find.byWidgetPredicate(
  (w) => w is Container && w.constraints?.maxWidth == 448,
);

/// Shows the toast from [context] and lets it rise into place.
Future<Rect> _toast(
  WidgetTester tester,
  BuildContext context, {
  bool aboveBasket = false,
}) async {
  OreumToast.show(
    context,
    t('코스에 담았어요: {name}', {'name': '성산일출봉'}),
    aboveBasket: aboveBasket,
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  expect(tester.takeException(), isNull);
  expect(_pill, findsOneWidget);
  return tester.getRect(_pill);
}

Rect _bar(WidgetTester tester) => tester.getRect(find.byType(AppBottomNav));

/// A test that ends when the toast has left by itself, after its 2.4 s.
void _toastTest(String description, WidgetTesterCallback body) =>
    testWidgets(description, (tester) async {
      await body(tester);
      await tester.pump(OreumToast.duration);
      await tester.pump();
      expect(_pill, findsNothing);
      expect(tester.takeException(), isNull);
    });

void main() {
  tearDown(() => I18n.install(I18n()));

  // The bar heights are the ones bottom_nav_labels_test pins: four label
  // lines at 1.3 (107 px), four cut lines at 2.0 (147 px).
  for (final (scale, height) in [(1.3, 107.0), (2.0, 147.0)]) {
    _toastTest('Russian at 360 px with the system text at $scale: the toast '
        'stays 16 px above the $height px tabs', (tester) async {
      final page = await _pump(tester, locale: AppLocale.ru, textScale: scale);
      final bar = _bar(tester);
      expect(bar.height, height);
      expect(bar.bottom, _screen);

      // The food list, the place catalogue, the explore map: no basket bar.
      final toast = await _toast(tester, page);
      expect(toast.bottom, lessThanOrEqualTo(bar.top));
      expect(toast.bottom, bar.top - 16);

      // 홈 after an add, 코스 만들기: above the basket bar, which stands on
      // the tabs. The 64 px between `bottom-24` and `bottom-40` are kept.
      final above = await _toast(tester, page, aboveBasket: true);
      expect(above.bottom, lessThanOrEqualTo(bar.top));
      expect(above.bottom, bar.top - 16 - 64);
      expect(_pill, findsOneWidget, reason: 'one toast at a time');
    });
  }

  _toastTest('56 px tabs: exactly the web distances, 96 and 160', (
    tester,
  ) async {
    for (final locale in [AppLocale.ko, AppLocale.ru]) {
      final page = await _pump(tester, locale: locale);
      expect(_bar(tester).height, 57, reason: '56 px under the 1 px line');
      expect(_screen - (await _toast(tester, page)).bottom, 96);
      expect(
        _screen - (await _toast(tester, page, aboveBasket: true)).bottom,
        160,
      );
    }
    // Tabs that grew, but not past the toast (Russian one text step up:
    // three lines, 78 px): still 96 and 160.
    final page = await _pump(tester, locale: AppLocale.ru, textScale: 1.15);
    expect(_bar(tester).height, 78);
    expect(_screen - (await _toast(tester, page)).bottom, 96);
    expect(
      _screen - (await _toast(tester, page, aboveBasket: true)).bottom,
      160,
    );
  });

  _toastTest('the bottom safe area is counted once', (tester) async {
    // 56 px tabs over a 34 px home indicator: 96 and 160 above the inset,
    // as before.
    var page = await _pump(tester, inset: 34);
    expect(_bar(tester).height, 57 + 34);
    expect(_screen - (await _toast(tester, page)).bottom, 96 + 34);
    expect(
      _screen - (await _toast(tester, page, aboveBasket: true)).bottom,
      160 + 34,
    );
    // Tall tabs: their measured height already holds the inset.
    page = await _pump(tester, locale: AppLocale.ru, textScale: 1.3, inset: 34);
    final bar = _bar(tester);
    expect(bar.height, 107 + 34);
    expect((await _toast(tester, page)).bottom, bar.top - 16);
    expect(
      (await _toast(tester, page, aboveBasket: true)).bottom,
      bar.top - 16 - 64,
    );
  });

  _toastTest('from 1280 px there are no tabs: 32 and 96', (tester) async {
    var page = await _pump(tester, width: 1280, withBar: false);
    expect(_screen - (await _toast(tester, page)).bottom, 32);
    expect(
      _screen - (await _toast(tester, page, aboveBasket: true)).bottom,
      96,
    );
    // A bar is not looked for there, whatever stands at the bottom.
    page = await _pump(
      tester,
      width: 1280,
      bar: const ToastClearance(child: SizedBox(height: 200)),
    );
    expect(_screen - (await _toast(tester, page)).bottom, 32);
    expect(
      _screen - (await _toast(tester, page, aboveBasket: true)).bottom,
      96,
    );
  });

  _toastTest('a page without tabs keeps the web distances', (tester) async {
    final page = await _pump(tester, textScale: 2, withBar: false);
    expect(_screen - (await _toast(tester, page)).bottom, 96);
    expect(
      _screen - (await _toast(tester, page, aboveBasket: true)).bottom,
      160,
    );
  });

  _toastTest('a full-screen page over the tabs: the web distances; back on '
      'the tabs: above them again', (tester) async {
    final page = await _pump(tester, locale: AppLocale.ru, textScale: 2);
    expect(_bar(tester).height, 147);
    final over = GlobalKey();
    Navigator.of(page).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(body: SizedBox.expand(key: over)),
      ),
    );
    await tester.pumpAndSettle();
    // The tabs are kept below the page, but off stage.
    expect(find.byType(AppBottomNav), findsNothing);
    expect(find.byType(AppBottomNav, skipOffstage: false), findsOneWidget);
    expect(_screen - (await _toast(tester, over.currentContext!)).bottom, 96);
    expect(
      _screen -
          (await _toast(
            tester,
            over.currentContext!,
            aboveBasket: true,
          )).bottom,
      160,
    );
    OreumToast.hide();

    Navigator.of(over.currentContext!).pop();
    await tester.pumpAndSettle();
    final bar = _bar(tester);
    expect((await _toast(tester, page)).bottom, bar.top - 16);
  });

  _toastTest('a dialog over the page: the tabs are still on screen behind '
      'it, and the toast stays above them', (tester) async {
    final page = await _pump(tester, locale: AppLocale.ru, textScale: 2);
    final dialog = GlobalKey();
    showDialog<void>(
      context: page,
      builder: (_) => Dialog(child: SizedBox(key: dialog, height: 80)),
    );
    await tester.pumpAndSettle();
    final bar = _bar(tester);
    expect(bar.height, 147);
    final toast = await _toast(tester, dialog.currentContext!);
    expect(toast.bottom, bar.top - 16);
  });

  _toastTest('the toast follows tabs that change while it is shown', (
    tester,
  ) async {
    final page = await _pump(tester, locale: AppLocale.ru);
    expect(_screen - (await _toast(tester, page)).bottom, 96);

    // The system text size goes up under the toast.
    _scale.value = 2;
    await tester.pump();
    expect(tester.takeException(), isNull);
    // The new place is drawn by a frame the toast asked for itself.
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pump();
    expect(tester.takeException(), isNull);
    var bar = _bar(tester);
    expect(bar.height, 147);
    expect(tester.getRect(_pill).bottom, bar.top - 16);

    // And back down.
    _scale.value = 1;
    await tester.pump();
    await tester.pump();
    bar = _bar(tester);
    expect(bar.height, 57);
    expect(_screen - tester.getRect(_pill).bottom, 96);

    // The tabs leave under the toast.
    _scale.value = 2;
    await tester.pump();
    await tester.pump();
    expect(tester.getRect(_pill).bottom, _bar(tester).top - 16);
    _withBar.value = false;
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pump();
    expect(find.byType(AppBottomNav), findsNothing);
    expect(_screen - tester.getRect(_pill).bottom, 96);
  });

  _toastTest('the toast is still one polite announcement that lets taps '
      'through', (tester) async {
    var taps = 0;
    final page = await _pump(
      tester,
      locale: AppLocale.ru,
      textScale: 2,
      onPageTap: () => taps++,
    );
    final handle = tester.ensureSemantics();
    final toast = await _toast(tester, page);
    expect(toast.bottom, _bar(tester).top - 16);
    final message = t('코스에 담았어요: {name}', {'name': '성산일출봉'});
    expect(
      tester.getSemantics(find.text(message)),
      matchesSemantics(label: message, isLiveRegion: true),
    );
    // What lies under the toast still gets the tap.
    await tester.tapAt(toast.center);
    expect(taps, 1);
    // A second toast takes the first one's place.
    OreumToast.show(page, message, aboveBasket: true);
    await tester.pump();
    expect(_pill, findsOneWidget);
    handle.dispose();
  });
}
