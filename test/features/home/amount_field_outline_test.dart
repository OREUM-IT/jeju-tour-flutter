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
  // As both panels place it: in a row that starts at the top, beside a
  // select (min-h-10 as well).
  Future<void> pump(
    WidgetTester tester,
    ThemeChoice choice, {
    bool invalid = false,
    double textScale = 1,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: buildOreumTheme(choice),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 320,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: SmallSelect<String>(
                    value: 'USD',
                    items: const [('USD', 'USD')],
                    onChanged: (_) {},
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AmountField(
                    controller: TextEditingController(text: '100'),
                    onChanged: (_) {},
                    invalid: invalid,
                    semanticLabel: '외화 금액',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  /// What the text field paints its outline and fill in. The size of the
  /// field's box says nothing about it: `InputDecoration.constraints` makes
  /// the box 40 px high around an outline that is as high as the content.
  Rect outlineRect(WidgetTester tester) => tester.getRect(
    find.descendant(
      of: find.byType(AmountField),
      matching: find.byWidgetPredicate(
        (w) => w.runtimeType.toString() == '_BorderContainer',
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

      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(outlines(tester), [BorderSide(color: k.primaryBright, width: 2)]);
    });
  }

  testWidgets('min-h-10: the outline itself is 40 px high, at rest and with '
      'focus, and starts and ends with the select beside it', (tester) async {
    await pump(tester, ThemeChoice.light);
    final select = tester.getRect(find.byType(SmallSelect<String>));
    expect(select.height, 40);
    for (final focus in [false, true]) {
      if (focus) {
        await tester.tap(find.byType(TextField));
        await tester.pump();
      }
      final outline = outlineRect(tester);
      expect(outline.height, 40, reason: 'focus: $focus');
      expect(outline.top, select.top, reason: 'focus: $focus');
      expect(outline.bottom, select.bottom, reason: 'focus: $focus');
      expect(outline, tester.getRect(find.byType(AmountField)));
      // The text is in the middle of it.
      final text = tester.getRect(find.byType(EditableText));
      expect(text.center.dy, outline.center.dy);
    }
    expect(tester.takeException(), isNull);
  });

  for (final (scale, height) in [(1.15, 42.0), (1.3, 45.0), (2.0, 58.0)]) {
    testWidgets('text scale $scale: the field grows to $height px and the '
        'outline is the field\'s whole box', (tester) async {
      await pump(tester, ThemeChoice.light, textScale: scale);
      final field = tester.getRect(find.byType(AmountField));
      expect(field.height, height);
      expect(outlineRect(tester), field);
      // Nothing is cut: the line and 10 px above and below it.
      final text = tester.getRect(find.byType(EditableText));
      expect(text.top - field.top, 10);
      expect(field.bottom - text.bottom, 10);

      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(outlineRect(tester), field);
      expect(tester.getRect(find.byType(AmountField)), field);
      expect(tester.takeException(), isNull);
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
