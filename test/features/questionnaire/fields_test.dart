import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/questionnaire/logic/questions.dart';
import 'package:jeju_tour_flutter/features/questionnaire/ui/questionnaire_fields.dart';

import 'harness.dart';

void main() {
  // The web's native date input has no year window; a typed or restored
  // date outside the picker's default range must not trip its asserts.
  for (final date in ['2020-01-01', '2040-06-30']) {
    testWidgets('date picker opens on an out-of-range date $date', (
      tester,
    ) async {
      final h = Harness();
      await h.pump(
        tester,
        SingleChildScrollView(
          child: QuestionnaireFields(
            question: coreQuestions.first,
            answers: {'q01_mode': 'dates', 'q01_start': date},
            onChange: (_, _) {},
          ),
        ),
      );
      final button = find.descendant(
        of: find.byKey(const ValueKey('field-q01_start')),
        matching: find.byType(IconButton),
      );
      await tapIt(tester, button);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(DatePickerDialog), findsOneWidget);
    });
  }
}
