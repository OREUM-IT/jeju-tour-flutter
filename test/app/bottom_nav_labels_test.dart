// The bottom tabs show their whole label in every language: the web cell
// (client/components/BottomNav.tsx: `min-h-14 … text-micro leading-tight`,
// label `max-w-full text-center`, no truncation) wraps a long label onto a
// second line. Measured with the bundled Pretendard and the bundled
// dictionaries. Thai is left out: the test font has no Thai glyphs.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/bottom_nav.dart';
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';
import 'package:jeju_tour_flutter/theme/app_theme.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';

import '../features/rules/harness.dart';

Future<I18n> _pumpNav(
  WidgetTester tester, {
  required double width,
  required AppLocale locale,
  double textScale = 1,
}) async {
  await loadPretendard();
  tester.view.physicalSize = Size(width, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final i18n = i18nFor(locale);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: buildOreumTheme(ThemeChoice.orange),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: I18nScope(
          i18n: i18n,
          child: const Scaffold(
            body: SizedBox.expand(),
            bottomNavigationBar: AppBottomNav(view: AppView.home),
          ),
        ),
      ),
    ),
  );
  return i18n;
}

/// The bar at its minimum: 56 px of cells under the 1 px top line.
const _bar = 57.0;

/// The label paragraphs of the five cells, left to right.
List<RenderParagraph> _labels(WidgetTester tester) => [
  for (final e
      in find
          .descendant(
            of: find.byType(AppBottomNav),
            matching: find.byType(Text),
          )
          .evaluate())
    e.findRenderObject()! as RenderParagraph,
];

/// Lines the label occupies (distinct tops of its glyph boxes).
int _lines(RenderParagraph p) => {
  for (final b in p.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: p.text.toPlainText().length),
  ))
    b.top.round(),
}.length;

void main() {
  tearDown(() => I18n.install(I18n()));

  // What a 64 px cell (360 px screen) shows on two lines on the web.
  const twoLinesAt360 = {
    AppLocale.ru: ['Составить маршрут', 'Мои поездки', 'Сообщество'],
    AppLocale.es: ['Crear una ruta'],
    AppLocale.vi: ['Chuyến đi của tôi'],
    AppLocale.ja: ['コミュニティ'],
  };

  for (final locale in twoLinesAt360.keys) {
    for (final width in [360.0, 390.0]) {
      testWidgets('every tab label is whole in ${locale.code} at '
          '${width.toInt()} px', (tester) async {
        final i18n = await _pumpNav(tester, width: width, locale: locale);
        expect(tester.takeException(), isNull);
        final labels = _labels(tester);
        expect(labels, hasLength(menus.length));
        for (var i = 0; i < menus.length; i++) {
          final want = i18n.t(menus[i].short);
          final p = labels[i];
          final reason = '${locale.code} $width "$want"';
          expect(want, isNot(menus[i].short), reason: 'translated: $reason');
          expect(p.text.toPlainText(), want, reason: reason);
          expect(p.didExceedMaxLines, isFalse, reason: reason);
          expect(_lines(p), lessThanOrEqualTo(2), reason: reason);
          // Every letter of the label has a place inside the cell (a space
          // at a line end may hang past it, as in a browser).
          for (var c = 0; c < want.length; c++) {
            if (want[c].trim().isEmpty) continue;
            final boxes = p.getBoxesForSelection(
              TextSelection(baseOffset: c, extentOffset: c + 1),
            );
            expect(boxes, isNotEmpty, reason: '"${want[c]}" of $reason');
            for (final b in boxes) {
              expect(b.left, greaterThanOrEqualTo(-0.01), reason: reason);
              expect(
                b.right,
                lessThanOrEqualTo(p.size.width + 0.01),
                reason: '"${want[c]}" of $reason',
              );
              expect(b.bottom, lessThanOrEqualTo(p.size.height + 0.01));
            }
          }
          expect(p.size.width, lessThanOrEqualTo(width / 5 - 8 + 0.01));
          if (width == 360 && twoLinesAt360[locale]!.contains(want)) {
            expect(_lines(p), 2, reason: 'wraps like the web: $reason');
          }
        }
        // Two 15 px lines under the 22 px icon are exactly the web's
        // min-h-14: the bar does not grow for these labels.
        expect(tester.getSize(find.byType(AppBottomNav)).height, _bar);
        expect(tester.getSize(find.byType(AppBottomNav)).width, width);
      });
    }
  }

  testWidgets('Korean and English stay on one line in a 56 px bar', (
    tester,
  ) async {
    for (final locale in [AppLocale.ko, AppLocale.en]) {
      await _pumpNav(tester, width: 360, locale: locale);
      expect(tester.takeException(), isNull);
      for (final p in _labels(tester)) {
        expect(_lines(p), 1, reason: p.text.toPlainText());
        expect(p.didExceedMaxLines, isFalse);
      }
      expect(tester.getSize(find.byType(AppBottomNav)).height, _bar);
    }
  });

  testWidgets('with the system text at 1.3 the bar grows instead of '
      'overflowing', (tester) async {
    for (final locale in [AppLocale.ko, ...twoLinesAt360.keys]) {
      for (final width in [360.0, 390.0]) {
        await _pumpNav(tester, width: width, locale: locale, textScale: 1.3);
        final reason = '${locale.code} $width';
        expect(tester.takeException(), isNull, reason: reason);
        final bar = tester.getSize(find.byType(AppBottomNav));
        expect(bar.height, greaterThanOrEqualTo(_bar), reason: reason);
        expect(bar.height, lessThan(100), reason: reason);
        for (final p in _labels(tester)) {
          expect(_lines(p), lessThanOrEqualTo(2), reason: reason);
        }
        if (locale == AppLocale.ru) {
          expect(bar.height, greaterThan(_bar), reason: reason);
        }
      }
    }
  });
}
