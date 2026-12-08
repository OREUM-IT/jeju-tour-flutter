// 계정 · 폼 조각 — the web draws `<label>이메일<input/></label>` (AccountPage.tsx,
// ProfileFields.tsx, TicketEditor.tsx …), which names the input. FieldBlock
// drew the label as a text of its own and the OreumField under it had no
// name at all (`<input aria-label="">` in the web build); an OreumField with
// a semanticLabel was two text fields (the `textField: true` wrapper could
// not share the field's node).
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/account/entry.dart';
import 'package:jeju_tour_flutter/features/account/form_kit.dart';
import 'package:jeju_tour_flutter/theme/app_theme.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';

import 'wp9_harness.dart';

List<SemanticsData> _nodes(WidgetTester tester) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    node.getSemanticsData(),
];

List<SemanticsData> _textFields(WidgetTester tester) => [
  for (final d in _nodes(tester))
    if (d.flagsCollection.isTextField) d,
];

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: buildOreumTheme(ThemeChoice.light),
    home: Scaffold(
      body: Padding(padding: const EdgeInsets.all(16), child: child),
    ),
  ),
);

Future<SemanticsData> _typed(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  return _textFields(tester).single;
}

Finder _field(String key) => find.descendant(
  of: find.byKey(ValueKey(key)),
  matching: find.byType(TextField),
);

void main() {
  group('OreumField', () {
    late TextEditingController c;
    setUp(() => c = TextEditingController());
    tearDown(() => c.dispose());

    testWidgets('inside a FieldBlock it takes the block\'s label, empty and '
        'filled; the label stays a text of its own', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        FieldBlock(
          label: '이메일',
          child: OreumField(controller: c),
        ),
      );
      expect(_textFields(tester).single.label, '이메일');
      expect(
        _nodes(tester).where((d) => d.label == '이메일'),
        hasLength(2),
        reason: 'the visible label and the field',
      );
      final typed = await _typed(tester, 'you@example.com');
      expect(typed.label, '이메일');
      expect(typed.value, 'you@example.com');
      handle.dispose();
    });

    testWidgets('a trailing (필수) is not part of the name; the hint follows '
        'the name while the field is empty', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        FieldBlock(
          label: '닉네임',
          trailing: const Text('(필수)'),
          child: OreumField(controller: c, hint: '여행자'),
        ),
      );
      expect(_textFields(tester).single.label, '닉네임\n여행자');
      expect((await _typed(tester, '오름이')).label, '닉네임');
      // Still read with the label text above.
      expect(find.text('(필수)'), findsOneWidget);
      expect(_nodes(tester).where((d) => d.label.contains('(필수)')), isNotEmpty);
      handle.dispose();
    });

    testWidgets('a block whose child is a Stack (the ticket date field) or a '
        'Column (the community body) names the field in it', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        FieldBlock(
          label: '이용일',
          child: Stack(
            alignment: Alignment.centerRight,
            children: [
              OreumField(controller: c, hint: 'YYYY-MM-DD'),
              IconButton(
                tooltip: '이용일',
                onPressed: () {},
                icon: const Icon(Icons.calendar_today),
              ),
            ],
          ),
        ),
      );
      expect(_textFields(tester).single.label, '이용일\nYYYY-MM-DD');
      expect(
        _nodes(tester).where((d) => d.flagsCollection.isButton),
        hasLength(1),
      );
      expect((await _typed(tester, '2026-12-24')).label, '이용일');

      await _pump(
        tester,
        FieldBlock(
          label: '내용',
          child: Column(
            children: [
              OreumField(controller: c, semanticLabel: '내용', hint: '나눠 주세요.'),
              const Text('10 / 10,000'),
            ],
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      // 2026-12-24 is still in the controller: no hint.
      expect(_textFields(tester).single.label, '내용');
      handle.dispose();
    });

    testWidgets('semanticLabel wins over the block (티켓 이름 *) and is one '
        'node, not two', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        FieldBlock(
          label: '티켓 이름 *',
          child: OreumField(
            controller: c,
            semanticLabel: '티켓 이름',
            hint: '예: 제주난타',
          ),
        ),
      );
      expect(_textFields(tester).single.label, '티켓 이름\n예: 제주난타');
      expect((await _typed(tester, '제주난타')).label, '티켓 이름');
      handle.dispose();
    });

    testWidgets('outside a block: semanticLabel, else the hint (read once)', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        OreumField(
          controller: c,
          semanticLabel: '익명으로 댓글 남기기',
          hint: '따뜻한 한마디',
        ),
      );
      expect(_textFields(tester).single.label, '익명으로 댓글 남기기\n따뜻한 한마디');
      expect((await _typed(tester, '좋아요')).label, '익명으로 댓글 남기기');

      c.clear();
      await _pump(tester, OreumField(controller: c, hint: '이름·예약번호·장소'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(_textFields(tester).single.label, '이름·예약번호·장소');
      expect(find.text('이름·예약번호·장소'), findsOneWidget);
      expect((await _typed(tester, '난타')).label, '이름·예약번호·장소');
      handle.dispose();
    });

    testWidgets('an obscured field keeps its flag with the name', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        FieldBlock(
          label: '비밀번호',
          child: OreumField(controller: c, obscureText: true),
        ),
      );
      final node = _textFields(tester).single;
      expect(node.label, '비밀번호');
      expect(node.flagsCollection.isObscured, isTrue);
      handle.dispose();
    });
  });

  testWidgets('the sign-in form: 이메일 and 비밀번호 are named, 비밀번호 보기 is a '
      'button of its own', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpWp9(tester, const AccountEntry(), width: 390);
    await settle(tester);
    expect(_field('member-email'), findsOneWidget);
    expect(_field('member-password'), findsOneWidget);

    var fields = _textFields(tester);
    expect(fields.map((d) => d.label), ['이메일', '비밀번호']);
    expect(fields[0].flagsCollection.isObscured, isFalse);
    expect(fields[1].flagsCollection.isObscured, isTrue);

    final show = _nodes(tester).singleWhere((d) => d.label == '비밀번호 보기');
    expect(show.flagsCollection.isButton, isTrue);
    expect(show.flagsCollection.isTextField, isFalse);

    await tester.enterText(_field('member-email'), 'you@example.com');
    await tester.enterText(_field('member-password'), 'secret-pass');
    await settle(tester);
    fields = _textFields(tester);
    expect(fields.map((d) => d.label), ['이메일', '비밀번호']);
    expect(fields[0].value, 'you@example.com');
    // Obscured: the characters are not handed to the screen reader.
    expect(fields[1].flagsCollection.isObscured, isTrue);
    expect(fields[1].value, isNot(contains('secret-pass')));
    expectClean(tester);
    handle.dispose();
  });

  testWidgets('the sign-up form: every field is named by its label alone', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpWp9(tester, const AccountEntry(), width: 390, height: 1600);
    await settle(tester);
    await tapIn(tester, find.byKey(const ValueKey('mode-signup')));
    await settle(tester);
    expect(find.text('1단계 · 계정 정보'), findsOneWidget);

    // The phone field has a placeholder; the name comes first.
    expect(_textFields(tester).map((d) => d.label), [
      '이메일',
      '닉네임',
      '이름',
      '전화번호\n010-1234-5678',
      '비밀번호',
      '비밀번호 확인',
    ]);

    await tester.enterText(_field('signup-phone'), '01012345678');
    await settle(tester);
    expect(_textFields(tester)[3].label, '전화번호');
    expectClean(tester);
    handle.dispose();
  });
}
