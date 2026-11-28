import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/theme/app_theme.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';
import 'package:jeju_tour_flutter/ui/hero_slider.dart';

// Regression: changing slides revealed the active tab with
// Scrollable.ensureVisible, which also scrolled the page, so every slide
// change (every 3 s) pulled the reader back up to the hero.
void main() {
  testWidgets('changing slides does not scroll the page', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final page = ScrollController();
    final slides = [
      for (final k in ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'])
        HeroSlide(key: k, kicker: '탭 $k', title: '제목 $k', sub: '설명 $k'),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildOreumTheme(ThemeChoice.orange),
        home: Scaffold(
          body: ListView(
            controller: page,
            children: [
              HeroSlider(slides: slides, autoplay: false),
              const SizedBox(height: 3000),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    page.jumpTo(250);
    await tester.pumpAndSettle();
    await tester.tap(find.text('탭 f').last);
    await tester.pumpAndSettle();
    expect(find.text('제목 f'), findsWidgets);
    expect(page.offset, 250);
  });
}
