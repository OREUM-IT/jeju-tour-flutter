/// src/shared/questionnaire-draft.ts — tolerant-but-strict parsing of saved
/// drafts (device and account) and the step to resume at.
library;

import 'trip_questionnaire.dart';

const maxQuestionnaireDraftBytes = 32768;

/// AccountQuestionnaireDraft.
class AccountQuestionnaireDraft {
  const AccountQuestionnaireDraft({
    required this.answers,
    required this.current,
    required this.savedAt,
    required this.revision,
  });
  final QuestionnaireAnswers answers;
  final String current;
  final int savedAt;
  final String revision;
  String get version => questionnaireVersion;
}

bool _loneSurrogate(String s) => s.runes.any((r) => r >= 0xD800 && r <= 0xDFFF);

/// Drafts may be unfinished. Known optional/review answers are kept;
/// complete validation belongs to review/submission. Null = rejected.
QuestionnaireAnswers? parseQuestionnaireAnswers(Object? raw) {
  if (raw is! Map || raw.length > allFields.length) return null;
  final answers = <String, Object>{};
  for (final e in raw.entries) {
    final id = e.key;
    final v = e.value;
    if (id is! String) return null;
    final field = allFields[id];
    if (field == null) return null;
    if (field.type == FieldType.multi) {
      final cap = field.maxSelections ?? field.options?.length ?? 0;
      if (v is! List ||
          v.length > cap ||
          v.toSet().length != v.length ||
          v.any((item) => item is! String || !field.hasOption(item)) ||
          (v.length > 1 &&
              v.any((item) => field.isExclusive(item as String)))) {
        return null;
      }
      answers[id] = [for (final item in v) item as String];
    } else {
      // PostgreSQL JSONB cannot hold NUL or unpaired UTF-16 surrogates.
      if (v is! String || v.contains('\u0000') || _loneSurrogate(v)) {
        return null;
      }
      final limit = switch (field.type) {
        FieldType.text => field.maxLength ?? 500,
        FieldType.date => 10,
        FieldType.time => 5,
        _ => 32,
      };
      if (v.length > limit ||
          (field.type == FieldType.single && v != '' && !field.hasOption(v))) {
        return null;
      }
      answers[id] = v;
    }
  }
  return answers;
}

final _coreIds = {for (final q in coreQuestions) q.id};
final _preferenceIds = {for (final q in preferenceQuestions) q.id};

/// Saved results require fresh review; hidden or obsolete question steps
/// restart at Q01.
String restoreQuestionnaireStep(Object? current, QuestionnaireAnswers answers) {
  if (current == 'result' || current == 'review') return 'review';
  if (current == 'preferences') return 'preferences';
  final visible = visibleQuestions(
    answers,
  ).where((q) => !_preferenceIds.contains(q.id));
  return current is String &&
          (_coreIds.contains(current) || visible.any((q) => q.id == current))
      ? current
      : 'Q01';
}
