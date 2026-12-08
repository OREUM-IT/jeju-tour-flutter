// 나만의 테마 편집 창 — the name and description fields (CustomThemeEditor.tsx
// FIELD: `rounded-xl border border-line bg-surface px-3 py-2.5 text-label` +
// UI.focus, each inside its <label>) have one outline, also while the editor
// is locked, as high as the web's box, and a name of their own. The app
// theme gives every text field an enabled and a focused outline, so a field
// inside a bordered box showed two, and the inner one went away when locked.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:jeju_tour_flutter/features/theme/custom_theme_editor.dart';
import 'package:jeju_tour_flutter/features/theme/custom_themes.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';
import 'package:jeju_tour_flutter/theme/app_theme.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../home/harness.dart';

Finder _fieldOf(int maxLength) =>
    find.byWidgetPredicate((w) => w is TextField && w.maxLength == maxLength);
final _name = _fieldOf(maxThemeName);
final _description = _fieldOf(maxThemeDescription);

/// A member store whose write waits for [gate]: the editor is locked while
/// it is in flight.
CustomThemesStore _store(Completer<void> gate) => CustomThemesStore(
  ApiClient(
    client: MockClient((r) async {
      if (r.method == 'PUT') await gate.future;
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'id': r.url.pathSegments.last,
            'name': '바다 하루',
            'description': '',
            'icon': 'sea',
            'placeIds': ['cur-1'],
            'places': <Object?>[],
            'revision': 1,
            'createdAt': '2026-11-27T00:00:00Z',
            'updatedAt': '2026-11-27T00:00:00Z',
          },
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  ),
  ownerOf: () => 'user-1',
  headersFor: (owner) async => {
    'Content-Type': 'application/json',
    'Authorization': 'Bearer token-$owner',
  },
);

Future<CustomThemesStore> _open(
  WidgetTester tester,
  ThemeChoice choice, {
  Completer<void>? gate,
}) async {
  tester.view.physicalSize = const Size(390, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final store = _store(gate ?? Completer<void>());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        apiClientProvider.overrideWithValue(ApiClient(client: wp1Http())),
        customThemesProvider.overrideWith((ref) => store),
      ],
      child: MaterialApp(
        theme: buildOreumTheme(choice),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showCustomThemeEditor(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  await settle(tester);
  expect(_name, findsOneWidget);
  expect(_description, findsOneWidget);
  return store;
}

InputDecorator _decorator(WidgetTester tester, Finder field) =>
    tester.widget<InputDecorator>(
      find.descendant(of: field, matching: find.byType(InputDecorator)),
    );

/// Every outline drawn at the field: box borders around it and the text
/// field's own border in its current state (as amount_field_outline_test).
List<BorderSide> _outlines(WidgetTester tester, Finder field) {
  final sides = <BorderSide>[];
  // A box around the field: between the form's column and the field.
  final column = find.ancestor(of: field, matching: find.byType(Column)).first;
  final around = tester.widgetList<DecoratedBox>(
    find.descendant(
      of: column,
      matching: find.ancestor(of: field, matching: find.byType(DecoratedBox)),
    ),
  );
  final inside = tester.widgetList<DecoratedBox>(
    find.descendant(of: field, matching: find.byType(DecoratedBox)),
  );
  for (final box in [...around, ...inside]) {
    final d = box.decoration;
    if (d is BoxDecoration && d.border != null) sides.add(d.border!.top);
  }
  final decorator = _decorator(tester, field);
  final d = decorator.decoration;
  final own = !d.enabled
      ? d.disabledBorder
      : decorator.isFocused
      ? d.focusedBorder
      : d.enabledBorder;
  if (own != null && own.borderSide != BorderSide.none) {
    sides.add(own.borderSide);
  }
  return sides;
}

/// What the text field paints its outline and fill in.
Rect _outlineRect(WidgetTester tester, Finder field) => tester.getRect(
  find.descendant(
    of: field,
    matching: find.byWidgetPredicate(
      (w) => w.runtimeType.toString() == '_BorderContainer',
    ),
  ),
);

/// The labels of the semantics nodes that are text fields.
List<String> _textFieldLabels(WidgetTester tester) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    if (node.getSemanticsData().flagsCollection.isTextField)
      node.getSemanticsData().label,
];

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  for (final choice in ThemeChoice.values) {
    testWidgets('one outline at rest and with focus (${choice.name})', (
      tester,
    ) async {
      await _open(tester, choice);
      final k = OreumTokens.of(choice);
      final rest = [BorderSide(color: k.line)];
      final focused = [BorderSide(color: k.primaryBright, width: 2)];
      // The editor opens with the name focused.
      expect(_decorator(tester, _name).isFocused, isTrue);
      expect(_outlines(tester, _name), focused);
      expect(_outlines(tester, _description), rest);

      await tester.tap(_description);
      await tester.pump();
      expect(_outlines(tester, _name), rest);
      expect(_outlines(tester, _description), focused);

      for (final field in [_name, _description]) {
        final d = _decorator(tester, field).decoration;
        expect(d.filled, isTrue);
        expect(d.fillColor, k.surface);
        expect(
          (d.enabledBorder! as OutlineInputBorder).borderRadius,
          BorderRadius.circular(12),
        );
      }
      expectClean(tester);
      await _close(tester);
    });

    testWidgets('a locked editor: the fields keep their one line outline '
        '(${choice.name})', (tester) async {
      final gate = Completer<void>();
      final store = await _open(tester, choice, gate: gate);
      final k = OreumTokens.of(choice);
      final before = {
        for (final field in [_name, _description])
          field: _outlineRect(tester, field),
      };
      // A write in flight (here: from another screen) locks the editor.
      final saving = store.save(
        const CustomThemeInput(
          name: '바다 하루',
          description: '',
          icon: CourseCat.sea,
          placeIds: ['cur-1'],
          revision: 0,
        ),
        'theme-1',
      );
      await tester.pump();
      await tester.pump();
      expect(store.state.busy, isTrue);
      for (final field in [_name, _description]) {
        expect(tester.widget<TextField>(field).enabled, isFalse);
        expect(_outlines(tester, field), [BorderSide(color: k.line)]);
        expect(_outlineRect(tester, field), before[field]);
        expect(_outlineRect(tester, field), tester.getRect(field));
      }

      gate.complete();
      await saving;
      await tester.pump();
      expect(store.state.busy, isFalse);
      expect(tester.widget<TextField>(_name).enabled, isTrue);
      expect(_outlines(tester, _description), [BorderSide(color: k.line)]);
      expectClean(tester);
      await _close(tester);
    });
  }

  testWidgets('the outline is the web\'s box (15 × 1.5 lines, py-2.5, 1 px '
      'border) and the field\'s whole box', (tester) async {
    await _open(tester, ThemeChoice.light);
    for (final (field, lines) in [(_name, 1), (_description, 2)]) {
      final box = tester.getRect(field);
      final outline = _outlineRect(tester, field);
      expect(outline, box);
      final text = tester.getRect(
        find.descendant(of: field, matching: find.byType(EditableText)),
      );
      // px-3 py-2.5 inside the 1 px border.
      expect(text.left - outline.left, 13);
      expect(text.top - outline.top, 11);
      expect(outline.bottom - text.bottom, 11);
      // 22.5 px a line on the web (44.5 and 67 px boxes); a line is laid
      // out as 23 px here.
      expect(text.height, 23 * lines);
      expect(outline.height, 23 * lines + 22);
    }
    expectClean(tester);
    await _close(tester);
  });

  testWidgets('the fields are named by their labels, empty and after typing', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _open(tester, ThemeChoice.light);
    List<String> named(String name) => [
      for (final label in _textFieldLabels(tester))
        if (label.split('\n').first == name) label,
    ];
    expect(named('테마 이름'), hasLength(1));
    expect(named('테마 설명 (선택)'), ['테마 설명 (선택)']);

    await tester.enterText(_name, '바다 하루');
    await tester.enterText(_description, '바다와 카페');
    await tester.pump();
    // The name's hint fades out and leaves the node.
    await tester.pump(const Duration(milliseconds: 500));
    expect(named('테마 이름'), ['테마 이름']);
    expect(named('테마 설명 (선택)'), ['테마 설명 (선택)']);
    expectClean(tester);
    handle.dispose();
    await _close(tester);
  });

  testWidgets('the place search is one text field named 장소 검색 '
      '(aria-label), not an inert one beside the real one', (tester) async {
    final handle = tester.ensureSemantics();
    await _open(tester, ThemeChoice.light);
    expect(_textFieldLabels(tester).skip(2), ['장소 검색\n장소 이름으로 검색']);
    expect(_textFieldLabels(tester), hasLength(3));

    await tester.enterText(find.widgetWithText(TextField, '장소 이름으로 검색'), '성산');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(_textFieldLabels(tester).last, '장소 검색');
    expectClean(tester);
    handle.dispose();
    await _close(tester);
  });
}
