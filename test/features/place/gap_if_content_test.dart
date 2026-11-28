// space-y-*: an empty section (a web component returning null) gets no gap.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/place/gap_if_content.dart';

void main() {
  testWidgets('gap only above a section that renders something', (
    tester,
  ) async {
    final top = GlobalKey(), bottom = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(key: top, height: 10),
            const GapIfContent(gap: 24, child: SizedBox.shrink()),
            const GapIfContent(gap: 12, child: SizedBox(height: 0)),
            GapIfContent(gap: 12, child: SizedBox(key: bottom, height: 30)),
          ],
        ),
      ),
    );
    expect(tester.getTopLeft(find.byKey(bottom)).dy, 10 + 12);
    expect(tester.getSize(find.byType(GapIfContent).at(0)).height, 0);
    expect(tester.getSize(find.byType(GapIfContent).at(2)).height, 42);
  });
}
