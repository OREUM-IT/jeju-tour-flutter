// 규제 확인 · 방문 전 체크 — CheckViews.tsx `<label htmlFor="rules-seats">
// {t('승차정원')}</label>` names the seats input. The field had neither a
// label of its own nor a hint, so it had no name at all.
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/features/rules/ui/rules_page.dart';

import 'harness.dart';

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f, warnIfMissed: false);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('전세버스: the seats field is one text field named 승차정원', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpRules(
      tester,
      const RulesPage(query: RulesQuery(), updateAddress: false),
      width: 390,
    );
    await _tap(tester, find.byKey(const ValueKey('choice-place-udo')));
    await _tap(tester, find.byKey(const ValueKey('choice-mode-charter_bus')));
    final input = find.descendant(
      of: find.byKey(const ValueKey('rules-seats')),
      matching: find.byType(TextField),
    );
    expect(input, findsOneWidget);
    List<SemanticsData> textFields() => [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        if (node.getSemanticsData().flagsCollection.isTextField)
          node.getSemanticsData(),
    ];
    expect(textFields().single.label, '승차정원');

    await tester.enterText(input, '');
    await tester.pump();
    expect(textFields().single.label, '승차정원');
    await tester.enterText(input, '15');
    await tester.pump();
    expect(textFields().single.label, '승차정원');
    expect(textFields().single.value, '15');
    // The visible label is still a text of its own.
    expect(find.text('승차정원'), findsOneWidget);
    expect(tester.takeException(), isNull);
    handle.dispose();
  });
}
