// 코스 그리기 — RoutePlannerPage.tsx `<label htmlFor="rp-search">…{t('장소
// 검색')}</label><SearchField id="rp-search" placeholder={t('예: 성산일출봉,
// 협재')}/>`: the group title names the search field. It was named by its
// placeholder only (and that through a second, inert text field).
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/route/route_page.dart';

import '../challenge/harness.dart';

void main() {
  testWidgets('the place search is one text field named 장소 검색, empty and '
      'after typing', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpFeature(
      tester,
      const RoutePlannerPage(),
      width: 390,
      height: 2400,
      route: (m, p, q, b) => switch (p) {
        '/route/presets' => (200, ok(const <Object?>[])),
        '/route/search' => (200, ok(const <Object?>[])),
        _ => (404, failEnv('없음')),
      },
    );
    await settle(tester);
    const hint = '예: 성산일출봉, 협재';
    List<SemanticsData> searchFields() => [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        if (node.getSemanticsData().flagsCollection.isTextField &&
            (node.label.contains('장소 검색') || node.label.contains(hint)))
          node.getSemanticsData(),
    ];
    expect(searchFields().single.label, '장소 검색\n$hint');

    await tester.enterText(find.widgetWithText(TextField, hint), '협재');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
    expect(searchFields().single.label, '장소 검색');
    expect(searchFields().single.value, '협재');
    expect(tester.takeException(), isNull);
    handle.dispose();
  });
}
