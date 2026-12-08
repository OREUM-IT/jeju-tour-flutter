// 화면 하단의 링크 줄 (App.tsx footer nav: `-ml-2 flex flex-wrap
// items-center gap-2`, each link `inline-flex min-h-11 px-2`): the links
// stand side by side, each as wide as its label, and go to the next row only
// when they do not fit. Text is measured with the bundled Pretendard and the
// bundled dictionaries.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/footer.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';
import 'package:jeju_tour_flutter/ui/pressable.dart';

import '../features/account/wp9_harness.dart';
import '../features/rules/harness.dart' show i18nFor, loadPretendard;

const _links = ['데이터 출처', '규제 확인', '개인정보처리방침'];

Finder _label(String text) =>
    find.descendant(of: find.byType(AppFooter), matching: find.text(text));

/// The pressable box of a footer control, found by its label.
Rect _box(WidgetTester tester, String text) => tester.getRect(
  find.ancestor(of: _label(text), matching: find.byType(Pressable)).first,
);

Future<void> _pumpFooter(
  WidgetTester tester,
  double width, {
  ThemeChoice theme = ThemeChoice.orange,
}) async {
  await loadPretendard();
  await pumpWp9(
    tester,
    const SingleChildScrollView(child: AppFooter()),
    width: width,
    theme: theme,
  );
  await tester.pump();
}

void main() {
  tearDown(() => I18n.install(I18n()));

  for (final width in [390.0, 360.0]) {
    testWidgets('at $width px the three links share one row, each as wide as '
        'its label and 44 px tall', (tester) async {
      await _pumpFooter(tester, width);
      expectClean(tester);
      final boxes = [for (final l in _links) _box(tester, l)];
      for (var i = 0; i < _links.length; i++) {
        final box = boxes[i];
        final text = tester.getRect(_label(_links[i]));
        expect(box.top, boxes.first.top, reason: '${_links[i]}: same row');
        expect(box.height, 44, reason: _links[i]);
        // `px-2`: the label and 8 px on each side, nothing more.
        expect(box.width, moreOrLessEquals(text.width + 16, epsilon: .01));
        expect(text.center.dy, moreOrLessEquals(box.center.dy, epsilon: .5));
        if (i > 0) {
          expect(
            box.left,
            moreOrLessEquals(boxes[i - 1].right + 8, epsilon: .01),
            reason: '`gap-2` after ${_links[i - 1]}',
          );
        }
      }
      // `-ml-2`: the first label lines up with the text above it.
      expect(
        tester.getRect(_label(_links.first)).left,
        tester.getRect(_label('오름잇 (OREUM IT)')).left,
      );
      expect(boxes.first.left, 8);
      // REPLAY keeps its own size and stays inside the page's gutter.
      final replay = _box(tester, 'REPLAY');
      expect(replay.height, 44);
      expect(replay.width, lessThan(120));
      expect(replay.right, lessThanOrEqualTo(width - 16));
      expect(replay.top, greaterThanOrEqualTo(boxes.first.top));
      // The whole row block: two rows at most, where it was four.
      expect(replay.bottom - boxes.first.top, lessThanOrEqualTo(44 + 8 + 44));
    });
  }

  testWidgets('at 1280 px the row is unchanged: all four on one line, ending '
      'at the right gutter', (tester) async {
    await _pumpFooter(tester, 1280);
    expectClean(tester);
    final boxes = [
      for (final l in [..._links, 'REPLAY']) _box(tester, l),
    ];
    for (final box in boxes) {
      expect(box.center.dy, moreOrLessEquals(boxes.first.center.dy));
      expect(box.height, 44);
    }
    // Centred in the 1212 px content column, 24 px gutter.
    expect(boxes.last.right, moreOrLessEquals(1280 - 34 - 24, epsilon: .01));
    expect(
      tester.getRect(_label('오름잇 (OREUM IT)')).left,
      moreOrLessEquals(34 + 24, epsilon: .01),
    );
  });

  for (final locale in [AppLocale.ru, AppLocale.vi]) {
    for (final width in [390.0, 360.0]) {
      for (final theme in ThemeChoice.values) {
        testWidgets('${locale.code} at $width px (${theme.name}): the links '
            'keep their own width and wrap as a row, nothing overflows', (
          tester,
        ) async {
          final i18n = i18nFor(locale);
          await _pumpFooter(tester, width, theme: theme);
          expectClean(tester);
          final labels = [for (final l in _links) i18n.t(l)];
          if (locale == AppLocale.ru) {
            expect(
              labels,
              everyElement(isNot(anyOf(_links))),
              reason: 'the bundled dictionary has all three',
            );
          }
          for (final label in labels) {
            final box = _box(tester, label);
            final text = tester.getRect(_label(label));
            expect(box.height, greaterThanOrEqualTo(44), reason: label);
            expect(
              box.width,
              moreOrLessEquals(text.width + 16, epsilon: .01),
              reason: '$label: not stretched to a full row',
            );
            expect(box.left, greaterThanOrEqualTo(8), reason: label);
            expect(box.right, lessThanOrEqualTo(width - 16), reason: label);
          }
          final replay = _box(tester, 'REPLAY');
          expect(replay.right, lessThanOrEqualTo(width - 16));
        });
      }
    }
  }
}
