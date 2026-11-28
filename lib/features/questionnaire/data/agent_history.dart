/// client/lib/agent-history.ts — GET/DELETE /api/member/agent-recommendations.
/// The server records accepted AI results itself; the app only reads and
/// deletes its own member's records.
library;

import '../../../core/api/api_client.dart' show CancelToken;
import '../logic/questionnaire_draft.dart';
import '../logic/trip_questionnaire.dart';
import 'agent_recommendation.dart';
import 'transport.dart';

const _path = '/member/agent-recommendations';
const agentHistoryLimit = 20;
const _maxResponseBytes = 2 * 1024 * 1024;
final _uuid = RegExp(
  r'^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$',
  caseSensitive: false,
);

class AgentHistoryItem {
  const AgentHistoryItem.readable({
    required this.id,
    required this.savedAt,
    required String this.questionnaireVersion,
    required this.answers,
    required AgentAnswer this.response,
    required AgentMetadata this.metadata,
  }) : readable = true;
  const AgentHistoryItem.unreadable({required this.id, required this.savedAt})
    : readable = false,
      questionnaireVersion = null,
      answers = null,
      response = null,
      metadata = null;

  final String id;
  final int savedAt;
  final bool readable;
  final String? questionnaireVersion;

  /// Null for a record made with an older questionnaire.
  final QuestionnaireAnswers? answers;
  final AgentAnswer? response;
  final AgentMetadata? metadata;
}

const agentHistoryMessages = {
  'AGENT_HISTORY_UNAVAILABLE': 'AI 추천 기록 저장소를 사용할 수 없어요. 잠시 후 다시 불러와 주세요.',
  'AGENT_HISTORY_INVALID_RESPONSE': 'AI 추천 기록을 확인하지 못했어요. 다시 불러와 주세요.',
  'AGENT_HISTORY_UNCONFIRMED': '요청 결과를 확인하지 못했어요. 기록을 다시 불러와 주세요.',
  'LOGIN_REQUIRED': '로그인 상태를 확인한 뒤 AI 추천 기록을 다시 불러와 주세요.',
};

class AgentHistoryError implements Exception {
  const AgentHistoryError(this.code);
  final String code;
  String get message =>
      agentHistoryMessages[code] ??
      agentHistoryMessages['AGENT_HISTORY_UNCONFIRMED']!;
  @override
  String toString() => message;
}

Never _fail(String code) => throw AgentHistoryError(code);

AgentHistoryItem parseHistoryItem(Object? raw) {
  if (raw is! Map ||
      raw['id'] is! String ||
      !_uuid.hasMatch(raw['id'] as String)) {
    _fail('AGENT_HISTORY_INVALID_RESPONSE');
  }
  final savedAt = raw['savedAt'];
  if (savedAt is! int || savedAt <= 0 || savedAt > 8.64e15) {
    _fail('AGENT_HISTORY_INVALID_RESPONSE');
  }
  final id = raw['id'] as String;
  if (raw['readable'] == false && raw.length == 3) {
    return AgentHistoryItem.unreadable(id: id, savedAt: savedAt);
  }
  final version = raw['questionnaireVersion'];
  if (raw['readable'] != true ||
      raw.length != 7 ||
      version is! String ||
      version.isEmpty ||
      version.length > 100) {
    _fail('AGENT_HISTORY_INVALID_RESPONSE');
  }
  final response = parseAgentAnswer(raw['response']);
  final metadata = parseAgentMetadata(raw['metadata']);
  if (response == null || metadata == null) {
    _fail('AGENT_HISTORY_INVALID_RESPONSE');
  }
  final answers = raw['answers'] == null
      ? null
      : parseQuestionnaireAnswers(raw['answers']);
  if (raw['answers'] != null && answers == null) {
    _fail('AGENT_HISTORY_INVALID_RESPONSE');
  }
  return AgentHistoryItem.readable(
    id: id,
    savedAt: savedAt,
    questionnaireVersion: version,
    answers: answers,
    response: response,
    metadata: metadata,
  );
}

class AgentHistoryClient {
  AgentHistoryClient(this.member, this.transport);
  final MemberAccess member;
  final RawTransport transport;

  Future<({int status, Object? body})> _request(
    String owner,
    String method,
    Object? body,
    CancelToken? cancel,
  ) async {
    try {
      return await memberRequest(
        member: member,
        transport: transport,
        owner: owner,
        method: method,
        path: _path,
        body: body,
        parent: cancel,
        maxBytes: _maxResponseBytes,
        unconfirmed: 'AGENT_HISTORY_UNCONFIRMED',
        invalidResponse: 'AGENT_HISTORY_INVALID_RESPONSE',
        passThrough: method == 'DELETE' ? (s) => s == 404 : null,
        statusCode: (s) => s == 401
            ? 'LOGIN_REQUIRED'
            : s == 503
            ? 'AGENT_HISTORY_UNAVAILABLE'
            : 'AGENT_HISTORY_UNCONFIRMED',
      );
    } on CodedError catch (e) {
      _fail(e.code);
    }
  }

  /// Newest first, at most [agentHistoryLimit] items.
  Future<List<AgentHistoryItem>> list(
    String owner, {
    CancelToken? cancel,
  }) async {
    final res = await _request(owner, 'GET', null, cancel);
    final data = res.body;
    if (data is! List || data.length > agentHistoryLimit) {
      _fail('AGENT_HISTORY_INVALID_RESPONSE');
    }
    final items = [for (final raw in data) parseHistoryItem(raw)];
    if (items.map((i) => i.id).toSet().length != items.length) {
      _fail('AGENT_HISTORY_INVALID_RESPONSE');
    }
    return items;
  }

  /// 'missing' means another device already deleted it.
  Future<String> delete(String owner, String id, {CancelToken? cancel}) async {
    if (!_uuid.hasMatch(id)) _fail('AGENT_HISTORY_INVALID_RESPONSE');
    final res = await _request(owner, 'DELETE', {'id': id}, cancel);
    if (res.status == 404) return 'missing';
    if (res.body != null) _fail('AGENT_HISTORY_INVALID_RESPONSE');
    return 'deleted';
  }
}
