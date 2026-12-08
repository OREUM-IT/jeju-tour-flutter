// 취향 상담 — the message input (TasteChat.tsx: `rounded-2xl border
// border-line bg-surface px-3 py-2.5 text-body … focus:ring-2
// focus:ring-primary-bright/40`, `aria-label` 「{name}에 말하기」) has one
// outline, as high as the web's box, and a name of its own. The app theme
// gives every text field an enabled and a focused outline, so a field inside
// a bordered box showed two; `semanticCounterText` named nothing.
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:jeju_tour_flutter/features/food/taste/taste_chat.dart';
import 'package:jeju_tour_flutter/features/food/taste/taste_logic.dart';
import 'package:jeju_tour_flutter/theme/app_theme.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../home/harness.dart';

final _input = find.byKey(const ValueKey('taste-input'));
final _send = find.byKey(const ValueKey('taste-send'));

Future<void> _pump(
  WidgetTester tester,
  ThemeChoice choice, {
  double textScale = 1,
}) async {
  tasteHistories.clear();
  tastePending.clear();
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        apiClientProvider.overrideWithValue(ApiClient(client: wp1Http())),
      ],
      child: MaterialApp(
        theme: buildOreumTheme(choice),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: TasteChatPanel(
            theme: TasteTheme.restaurant,
            place: TastePlaceActions(
              has: (_) => false,
              inCourse: (_) => false,
              onOpen: (_) {},
              onToggle: (_) {},
            ),
            onClose: () {},
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// Every outline drawn at the field: box borders around it and the text
/// field's own border in its current state (as amount_field_outline_test).
List<BorderSide> _outlines(WidgetTester tester) {
  final sides = <BorderSide>[];
  // A box around the field: between the row and the field, or inside it.
  final row = find.ancestor(of: _input, matching: find.byType(Row)).first;
  final around = tester.widgetList<DecoratedBox>(
    find.descendant(
      of: row,
      matching: find.ancestor(of: _input, matching: find.byType(DecoratedBox)),
    ),
  );
  final inside = tester.widgetList<DecoratedBox>(
    find.descendant(of: _input, matching: find.byType(DecoratedBox)),
  );
  for (final box in [...around, ...inside]) {
    final d = box.decoration;
    if (d is BoxDecoration && d.border != null) sides.add(d.border!.top);
  }
  final decorator = tester.widget<InputDecorator>(
    find.descendant(of: _input, matching: find.byType(InputDecorator)),
  );
  final d = decorator.decoration;
  final own = decorator.isFocused ? d.focusedBorder : d.enabledBorder;
  if (own != null && own.borderSide != BorderSide.none) {
    sides.add(own.borderSide);
  }
  return sides;
}

/// What the text field paints its outline and fill in.
Rect _outlineRect(WidgetTester tester) => tester.getRect(
  find.descendant(
    of: _input,
    matching: find.byWidgetPredicate(
      (w) => w.runtimeType.toString() == '_BorderContainer',
    ),
  ),
);

/// The semantics node that is the text field.
SemanticsData _textFieldNode(WidgetTester tester) {
  final found = [
    for (final node in tester.semantics.simulatedAccessibilityTraversal())
      if (node.getSemanticsData().flagsCollection.isTextField)
        node.getSemanticsData(),
  ];
  expect(found, hasLength(1));
  return found.single;
}

void main() {
  for (final choice in ThemeChoice.values) {
    testWidgets('one outline at rest and with focus (${choice.name})', (
      tester,
    ) async {
      await _pump(tester, choice);
      final k = OreumTokens.of(choice);
      expect(_outlines(tester), [BorderSide(color: k.line)]);
      final decoration = tester
          .widget<InputDecorator>(
            find.descendant(of: _input, matching: find.byType(InputDecorator)),
          )
          .decoration;
      expect(decoration.filled, isTrue);
      expect(decoration.fillColor, k.surface);
      expect(
        (decoration.enabledBorder! as OutlineInputBorder).borderRadius,
        BorderRadius.circular(16),
      );

      await tester.tap(_input);
      await tester.pump();
      expect(_outlines(tester), [
        BorderSide(color: k.primaryBright.withValues(alpha: .4), width: 2),
      ]);
      expectClean(tester);
    });
  }

  testWidgets('the outline is the web\'s box (16 × 1.6 line, py-2.5, 1 px '
      'border) and the field\'s whole box; 보내기 lines up with it', (
    tester,
  ) async {
    await _pump(tester, ThemeChoice.light);
    final field = tester.getRect(_input);
    final outline = _outlineRect(tester);
    expect(outline, field);
    // 25.6 + 20 + 2 = 47.6 px on the web; the line is laid out as 26 px.
    expect(outline.height, 48);
    final send = tester.getRect(_send);
    expect(send.top, outline.top);
    expect(send.bottom, outline.bottom);
    expect(send.left - outline.right, 8);
    // px-3 inside the 1 px border.
    final text = tester.getRect(
      find.descendant(of: _input, matching: find.byType(EditableText)),
    );
    expect(text.left - outline.left, 13);
    expect(text.top - outline.top, 11);

    await tester.tap(_input);
    await tester.pump();
    expect(_outlineRect(tester), field);
    expect(tester.getRect(_input), field);
    expectClean(tester);
  });

  testWidgets('larger text: the field grows, the outline with it, and 보내기 '
      'stays centred on it', (tester) async {
    await _pump(tester, ThemeChoice.light, textScale: 1.3);
    final field = tester.getRect(_input);
    expect(_outlineRect(tester), field);
    expect(field.height, greaterThan(48));
    expect(tester.getRect(_send).center.dy, field.center.dy);
    expectClean(tester);
  });

  testWidgets('the text field is named 「맛집 취향 상담에 말하기」, empty and '
      'after typing; the placeholder is still the hint', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, ThemeChoice.light);
    const name = '맛집 취향 상담에 말하기';
    final field = tester.widget<TextField>(_input);
    expect(field.decoration!.hintText, isNotEmpty);

    final empty = _textFieldNode(tester);
    expect(empty.label, contains(name));
    expect(empty.label, contains(field.decoration!.hintText));

    await tester.enterText(_input, '고기국수');
    await tester.pump();
    // The hint fades out and leaves the node.
    await tester.pump(const Duration(milliseconds: 500));
    final typed = _textFieldNode(tester);
    expect(typed.label, name);
    expect(typed.value, '고기국수');
    // The length limit has no visible counter, so nothing to name there.
    expect(field.maxLength, TasteLimits.userChars);
    expect(field.decoration!.counterText, '');
    expect(field.decoration!.semanticCounterText, isNull);
    expectClean(tester);
    handle.dispose();
  });
}
