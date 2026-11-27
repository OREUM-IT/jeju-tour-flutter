/// client/features/home/questionnaire-storage.ts — explicit, device-only
/// saving. Account scopes never fall back to a guest or another member's
/// draft. Keys: `oreum-questionnaire-v1:guest` and
/// `oreum-questionnaire-v1:member:<uid>`.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../logic/questionnaire_draft.dart';
import '../logic/trip_questionnaire.dart';

const _storageVersion = 1;
const maxStoredChars = maxQuestionnaireDraftBytes;

class QuestionnaireDraft {
  const QuestionnaireDraft({
    required this.answers,
    required this.current,
    required this.savedAt,
  });
  final QuestionnaireAnswers answers;
  final String current;
  final int savedAt;
}

enum DraftReadStatus { saved, missing, invalid, unavailable }

class QuestionnaireDraftRead {
  const QuestionnaireDraftRead(this.status, [this.draft]);
  final DraftReadStatus status;
  final QuestionnaireDraft? draft;
}

/// The storage error copy (i18n keys).
class QuestionnaireStorageError implements Exception {
  const QuestionnaireStorageError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// The device key for [owner] (null = guest).
String questionnaireKeyFor(String? owner) {
  if (owner != null && (owner.isEmpty || owner.length > 128)) {
    throw ArgumentError('Invalid draft owner');
  }
  return 'oreum-questionnaire-v$_storageVersion:${owner == null ? 'guest' : 'member:${Uri.encodeComponent(owner)}'}';
}

const _storedKeys = {
  'version',
  'questionnaireVersion',
  'owner',
  'answers',
  'current',
  'savedAt',
};

QuestionnaireDraft? _parseStored(Object? raw, String? owner) {
  if (raw is! Map ||
      raw.keys.any((k) => !_storedKeys.contains(k)) ||
      raw['version'] != _storageVersion ||
      raw['questionnaireVersion'] != questionnaireVersion ||
      raw['owner'] != owner) {
    return null;
  }
  final savedAt = raw['savedAt'];
  if (savedAt is! int || savedAt <= 0 || savedAt > 8.64e15) return null;
  final answers = parseQuestionnaireAnswers(raw['answers']);
  if (answers == null) return null;
  return QuestionnaireDraft(
    answers: answers,
    current: restoreQuestionnaireStep(raw['current'], answers),
    savedAt: savedAt,
  );
}

class QuestionnaireStorage {
  QuestionnaireStorage(this._prefs, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;
  final SharedPreferences? _prefs;
  final DateTime Function() _now;

  QuestionnaireDraftRead read(String? owner) {
    String? stored;
    try {
      final p = _prefs;
      if (p == null) {
        return const QuestionnaireDraftRead(DraftReadStatus.unavailable);
      }
      stored = p.getString(questionnaireKeyFor(owner));
    } catch (_) {
      return const QuestionnaireDraftRead(DraftReadStatus.unavailable);
    }
    if (stored == null) {
      return const QuestionnaireDraftRead(DraftReadStatus.missing);
    }
    if (stored.length > maxStoredChars) {
      return const QuestionnaireDraftRead(DraftReadStatus.invalid);
    }
    try {
      final draft = _parseStored(jsonDecode(stored), owner);
      return draft != null
          ? QuestionnaireDraftRead(DraftReadStatus.saved, draft)
          : const QuestionnaireDraftRead(DraftReadStatus.invalid);
    } catch (_) {
      return const QuestionnaireDraftRead(DraftReadStatus.invalid);
    }
  }

  /// The exact JSON written for [owner] (exposed for tests).
  static String encode(
    String? owner,
    QuestionnaireAnswers parsed,
    String current,
    int savedAt,
  ) => jsonEncode({
    'version': _storageVersion,
    'questionnaireVersion': questionnaireVersion,
    'owner': owner,
    'answers': parsed,
    'current': current,
    'savedAt': savedAt,
  });

  Future<QuestionnaireDraft> save(
    String? owner,
    QuestionnaireAnswers answers,
    String current,
  ) async {
    final parsed = parseQuestionnaireAnswers(answers);
    if (parsed == null) {
      throw const QuestionnaireStorageError(
        '설문 입력을 확인해 주세요. 저장 가능한 길이나 형식을 벗어난 항목이 있어요.',
      );
    }
    final savedAt = _now().millisecondsSinceEpoch;
    final stored = encode(owner, parsed, current, savedAt);
    if (stored.length > maxStoredChars) {
      throw const QuestionnaireStorageError('설문 내용이 너무 길어 저장하지 못했어요.');
    }
    try {
      final ok = await _prefs!.setString(questionnaireKeyFor(owner), stored);
      if (!ok) throw StateError('setString');
    } catch (_) {
      throw const QuestionnaireStorageError(
        '이 기기에 저장하지 못했어요. 브라우저 저장 공간과 설정을 확인해 주세요.',
      );
    }
    return QuestionnaireDraft(
      answers: parsed,
      current: restoreQuestionnaireStep(current, parsed),
      savedAt: savedAt,
    );
  }

  Future<void> delete(String? owner) async {
    try {
      await _prefs!.remove(questionnaireKeyFor(owner));
    } catch (_) {
      throw const QuestionnaireStorageError(
        '저장한 설문을 삭제하지 못했어요. 브라우저 저장 설정을 확인해 주세요.',
      );
    }
  }
}
