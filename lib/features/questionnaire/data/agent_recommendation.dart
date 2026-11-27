/// client/lib/agent-recommendation.ts + agent-availability.ts — AI place
/// candidates. Submit exactly once (POST /api/agent/recommend), then only
/// read that job's status every 2 s (POST /api/agent/recommend/status) up
/// to 12 minutes; never resubmit automatically. A 429 carries Retry-After
/// for a manual retry. Leaving cancels queued work best-effort
/// (POST /api/agent/recommend/cancel).
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/api/api_client.dart' show CancelToken;
import '../../../models/course_place.dart';
import '../logic/trip_questionnaire.dart';
import 'transport.dart';

const agentNoticeLabels = {
  'indoor_unverified': '실내 이용 조건은 장소별 확인이 필요해요.',
  'wheelchair_unverified': '휠체어 접근 가능 여부는 장소에 직접 확인해 주세요.',
  'hours_unverified': '방문 날짜와 시각의 영업 여부를 확인해 주세요.',
  'cost_unknown': '입장료와 이용 비용은 확인되지 않았어요.',
};

const agentErrorMessages = {
  'LOGIN_REQUIRED': '로그인 상태를 확인해 주세요. 로그인한 뒤 AI 후보를 요청할 수 있어요.',
  'AGENT_BUSY': '이전 요청 처리 또는 서버 실행 제한으로 잠시 기다려야 해요.',
  'AGENT_QUEUE_FULL': '현재 대기 요청이 가득 찼어요. 새 요청은 접수되지 않았어요. 잠시 후 다시 요청해 주세요.',
  'AGENT_JOB_EXPIRED': '요청 보관 시간이 지났어요. 자동으로 다시 실행하지 않았어요.',
  'AGENT_JOB_CANCELLED': '대기하던 요청이 취소됐어요.',
  'AGENT_JOB_NOT_FOUND':
      '서버에서 요청 상태를 찾지 못했어요. 서버 재시작이나 보관 시간 만료 때문일 수 있어요. 자동으로 다시 실행하지 않았어요.',
  'AGENT_JOB_ALREADY_RUNNING': '이미 실행 중인 요청이에요. 같은 요청을 다시 실행하지 않았어요.',
  'AGENT_RATE_LIMITED': '지금은 AI 요청 한도에 도달했어요. 시간을 두고 이용해 주세요.',
  'AGENT_DUPLICATE_REQUEST': '이미 보낸 요청이에요. 같은 요청을 자동으로 다시 보내지 않았어요.',
  'AGENT_UNAVAILABLE': '지금은 AI 후보 확인을 이용할 수 없어요. 아래 로컬 테마 후보는 계속 살펴볼 수 있어요.',
  'AGENT_TIMEOUT_NO_RETRY':
      '응답을 기다리는 시간이 지났어요. 서버에서는 처리 중일 수 있어요. 자동으로 다시 요청하지 않았어요.',
  'AGENT_RESPONSE_BLOCKED': '조건과 장소를 확인할 수 없어 AI 결과를 표시하지 않았어요. 응답을 검토해 주세요.',
  'INVALID_QUESTIONNAIRE': '설문 응답을 다시 확인해 주세요. 필요한 항목을 수정한 뒤 요청할 수 있어요.',
  'QUESTIONNAIRE_TOO_LONG': '자유 입력이 길어 전송하지 못했어요. 중요한 여행 조건을 중심으로 정리해 주세요.',
  'AGENT_INVALID_RESPONSE': 'AI 결과의 장소나 조건을 확인할 수 없어 표시하지 않았어요.',
  'AGENT_UPSTREAM_UNAVAILABLE':
      '요청 상태를 확인하지 못했어요. 서버에서는 처리 중일 수 있어요. 자동으로 다시 요청하지 않았어요.',
};

class AgentRequestError implements Exception {
  const AgentRequestError(this.code, [this.retryAfterSeconds]);
  final String code;
  final int? retryAfterSeconds;
  String get message =>
      agentErrorMessages[code] ??
      agentErrorMessages['AGENT_UPSTREAM_UNAVAILABLE']!;
  @override
  String toString() => 'AgentRequestError($code)';
}

Never _invalid() => throw const AgentRequestError('AGENT_INVALID_RESPONSE');

const agentActions = [
  'recommend',
  'cannot_confirm',
  'ask_clarification',
  'impossible',
];
const agentRequirements = [
  'indoor_required',
  'wheelchair',
  'open_at',
  'budget_cap',
];

class RequirementClaim {
  const RequirementClaim(this.placeId, this.requirement, this.verdict);
  final String placeId;
  final String requirement;

  /// 'pass' | 'fail' | 'unknown'.
  final String verdict;
}

class AgentAnswer {
  const AgentAnswer({
    required this.action,
    required this.placeIds,
    required this.requirementClaims,
    required this.confirmationNotice,
    required this.noticeTopics,
  });
  final String action;
  final List<String> placeIds;
  final List<RequirementClaim> requirementClaims;
  final bool confirmationNotice;
  final List<String> noticeTopics;
}

class SupportedRequirement {
  const SupportedRequirement(this.type, this.value, [this.date]);
  final String type;
  final Object value;
  final String? date;
}

class AgentMetadata {
  const AgentMetadata({
    required this.questionnaireVersion,
    required this.unsupportedConditions,
    required this.supportedRequirements,
    required this.notices,
    required this.queryLength,
  });
  final String questionnaireVersion;
  final List<String> unsupportedConditions;
  final List<SupportedRequirement> supportedRequirements;
  final List<String> notices;
  final int queryLength;
}

/// Whether the server recorded the result in the member's history.
class AgentHistoryReceipt {
  const AgentHistoryReceipt(this.status, [this.id]);

  /// 'saved' | 'failed' | 'unconfirmed'.
  final String status;
  final String? id;
}

class AgentRecommendation {
  const AgentRecommendation({
    required this.requestId,
    required this.response,
    required this.metadata,
    required this.history,
  });
  final String requestId;
  final AgentAnswer response;
  final AgentMetadata metadata;
  final AgentHistoryReceipt? history;
}

class AgentProgress {
  const AgentProgress(this.status, this.position);

  /// 'queued' | 'running'.
  final String status;
  final int position;
}

bool _strings(Object? v, [int max = 60]) =>
    v is List &&
    v.length <= max &&
    v.every((x) => x is String && x.length <= 4000);
bool _isRequirement(Object? v) => v is String && agentRequirements.contains(v);

/// The Gateway answer fields shared by a live result and a history record.
AgentAnswer? parseAgentAnswer(Object? r) {
  if (r is! Map ||
      r['action'] is! String ||
      !agentActions.contains(r['action']) ||
      !_strings(r['placeIds'], 5)) {
    return null;
  }
  final placeIds = [for (final x in r['placeIds'] as List) x as String];
  if (placeIds.any((id) => id.isEmpty || id.length > 160) ||
      placeIds.toSet().length != placeIds.length ||
      r['confirmationNotice'] is! bool ||
      !_strings(r['noticeTopics'], 4) ||
      (r['noticeTopics'] as List).any(
        (t) => !agentNoticeLabels.containsKey(t),
      ) ||
      r['requirementClaims'] is! List ||
      (r['requirementClaims'] as List).length > 20) {
    return null;
  }
  final claims = <RequirementClaim>[];
  for (final c in r['requirementClaims'] as List) {
    if (c is! Map ||
        c['placeId'] is! String ||
        !placeIds.contains(c['placeId']) ||
        !_isRequirement(c['requirement']) ||
        c['verdict'] is! String ||
        !const ['pass', 'fail', 'unknown'].contains(c['verdict'])) {
      return null;
    }
    claims.add(
      RequirementClaim(
        c['placeId'] as String,
        c['requirement'] as String,
        c['verdict'] as String,
      ),
    );
  }
  final action = r['action'] as String;
  final notice = r['confirmationNotice'] as bool;
  if (action == 'cannot_confirm' && notice != true) return null;
  if (const ['ask_clarification', 'impossible'].contains(action) &&
      placeIds.isNotEmpty) {
    return null;
  }
  return AgentAnswer(
    action: action,
    placeIds: placeIds,
    requirementClaims: claims,
    confirmationNotice: notice,
    noticeTopics: [for (final t in r['noticeTopics'] as List) t as String],
  );
}

AgentMetadata? parseAgentMetadata(Object? m) {
  if (m is! Map ||
      m['questionnaireVersion'] is! String ||
      (m['questionnaireVersion'] as String).length > 100 ||
      !_strings(m['unsupportedConditions']) ||
      !_strings(m['notices'])) {
    return null;
  }
  final q = m['queryLength'];
  if (q is! num || q != q.roundToDouble() || q < 1 || q > 4000) return null;
  final reqs = m['supportedRequirements'];
  if (reqs is! List || reqs.length > 4) return null;
  final supported = <SupportedRequirement>[];
  for (final item in reqs) {
    if (item is! Map || !_isRequirement(item['type'])) return null;
    final v = item['value'];
    if (v is! bool && v is! num && v is! String) return null;
    supported.add(
      SupportedRequirement(
        item['type'] as String,
        v as Object,
        item['date'] is String ? item['date'] as String : null,
      ),
    );
  }
  return AgentMetadata(
    questionnaireVersion: m['questionnaireVersion'] as String,
    unsupportedConditions: [
      for (final x in m['unsupportedConditions'] as List) x as String,
    ],
    supportedRequirements: supported,
    notices: [for (final x in m['notices'] as List) x as String],
    queryLength: q.toInt(),
  );
}

final _historyId = RegExp(
  r'^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$',
  caseSensitive: false,
);
final _requestId = RegExp(r'^gw-[a-f0-9]{32}$');
final _catalogVersion = RegExp(r'^sha256:[a-f0-9]{64}$');

/// A malformed receipt never rejects the result; it only means the history
/// state is unknown.
AgentHistoryReceipt? _receipt(Object? v) {
  if (v is! Map) return null;
  if (v['status'] == 'saved' &&
      v['id'] is String &&
      _historyId.hasMatch(v['id'] as String) &&
      v.length == 2) {
    return AgentHistoryReceipt('saved', v['id'] as String);
  }
  if ((v['status'] == 'failed' || v['status'] == 'unconfirmed') &&
      v.length == 1) {
    return AgentHistoryReceipt(v['status'] as String);
  }
  return null;
}

/// Defensive parsing of an accepted result (the server verifies the
/// catalogue and conditions authoritatively). Throws AGENT_INVALID_RESPONSE.
@visibleForTesting
AgentRecommendation parseAccepted(Object? value) {
  if (value is! Map || value['success'] != true || value['data'] is! Map) {
    _invalid();
  }
  final data = value['data'] as Map;
  final response = data['response'], metadata = data['metadata'];
  if (data['status'] != 'accepted' ||
      data['schemaVersion'] != '1.0' ||
      data['productionReady'] != false ||
      data['requestId'] is! String ||
      !_requestId.hasMatch(data['requestId'] as String) ||
      data['catalogVersion'] is! String ||
      !_catalogVersion.hasMatch(data['catalogVersion'] as String) ||
      data['policyVersion'] != 'recommendation-validation-v1' ||
      response is! Map ||
      metadata is! Map) {
    _invalid();
  }
  if (response['schemaVersion'] != '1.0' ||
      response['requestId'] != data['requestId']) {
    _invalid();
  }
  final answer = parseAgentAnswer(response);
  final meta = parseAgentMetadata(metadata);
  if (answer == null || meta == null) _invalid();
  return AgentRecommendation(
    requestId: data['requestId'] as String,
    response: answer,
    metadata: meta,
    history: _receipt(data['history']),
  );
}

/// Every returned id must be in the catalogue, or the whole response is
/// rejected (AGENT_INVALID_RESPONSE).
List<CoursePlace> resolveAgentPlaces(
  AgentRecommendation result,
  List<CoursePlace> places,
) {
  final indexed = {for (final p in places) p.id: p};
  final resolved = [for (final id in result.response.placeIds) indexed[id]];
  if (resolved.any((p) => p == null)) _invalid();
  return resolved.cast<CoursePlace>();
}

class _PendingJob {
  const _PendingJob(
    this.status,
    this.position,
    this.requestId,
    this.jobToken,
    this.expiresAt,
  );
  final String status;
  final int position;
  final String requestId;
  final String jobToken;
  final String expiresAt;
  DateTime get expires => DateTime.parse(expiresAt);
}

_PendingJob _pending(Object? value) {
  if (value is! Map || value['success'] != true || value['data'] is! Map) {
    _invalid();
  }
  final d = value['data'] as Map;
  final status = d['status'];
  final position = d['position'];
  final token = d['jobToken'];
  final expires = d['expiresAt'];
  if (d['schemaVersion'] != '1.0' ||
      d['productionReady'] != false ||
      !const ['queued', 'running'].contains(status) ||
      d['requestId'] is! String ||
      !_requestId.hasMatch(d['requestId'] as String) ||
      token is! String ||
      token.length < 32 ||
      token.length > 2048 ||
      expires is! String ||
      DateTime.tryParse(expires) == null ||
      d['pollAfterSeconds'] != 2 ||
      position is! int ||
      (status == 'running' ? position != 0 : position < 1 || position > 8)) {
    _invalid();
  }
  return _PendingJob(
    status as String,
    position,
    d['requestId'] as String,
    token,
    expires,
  );
}

/// Waits for the job flow (test hook: replace with an immediate pause).
typedef AgentPause = Future<void> Function(Duration d, CancelToken cancel);

Future<void> defaultAgentPause(Duration d, CancelToken cancel) async {
  final done = Completer<void>();
  final timer = Timer(d, () {
    if (!done.isCompleted) done.complete();
  });
  cancel.whenCancelled.then((_) {
    timer.cancel();
    if (!done.isCompleted) {
      done.completeError(const AgentRequestError('AGENT_TIMEOUT_NO_RETRY'));
    }
  });
  return done.future;
}

class AgentClient {
  AgentClient(
    this.member,
    this.transport, {
    this.pause = defaultAgentPause,
    DateTime Function()? clock,
  }) : now = clock ?? DateTime.now;
  final MemberAccess member;
  final RawTransport transport;
  final AgentPause pause;
  final DateTime Function() now;

  static const clientWindow = Duration(minutes: 12);

  /// Native apps send no Origin, which the server's allow-list rejects
  /// (403 ORIGIN_REJECTED) until the backend admits the app. Build with
  /// `--dart-define=AGENT_NATIVE_ORIGIN=true` once it does.
  static const nativeAllowed = bool.fromEnvironment('AGENT_NATIVE_ORIGIN');

  /// GET /api/agent/status — a configuration check only; never starts or
  /// retries a recommendation.
  Future<bool> available(CancelToken cancel, {bool? web}) async {
    if (cancel.isCancelled) return false;
    if (!(web ?? kIsWeb) && !nativeAllowed) return false;
    try {
      final res = await transport.send(
        'GET',
        '/agent/status',
        timeout: const Duration(seconds: 15),
        cancel: cancel,
      );
      final value = jsonDecode(utf8.decode(res.bytes));
      return !cancel.isCancelled &&
          res.ok &&
          value is Map &&
          value['success'] == true &&
          value['data'] is Map &&
          value['data']['enabled'] == true &&
          value['data']['configured'] == true;
    } catch (_) {
      return false;
    }
  }

  /// Submits [answers] once and follows the job. [cancel] aborts (the
  /// caller's 12-minute limit or closing); queued work is then cancelled
  /// best-effort.
  Future<AgentRecommendation> request({
    required QuestionnaireAnswers answers,
    required String operationId,
    required String userId,
    required CancelToken cancel,
    void Function(AgentProgress progress)? onProgress,
  }) async {
    // One reviewed answer snapshot for submission and every status read.
    final original = jsonDecode(jsonEncode(answers));
    final deadline = now().add(clientWindow);
    _PendingJob? job;
    var completed = false;

    Future<(RawResponse, Object?)> send(
      String path,
      Object body,
      Duration timeout,
    ) async {
      if (cancel.isCancelled) {
        throw const AgentRequestError('AGENT_TIMEOUT_NO_RETRY');
      }
      Map<String, String> headers;
      try {
        headers = await member.headers(userId);
      } catch (_) {
        throw const AgentRequestError('LOGIN_REQUIRED');
      }
      if (member.owner != userId) {
        throw const AgentRequestError('LOGIN_REQUIRED');
      }
      try {
        final res = await transport.send(
          'POST',
          path,
          headers: headers,
          body: body,
          timeout: timeout,
          cancel: cancel,
        );
        Object? value;
        try {
          value = jsonDecode(utf8.decode(res.bytes));
        } catch (_) {
          value = null;
        }
        if (member.owner != userId) {
          throw const AgentRequestError('LOGIN_REQUIRED');
        }
        if (cancel.isCancelled) {
          throw const AgentRequestError('AGENT_TIMEOUT_NO_RETRY');
        }
        return (res, value);
      } on TransportException catch (e) {
        if (e.failure != TransportFailure.network || cancel.isCancelled) {
          throw const AgentRequestError('AGENT_TIMEOUT_NO_RETRY');
        }
        rethrow;
      }
    }

    try {
      // Submit exactly once; later requests only read this job's status.
      var (res, value) = await send('/agent/recommend', {
        'answers': original,
        'operationId': operationId,
      }, const Duration(milliseconds: 117000));
      for (;;) {
        if (!res.ok) {
          final code = res.status == 401
              ? 'LOGIN_REQUIRED'
              : value is Map &&
                    value['code'] is String &&
                    agentErrorMessages.containsKey(value['code'])
              ? value['code'] as String
              : res.status == 429
              ? 'AGENT_BUSY'
              : res.status == 504
              ? 'AGENT_TIMEOUT_NO_RETRY'
              : res.status == 503 ||
                    (res.status == 403 &&
                        value is Map &&
                        value['code'] == 'ORIGIN_REJECTED')
              ? 'AGENT_UNAVAILABLE'
              : 'AGENT_UPSTREAM_UNAVAILABLE';
          final retry = res.header('retry-after') ?? '';
          final retryAfter = code == 'AGENT_BUSY'
              ? RegExp(r'^\d{1,10}$').hasMatch(retry)
                    ? int.parse(retry).clamp(1, 600)
                    : 15
              : null;
          throw AgentRequestError(code, retryAfter);
        }
        if (res.status != 202) {
          final result = parseAccepted(value);
          if (job != null && result.requestId != job.requestId) _invalid();
          completed = true;
          return result;
        }
        final next = _pending(value);
        final j = job;
        if (j != null &&
            (next.requestId != j.requestId ||
                next.jobToken != j.jobToken ||
                next.expiresAt != j.expiresAt ||
                (j.status == 'running' && next.status == 'queued'))) {
          _invalid();
        }
        if (next.expires.isAfter(deadline.add(const Duration(seconds: 30)))) {
          _invalid();
        }
        job = next;
        DateTime limit() =>
            deadline.isBefore(next.expires) ? deadline : next.expires;
        final remaining = limit().difference(now());
        if (remaining <= Duration.zero) {
          throw const AgentRequestError('AGENT_JOB_EXPIRED');
        }
        onProgress?.call(AgentProgress(next.status, next.position));
        await pause(
          remaining < const Duration(seconds: 2)
              ? remaining
              : const Duration(seconds: 2),
          cancel,
        );
        if (!now().isBefore(limit())) {
          throw const AgentRequestError('AGENT_JOB_EXPIRED');
        }
        (res, value) = await send('/agent/recommend/status', {
          'answers': original,
          'jobId': next.requestId,
          'jobToken': next.jobToken,
        }, const Duration(seconds: 15));
      }
    } on AgentRequestError {
      rethrow;
    } catch (_) {
      throw AgentRequestError(
        cancel.isCancelled
            ? 'AGENT_TIMEOUT_NO_RETRY'
            : 'AGENT_UPSTREAM_UNAVAILABLE',
      );
    } finally {
      final saved = job;
      if (saved != null && !completed && member.owner == userId) {
        // Best effort, queued work only; never a new submission.
        unawaited(_cancelJob(userId, saved));
      }
    }
  }

  Future<void> _cancelJob(String userId, _PendingJob job) async {
    try {
      final headers = await member.headers(userId);
      if (member.owner != userId) return;
      await transport.send(
        'POST',
        '/agent/recommend/cancel',
        headers: headers,
        body: {'jobId': job.requestId, 'jobToken': job.jobToken},
        timeout: const Duration(seconds: 5),
      );
    } catch (_) {
      // A lost cancellation never triggers a new submission.
    }
  }
}
