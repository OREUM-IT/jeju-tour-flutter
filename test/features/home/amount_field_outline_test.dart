// 환율·환전소 — the 외화 금액 field (ExchangeRates.tsx · BankExchangePanel.tsx:
// `min-h-10 rounded-lg border border-line bg-surface px-3` + UI.focus) has
// one outline. The app theme gives every text field an enabled and a focused
// outline, so a field inside a bordered box showed two.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/home/exchange/exchange_parts.dart';
import 'package:jeju_tour_flutter/theme/app_theme.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';

void main() {
  Future<void> pump(
    WidgetTester tester,
    ThemeChoice choice, {
    bool invalid = false,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: buildOreumTheme(choice),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 160,
            child: AmountField(
              controller: TextEditingController(text: '100'),
              onChanged: (_) {},
              invalid: invalid,
              semanticLabel: '외화 금액',
            ),
          ),
        ),
      ),
    ),
  );

  /// Every outline drawn at the field: box borders around it and the text
  /// field's own border in its current state.
  List<BorderSide> outlines(WidgetTester tester) {
    final field = find.byType(AmountField);
    final sides = <BorderSide>[];
    for (final box in tester.widgetList<DecoratedBox>(
      find.descendant(of: field, matching: find.byType(DecoratedBox)),
    )) {
      final d = box.decoration;
      if (d is BoxDecoration && d.border != null) sides.add(d.border!.top);
    }
    final decorator = tester.widget<InputDecorator>(
      find.descendant(of: field, matching: find.byType(InputDecorator)),
    );
    final d = decorator.decoration;
    final own = decorator.isFocused ? d.focusedBorder : d.enabledBorder;
    if (own != null && own.borderSide != BorderSide.none) {
      sides.add(own.borderSide);
    }
    return sides;
  }

  for (final choice in ThemeChoice.values) {
    testWidgets('one outline at rest and with focus (${choice.name})', (
      tester,
    ) async {
      await pump(tester, choice);
      final k = OreumTokens.of(choice);
      expect(outlines(tester), [BorderSide(color: k.line)]);
      expect(tester.getSize(find.byType(AmountField)).height, 40);

      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(outlines(tester), [BorderSide(color: k.primaryBright, width: 2)]);
      expect(tester.getSize(find.byType(AmountField)).height, 40);
    });
  }

  testWidgets('an invalid amount: the one outline is the danger colour', (
    tester,
  ) async {
    await pump(tester, ThemeChoice.orange, invalid: true);
    final k = OreumTokens.of(ThemeChoice.orange);
    expect(outlines(tester), [BorderSide(color: k.danger)]);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(outlines(tester), [BorderSide(color: k.danger, width: 2)]);
  });
}
