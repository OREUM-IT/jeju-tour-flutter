import 'package:flutter/foundation.dart';

import '../models/json.dart';

/// Questionnaire answers + context kept in memory for this run only
/// (client/features/home/questionnaire-session.ts) — no storage, account or
/// model API. Answer/context shapes belong to the home work package.
class QuestionnaireSession {
  const QuestionnaireSession(this.answers, this.context);
  final JsonMap answers;
  final JsonMap context;
}

class QuestionnaireSessionHolder extends ChangeNotifier
    implements ValueListenable<QuestionnaireSession?> {
  QuestionnaireSession? _current;

  @override
  QuestionnaireSession? get value => _current;

  /// Copies list answers so later edits do not leak in.
  void remember(JsonMap answers, [JsonMap context = const {}]) {
    _current = QuestionnaireSession(
      {
        for (final e in answers.entries)
          e.key: e.value is List ? [...e.value as List] : e.value,
      },
      {...context},
    );
    notifyListeners();
  }

  void clear() {
    _current = null;
    notifyListeners();
  }
}
