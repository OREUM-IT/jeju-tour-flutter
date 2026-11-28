import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:jeju_tour_flutter/features/hike/plan/sticky_row.dart';
import 'package:jeju_tour_flutter/features/hike/widgets.dart';

void main() {
  testWidgets('HikeLinkedText keeps one recognizer per link across rebuilds', (
    tester,
  ) async {
    var taps = 0;
    final seen = <GestureRecognizer>{};
    late StateSetter rebuild;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return HikeLinkedText((_, link) {
              final s = link(
                '지도',
                () => taps++,
                color: const Color(0xFF0000FF),
              );
              seen.add(s.recognizer!);
              return TextSpan(
                children: [
                  const TextSpan(text: 'a '),
                  s,
                ],
              );
            });
          },
        ),
      ),
    );
    rebuild(() {});
    await tester.pump();
    rebuild(() {});
    await tester.pump();
    expect(seen, hasLength(1));
    (seen.single as TapGestureRecognizer).onTap!();
    expect(taps, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('StickyRow pins the side under the viewport top', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            controller: scroll,
            child: Column(
              children: [
                const SizedBox(height: 200),
                StickyRow(
                  sideWidth: 100,
                  gap: 10,
                  top: 16,
                  side: (_, vpH) =>
                      const SizedBox(key: ValueKey('side'), height: 100),
                  main: const SizedBox(height: 2000),
                ),
                const SizedBox(height: 800),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    double sideTop() =>
        tester.getTopLeft(find.byKey(const ValueKey('side'))).dy;
    expect(sideTop(), 200);

    scroll.jumpTo(1000);
    await tester.pump();
    expect(sideTop(), 16);

    // Past the row's end the side leaves with it.
    scroll.jumpTo(2400);
    await tester.pump();
    expect(sideTop(), 200 + 2000 - 100 - 2400);
  });
}
