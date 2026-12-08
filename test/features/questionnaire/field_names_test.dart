// 여행 설문 — QuestionnaireFields.tsx `<label htmlFor={field.id}>` names the
// input or textarea under it, '(입력 필요)' included: the web's input has no
// `required` attribute, so its name is where a required field says so. The
// legend was a text of its own and the field had no name (a date field only
// its YYYY-MM-DD hint, while empty).
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/questionnaire/logic/questions.dart';
import 'package:jeju_tour_flutter/features/questionnaire/ui/questionnaire_fields.dart';

import 'harness.dart';

List<SemanticsData> _nodes(WidgetTester tester) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    node.getSemanticsData(),
];

List<SemanticsData> _textFields(WidgetTester tester) => [
  for (final d in _nodes(tester))
    if (d.flagsCollection.isTextField) d,
];

Finder _input(String id) => find.byKey(ValueKey('input-$id'));

void main() {
  testWidgets('a required date field: named by its legend with (입력 필요), '
      'the picker button is a node of its own', (tester) async {
    final handle = tester.ensureSemantics();
    var answers = <String, Object>{'q01_mode': 'dates'};
    final h = Harness();
    await h.pump(
      tester,
      SingleChildScrollView(
        child: StatefulBuilder(
          builder: (context, setState) => QuestionnaireFields(
            question: coreQuestions.first,
            answers: answers,
            onChange: (f, v) => setState(() => answers = {...answers, f: v}),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(_textFields(tester).map((d) => d.label), [
      '여행 시작일 (입력 필요)\nYYYY-MM-DD',
      '여행 종료일 (입력 필요)\nYYYY-MM-DD',
    ]);
    // The legend, with its (입력 필요), is still read as a text of its own.
    expect(
      _nodes(tester).where(
        (d) => d.label == '여행 시작일 (입력 필요)' && !d.flagsCollection.isTextField,
      ),
      hasLength(1),
    );
    final buttons = _nodes(
      tester,
    ).where((d) => d.flagsCollection.isButton && d.tooltip == '여행 시작일');
    expect(buttons, hasLength(1));
    expect(buttons.single.flagsCollection.isTextField, isFalse);

    await tester.enterText(_input('q01_start'), '2026-12-24');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final fields = _textFields(tester);
    expect(fields, hasLength(2));
    expect(fields[0].label, '여행 시작일 (입력 필요)');
    expect(fields[0].value, '2026-12-24');
    expect(fields[1].label, '여행 종료일 (입력 필요)\nYYYY-MM-DD');
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('a text field and a number field: named by their legend, '
      'empty and filled; only a required one says (입력 필요)', (tester) async {
    final handle = tester.ensureSemantics();
    final q03 = coreQuestions.firstWhere((q) => q.id == 'Q03');
    var answers = <String, Object>{'q03_start': 'other'};
    final h = Harness();
    await h.pump(
      tester,
      SingleChildScrollView(
        child: StatefulBuilder(
          builder: (context, setState) => QuestionnaireFields(
            question: q03,
            answers: answers,
            onChange: (f, v) => setState(() => answers = {...answers, f: v}),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(_textFields(tester).map((d) => d.label), [
      '다른 출발 지점 (입력 필요)',
      '주로 머무는 권역 (선택)',
    ]);
    await tester.enterText(_input('q03_stay'), '애월');
    await tester.pump();
    final stay = _textFields(tester)[1];
    expect(stay.label, '주로 머무는 권역 (선택)');
    expect(stay.value, '애월');

    await h.pump(
      tester,
      SingleChildScrollView(
        child: QuestionnaireFields(
          question: coreQuestions.first,
          answers: const {'q01_mode': 'duration', 'q01_days': '3'},
          onChange: (_, _) {},
        ),
      ),
    );
    await tester.pump();
    final days = _textFields(tester).single;
    expect(days.label, '총 여행 일수 (입력 필요)');
    expect(days.value, '3');
    expect(tester.takeException(), isNull);
    handle.dispose();
  });
}
