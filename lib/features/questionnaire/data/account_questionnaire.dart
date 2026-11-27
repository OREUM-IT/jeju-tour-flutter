/// client/features/home/account-questionnaire.ts — GET/PUT/DELETE
/// /api/member/questionnaire with revision compare-and-swap. A failed write
/// may have reached the database: callers must GET again before any next
/// write and never retry with the old revision or null.
library;

import '../../../core/api/api_client.dart' show CancelToken;
import '../logic/questionnaire_draft.dart';
import '../logic/trip_questionnaire.dart';
import 'transport.dart';

const _path = '/member/questionnaire';
final _uuid = RegExp(
  r'^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$',
  caseSensitive: false,
);
const _maxResponseBytes = 65536;

const accountQuestionnaireMessages = {
  'QUESTIONNAIRE_CONFLICT':
      '다른 기기에서 설문이 변경됐어요. 작성 중인 답변은 그대로예요. 계정 저장 상태를 다시 확인해 주세요.',
  'QUESTIONNAIRE_UNAVAILABLE': '계정 설문 저장소를 사용할 수 없어요. 잠시 후 저장 상태를 다시 확인해 주세요.',
  'QUESTIONNAIRE_INVALID': '설문 답변을 확인한 뒤 다시 저장해 주세요.',
  'QUESTIONNAIRE_INVALID_RESPONSE': '계정 설문 응답을 확인하지 못했어요. 저장 상태를 다시 확인해 주세요.',
  'QUESTIONNAIRE_UNCONFIRMED': '요청 결과를 확인하지 못했어요. 계정 저장 상태를 다시 확인해 주세요.',
  'LOGIN_REQUIRED': '로그인 상태를 확인한 뒤 계정 설문을 다시 불러와 주세요.',
};

class AccountQuestionnaireError implements Exception {
  const AccountQuestionnaireError(this.code);
  final String code;
  String get message =>
      accountQuestionnaireMessages[code] ??
      accountQuestionnaireMessages['QUESTIONNAIRE_UNCONFIRMED']!;
  @override
  String toString() => message;
}

Never _fail(String code) => throw AccountQuestionnaireError(code);

AccountQuestionnaireDraft? _parseDraft(Object? raw) {
  if (raw == null) return null;
  if (raw is! Map ||
      raw.length != 5 ||
      raw['questionnaireVersion'] != questionnaireVersion ||
      raw['current'] is! String ||
      (raw['current'] as String).length > 64 ||
      raw['revision'] is! String ||
      !_uuid.hasMatch(raw['revision'] as String)) {
    _fail('QUESTIONNAIRE_INVALID_RESPONSE');
  }
  final savedAt = raw['savedAt'];
  if (savedAt is! int || savedAt <= 0 || savedAt > 8.64e15) {
    _fail('QUESTIONNAIRE_INVALID_RESPONSE');
  }
  final answers = parseQuestionnaireAnswers(raw['answers']);
  if (answers == null) _fail('QUESTIONNAIRE_INVALID_RESPONSE');
  return AccountQuestionnaireDraft(
    answers: answers,
    current: restoreQuestionnaireStep(raw['current'], answers),
    savedAt: savedAt,
    revision: raw['revision'] as String,
  );
}

class AccountQuestionnaireClient {
  AccountQuestionnaireClient(this.member, this.transport);
  final MemberAccess member;
  final RawTransport transport;

  Future<AccountQuestionnaireDraft?> _request(
    String owner,
    String method,
    Object? body,
    CancelToken? parent,
  ) async {
    try {
      final res = await memberRequest(
        member: member,
        transport: transport,
        owner: owner,
        method: method,
        path: _path,
        body: body,
        parent: parent,
        maxBytes: _maxResponseBytes,
        unconfirmed: 'QUESTIONNAIRE_UNCONFIRMED',
        invalidResponse: 'QUESTIONNAIRE_INVALID_RESPONSE',
        statusCode: (s) => s == 409
            ? 'QUESTIONNAIRE_CONFLICT'
            : s == 401
            ? 'LOGIN_REQUIRED'
            : s == 503
            ? 'QUESTIONNAIRE_UNAVAILABLE'
            : const [400, 413, 422].contains(s)
            ? 'QUESTIONNAIRE_INVALID'
            : 'QUESTIONNAIRE_UNCONFIRMED',
      );
      final draft = _parseDraft(res.body);
      if ((method == 'PUT' && draft == null) ||
          (method == 'DELETE' && draft != null)) {
        _fail('QUESTIONNAIRE_INVALID_RESPONSE');
      }
      return draft;
    } on CodedError catch (e) {
      _fail(e.code);
    }
  }

  Future<AccountQuestionnaireDraft?> get(String owner, {CancelToken? cancel}) =>
      _request(owner, 'GET', null, cancel);

  /// [revision] null creates the row (PUT with `revision: null`).
  Future<AccountQuestionnaireDraft> save(
    String owner,
    QuestionnaireAnswers answers,
    String current,
    String? revision, {
    CancelToken? cancel,
  }) async {
    final parsed = parseQuestionnaireAnswers(answers);
    if (parsed == null ||
        current.length > 64 ||
        (revision != null && !_uuid.hasMatch(revision))) {
      _fail('QUESTIONNAIRE_INVALID');
    }
    final draft = await _request(owner, 'PUT', {
      'questionnaireVersion': questionnaireVersion,
      'answers': parsed,
      'current': current,
      'revision': revision,
    }, cancel);
    return draft!;
  }

  Future<void> delete(
    String owner,
    String revision, {
    CancelToken? cancel,
  }) async {
    if (!_uuid.hasMatch(revision)) _fail('QUESTIONNAIRE_INVALID');
    await _request(owner, 'DELETE', {'revision': revision}, cancel);
  }
}
