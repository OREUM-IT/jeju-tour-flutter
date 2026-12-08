// 환율·환전소 — the 외화 금액 field is named for screen readers on both panels,
// as the web's `<label htmlFor>` names its input (ExchangeRates.tsx ·
// BankExchangePanel.tsx). The label was handed to `semanticCounterText`,
// which only names a visible counter, so the edit box had no name.
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/home/exchange/exchange_parts.dart';
import 'package:jeju_tour_flutter/theme/app_theme.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';

import 'harness.dart';

/// The semantics nodes that are text fields. `find.bySemanticsLabel` would
/// also find the visible 외화 금액 text above the field.
List<SemanticsData> _textFieldNodes(WidgetTester tester) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    if (node.getSemanticsData().flagsCollection.isTextField)
      node.getSemanticsData(),
];

void main() {
  testWidgets('the text field\'s own node carries the label, with a value '
      'and without one', (tester) async {
    final handle = tester.ensureSemantics();
    final controller = TextEditingController(text: '100');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildOreumTheme(ThemeChoice.light),
        home: Scaffold(
          body: Column(
            children: [
              const Text('외화 금액'),
              AmountField(
                controller: controller,
                onChanged: (_) {},
                invalid: false,
                semanticLabel: '외화 금액',
              ),
            ],
          ),
        ),
      ),
    );
    var node = _textFieldNodes(tester).single;
    expect(node.label, '외화 금액');
    expect(node.value, '100');

    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    node = _textFieldNodes(tester).single;
    expect(node.label, '외화 금액');
    expect(node.value, isEmpty);
    expect(
      tester
          .widget<TextField>(find.byType(TextField))
          .decoration!
          .semanticCounterText,
      isNull,
    );
    handle.dispose();
  });

  testWidgets('환율 정보 and 은행 고시환율: the amount field is read as 외화 금액', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpWp1(
      tester,
      width: 1280,
      height: 1400,
      location: '/home/info/exchange',
    );
    expect(find.text('환율 추세'), findsOneWidget);
    var nodes = _textFieldNodes(tester);
    expect(nodes, hasLength(1));
    expect(nodes.single.label, '외화 금액');
    expect(nodes.single.value, '100');

    await tester.tap(find.text('은행 고시환율'));
    await settle(tester);
    expect(find.text('하나은행 고시환율'), findsOneWidget);
    nodes = _textFieldNodes(tester);
    expect(nodes, hasLength(1));
    expect(nodes.single.label, '외화 금액');
    expectClean(tester);
    handle.dispose();
    await unpumpWp1(tester);
  });
}
