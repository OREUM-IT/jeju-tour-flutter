// The home hero in the long languages: every slide is laid out (the test
// configuration turns autoplay off, so the slides are stepped through here)
// and its button wraps like the web's inline-flex button
// (client/components/HeroSlider.tsx: `inline-flex min-h-11 items-center
// gap-1.5 … px-4`, the text wraps, the arrow keeps its place). Measured with
// the bundled Pretendard and the bundled dictionaries.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/intents.dart';
import 'package:jeju_tour_flutter/features/theme/themes.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';
import 'package:jeju_tour_flutter/theme/app_theme.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';
import 'package:jeju_tour_flutter/ui/hero_slider.dart';
import 'package:jeju_tour_flutter/ui/icons/oreum_icons.dart';
import 'package:jeju_tour_flutter/ui/pressable.dart';

import '../features/rules/harness.dart';

Future<I18n> _pumpHero(
  WidgetTester tester, {
  required double width,
  required AppLocale locale,
}) async {
  await loadPretendard();
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final i18n = i18nFor(locale);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: buildOreumTheme(ThemeChoice.orange),
        home: I18nScope(
          i18n: i18n,
          child: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => ListView(
                children: [
                  HeroSlider(
                    slides: heroSlides(ref.read(appIntentsProvider)),
                    autoplay: false,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return i18n;
}

/// The white button of the slide on screen: its box, its label paragraph
/// and its arrow.
({Rect box, RenderParagraph label, Rect arrow}) _button(
  WidgetTester tester,
  String label,
) {
  final text = find.text(label).hitTestable();
  expect(text, findsOneWidget, reason: label);
  final press = find.ancestor(of: text, matching: find.byType(Pressable));
  return (
    box: tester.getRect(press.first),
    label: tester.renderObject<RenderParagraph>(text),
    arrow: tester.getRect(
      find.descendant(of: press.first, matching: find.byType(OreumIcon)),
    ),
  );
}

void main() {
  tearDown(() => I18n.install(I18n()));

  for (final locale in [AppLocale.ru, AppLocale.es, AppLocale.vi]) {
    testWidgets('every hero slide fits a 360 px phone in ${locale.code}', (
      tester,
    ) async {
      final i18n = await _pumpHero(tester, width: 360, locale: locale);
      expect(tester.takeException(), isNull);
      final slides = jejuThemes;
      expect(slides.length, greaterThan(3));
      var wrapped = 0;
      for (var k = 0; k < slides.length; k++) {
        final reason = '${locale.code} slide ${k + 1} ${slides[k].key}';
        if (k > 0) {
          // Swipe to the next slide.
          await tester.dragFrom(const Offset(300, 120), const Offset(-160, 0));
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull, reason: reason);
        final b = _button(tester, i18n.t(slides[k].cta));
        // Inside the slide's 20 px side padding, arrow inside the button.
        expect(b.box.left, 20, reason: reason);
        expect(b.box.right, lessThanOrEqualTo(340), reason: reason);
        expect(b.box.height, greaterThanOrEqualTo(44), reason: reason);
        expect(b.arrow.right, lessThanOrEqualTo(b.box.right - 16 + 0.01));
        expect(b.arrow.left, greaterThan(b.box.left + 16), reason: reason);
        expect(b.label.didExceedMaxLines, isFalse, reason: reason);
        final labelBox = b.label.localToGlobal(Offset.zero) & b.label.size;
        expect(labelBox.right, lessThanOrEqualTo(b.arrow.left - 6 + 0.01));
        expect(labelBox.top, greaterThanOrEqualTo(b.box.top), reason: reason);
        expect(labelBox.bottom, lessThanOrEqualTo(b.box.bottom));
        if (b.label.size.height > 30) {
          wrapped++;
          // Two lines keep some air above and below the text.
          expect(labelBox.top - b.box.top, greaterThanOrEqualTo(8));
          expect(b.box.bottom - labelBox.bottom, greaterThanOrEqualTo(8));
        } else {
          expect(b.box.height, 44, reason: reason);
        }
      }
      // 'Места для активного отдыха и спорта' needs two lines at 360 px.
      expect(wrapped, locale == AppLocale.ru ? 1 : 0);
    });
  }

  testWidgets('the Russian leisure button is two lines at 360 px and one '
      'line at 390 px', (tester) async {
    const label = 'Места для активного отдыха и спорта';
    for (final (width, lines) in [(360.0, 2), (390.0, 1)]) {
      final i18n = await _pumpHero(tester, width: width, locale: AppLocale.ru);
      final k = jejuThemes.indexWhere((th) => th.cta == '레저·스포츠 장소 보기');
      expect(k, greaterThan(0));
      expect(i18n.t('레저·스포츠 장소 보기'), label);
      for (var i = 0; i < k; i++) {
        await tester.dragFrom(const Offset(300, 120), const Offset(-160, 0));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull, reason: '$width');
      final b = _button(tester, label);
      expect((b.label.size.height / 22.5).round(), lines, reason: '$width');
      expect(b.box.right, lessThanOrEqualTo(width - 20), reason: '$width');
      // A fresh slider (first slide) for the next width.
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
