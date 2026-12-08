// 입력 칸 · 검색 칸 · 태그 입력 (components/ui.tsx Input · SearchField ·
// TagInput) — every text field is exactly one semantics node with the
// text-field flag, and that node is named as the web names the input (the
// `<label>` text, its `aria-label`, or else its placeholder), while it is
// empty and after text was typed. `Semantics(textField: true, label: …)`
// around a TextField made a second, inert text field; a field named only by
// its hint lost the name with the first character.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/theme/app_theme.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';
import 'package:jeju_tour_flutter/theme/typography.dart';
import 'package:jeju_tour_flutter/ui/inputs.dart';

List<SemanticsData> _textFields(WidgetTester tester) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    if (node.getSemanticsData().flagsCollection.isTextField)
      node.getSemanticsData(),
];

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  ThemeChoice choice = ThemeChoice.light,
}) => tester.pumpWidget(
  MaterialApp(
    theme: buildOreumTheme(choice),
    home: Scaffold(
      body: Padding(padding: const EdgeInsets.all(16), child: child),
    ),
  ),
);

/// Types [text], lets the hint fade out, and returns the one text field.
Future<SemanticsData> _typed(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  return _textFields(tester).single;
}

void main() {
  group('OreumInput', () {
    testWidgets('a label above is the name; the hint follows it only while '
        'the field is empty', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, const OreumInput(label: '이름', hint: '기록에 남을 이름'));
      expect(_textFields(tester).single.label, '이름\n기록에 남을 이름');
      // The visible label is still a text of its own.
      expect(find.text('이름'), findsOneWidget);
      expect(
        tester.semantics.simulatedAccessibilityTraversal().where(
          (n) => n.label == '이름',
        ),
        hasLength(1),
      );

      final typed = await _typed(tester, '오름');
      expect(typed.label, '이름');
      expect(typed.value, '오름');
      handle.dispose();
    });

    testWidgets('a label and no hint', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, const OreumInput(label: '코스 이름'));
      expect(_textFields(tester).single.label, '코스 이름');
      expect((await _typed(tester, '동쪽 하루')).label, '코스 이름');
      handle.dispose();
    });

    testWidgets('semanticLabel names a field whose label the caller draws '
        '(rules-seats: no label, no hint)', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, const OreumInput(semanticLabel: '승차정원'));
      expect(_textFields(tester).single.label, '승차정원');
      expect((await _typed(tester, '15')).label, '승차정원');
      handle.dispose();
    });

    testWidgets('semanticLabel wins over the hint (aria-label + placeholder)', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        const OreumInput(semanticLabel: '공공자료 이름·주소 검색', hint: '이름 또는 주소'),
      );
      expect(_textFields(tester).single.label, '공공자료 이름·주소 검색\n이름 또는 주소');
      expect((await _typed(tester, '한라')).label, '공공자료 이름·주소 검색');
      handle.dispose();
    });

    testWidgets('a hint alone is the name: once while empty, still there '
        'when filled', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, const OreumInput(hint: '이름 또는 주소'));
      expect(_textFields(tester).single.label, '이름 또는 주소');
      expect(find.text('이름 또는 주소'), findsOneWidget);
      expect((await _typed(tester, '한라')).label, '이름 또는 주소');
      handle.dispose();
    });

    testWidgets('an obscured field stays obscured and its suffix button is a '
        'node of its own', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        OreumInput(
          label: '비밀번호',
          obscureText: true,
          suffix: IconButton(
            tooltip: '비밀번호 보기',
            onPressed: () {},
            icon: const Icon(Icons.visibility),
          ),
        ),
      );
      final field = _textFields(tester).single;
      expect(field.label, '비밀번호');
      expect(field.flagsCollection.isObscured, isTrue);
      final button = tester.semantics
          .simulatedAccessibilityTraversal()
          .map((n) => n.getSemanticsData())
          .singleWhere((d) => d.flagsCollection.isButton);
      expect(button.tooltip, '비밀번호 보기');
      expect(button.flagsCollection.isTextField, isFalse);
      handle.dispose();
    });
  });

  group('SearchField', () {
    testWidgets('a name that differs from the hint: one node, name first', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        const SearchField(hint: '장소 이름으로 검색', semanticLabel: '장소 검색'),
      );
      expect(_textFields(tester).single.label, '장소 검색\n장소 이름으로 검색');
      expect((await _typed(tester, '성산')).label, '장소 검색');
      handle.dispose();
    });

    testWidgets('a name equal to the hint is read once (placeholder + equal '
        'aria-label)', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        const SearchField(hint: '가게 이름으로 찾기', semanticLabel: '가게 이름으로 찾기'),
      );
      expect(_textFields(tester).single.label, '가게 이름으로 찾기');
      expect(find.text('가게 이름으로 찾기'), findsOneWidget);
      expect((await _typed(tester, '국수')).label, '가게 이름으로 찾기');
      handle.dispose();
    });

    testWidgets('no name given: the hint is the name, read once', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, const SearchField(hint: '예: 성산일출봉, 협재'));
      expect(_textFields(tester).single.label, '예: 성산일출봉, 협재');
      expect((await _typed(tester, '협재')).label, '예: 성산일출봉, 협재');
      handle.dispose();
    });

    testWidgets('the trailing button stays a node of its own', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        SearchField(
          hint: '이름·주소·시설 검색 (주유소 포함)',
          semanticLabel: '장소 검색',
          trailing: TextButton(onPressed: () {}, child: const Text('AI 검색')),
        ),
      );
      expect(_textFields(tester).single.label, '장소 검색\n이름·주소·시설 검색 (주유소 포함)');
      final button = tester.semantics
          .simulatedAccessibilityTraversal()
          .map((n) => n.getSemanticsData())
          .singleWhere((d) => d.flagsCollection.isButton);
      expect(button.label, 'AI 검색');
      handle.dispose();
    });
  });

  group('TagInput', () {
    testWidgets('the label names the input, with the hint, with tags and '
        'while typing', (tester) async {
      final handle = tester.ensureSemantics();
      var tags = <String>[];
      await _pump(
        tester,
        StatefulBuilder(
          builder: (context, setState) => TagInput(
            label: '가고 싶은 곳',
            hint: '성산일출봉',
            value: tags,
            onChanged: (v) => setState(() => tags = v),
          ),
        ),
      );
      expect(_textFields(tester).single.label, '가고 싶은 곳\n성산일출봉');

      final typing = await _typed(tester, '우도');
      expect(typing.label, '가고 싶은 곳');
      expect(typing.value, '우도');

      await tester.enterText(find.byType(TextField), '우도,');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(tags, ['우도']);
      // With a tag the placeholder is gone; the name is not.
      final after = _textFields(tester).single;
      expect(after.label, '가고 싶은 곳');
      expect(after.value, isEmpty);
      handle.dispose();
    });
  });

  group('a hint that is the name is drawn as hintText draws it', () {
    const hint =
        '따뜻한 한마디, 도움이 되는 여행 정보를 남겨 주세요. '
        '방문한 장소, 여행 시기, 기억에 남는 순간을 나눠 주세요.';
    const spokenKey = ValueKey('spoken');
    const unspokenKey = ValueKey('unspoken');

    Future<void> compare(
      WidgetTester tester, {
      required ThemeChoice choice,
      required int? lines,
      required bool enabled,
      required TextStyle Function(OreumTokens k) styleOf,
    }) async {
      Widget field(Key key, {required bool unspoken}) => Builder(
        builder: (context) {
          final style = styleOf(context.tokens);
          return TextField(
            key: key,
            enabled: enabled,
            maxLines: lines,
            style: style,
            decoration: oreumFieldDecoration(
              context,
              hint: hint,
              hintIsName: unspoken,
              style: style,
              maxLines: lines,
            ),
          );
        },
      );
      await _pump(
        tester,
        Column(
          children: [
            SizedBox(width: 300, child: field(spokenKey, unspoken: false)),
            SizedBox(width: 300, child: field(unspokenKey, unspoken: true)),
          ],
        ),
        choice: choice,
      );
      RenderParagraph hintOf(Key key) => tester.renderObject<RenderParagraph>(
        find.descendant(of: find.byKey(key), matching: find.text(hint)),
      );
      final a = hintOf(spokenKey);
      final b = hintOf(unspokenKey);
      expect(b.text.style, a.text.style);
      expect(b.size, a.size);
      expect(b.maxLines, a.maxLines);
      expect(b.overflow, a.overflow);
      expect(b.textAlign, a.textAlign);
      expect(b.softWrap, a.softWrap);
      final boxA = tester.getRect(find.byKey(spokenKey));
      final boxB = tester.getRect(find.byKey(unspokenKey));
      expect(boxB.size, boxA.size);
      expect(
        b.localToGlobal(Offset.zero) - boxB.topLeft,
        a.localToGlobal(Offset.zero) - boxA.topLeft,
      );
      // The decoration is given the widget instead of the sentence.
      final decoration = tester
          .widget<TextField>(find.byKey(unspokenKey))
          .decoration!;
      expect(decoration.hintText, isNull);
      expect(decoration.hint, isNotNull);
    }

    for (final choice in ThemeChoice.values) {
      for (final lines in <int?>[1, 6]) {
        testWidgets('${choice.name}, maxLines $lines', (tester) async {
          await compare(
            tester,
            choice: choice,
            lines: lines,
            enabled: true,
            styleOf: (k) => OreumType.body.copyWith(color: k.fg),
          );
        });
      }
    }

    testWidgets('a disabled field', (tester) async {
      await compare(
        tester,
        choice: ThemeChoice.light,
        lines: 1,
        enabled: false,
        styleOf: (k) => OreumType.body.copyWith(color: k.fg),
      );
    });

    testWidgets('a field whose own style sets what the hint style does not', (
      tester,
    ) async {
      await compare(
        tester,
        choice: ThemeChoice.light,
        lines: 1,
        enabled: true,
        styleOf: (k) => OreumType.body.copyWith(
          color: k.fg,
          letterSpacing: 1.5,
          wordSpacing: 3,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      );
    });
  });
}
