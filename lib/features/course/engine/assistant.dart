/// 💬 여행 비서 (client/features/course/Assistant.tsx) — POST /api/assistant
/// models and how an accepted suggestion changes the course.
library;

import '../../../models/ai_limit.dart';
import '../../../models/course_draft.dart';
import '../../../models/json.dart';

enum AssistantActionType { none, replace, add, remove }

class AssistantAction {
  const AssistantAction(
    this.type,
    this.placeIds, {
    this.startDate,
    this.endDate,
  });
  final AssistantActionType type;
  final List<String> placeIds;
  final String? startDate;
  final String? endDate;
  factory AssistantAction.fromJson(Object? json) {
    final m = asMap(json);
    return AssistantAction(
      enumByName(AssistantActionType.values, m['type']) ??
          AssistantActionType.none,
      asStrings(m['placeIds']),
      startDate: asStringOrNull(m['startDate']),
      endDate: asStringOrNull(m['endDate']),
    );
  }
}

class AssistantPlace {
  const AssistantPlace(this.id, this.name, this.reason);
  final String id, name, reason;
}

class AssistantReply {
  const AssistantReply({
    required this.reply,
    required this.action,
    this.places = const [],
    this.engine = 'none',
    this.level,
    this.fallback,
    this.limit,
  });
  final String reply;
  final AssistantAction action;
  final List<AssistantPlace> places;

  /// 'openai' | 'gemini' | 'keyword' | 'none'.
  final String engine;

  /// 'light' | 'standard' | 'deep'.
  final String? level;

  /// 'unavailable' | 'limit' | 'error'.
  final String? fallback;

  /// fallback 이 limit 일 때 어느 한도인지 (없으면 service).
  final AiLimitKind? limit;

  factory AssistantReply.fromJson(Object? json) {
    final m = asMap(json);
    return AssistantReply(
      reply: asString(m['reply']),
      action: AssistantAction.fromJson(m['action']),
      places: [
        for (final p in asMaps(m['places']))
          AssistantPlace(
            asString(p['id']),
            asString(p['name']),
            asString(p['reason']),
          ),
      ],
      engine: asString(m['engine'], 'none'),
      level: asStringOrNull(m['level']),
      fallback: asStringOrNull(m['fallback']),
      limit: aiLimitKindOf(m['limit']),
    );
  }
}

/// A chat turn (kept across tab switches for this run).
class AssistantTurn {
  AssistantTurn.user(this.text) : role = 'user', reply = null, error = false;
  AssistantTurn.assistant(this.text, {this.reply, this.error = false})
    : role = 'assistant';
  final String role;
  final String text;
  final AssistantReply? reply;
  final bool error;
  bool applied = false;
}

/// FALLBACK_TEXT.
const assistantFallbackText = {
  'unavailable': 'AI 비서를 지금 쓸 수 없어요. 관련 있어 보이는 장소만 보여 드려요.',
  'limit': '오늘 AI 비서 사용 한도에 닿았어요. 관련 있어 보이는 장소만 보여 드려요.',
  'error': 'AI 비서가 잠시 답하지 못했어요. 관련 있어 보이는 장소만 보여 드려요.',
};

/// fallbackText — 한 사람의 1분 · 하루 한도에 걸렸으면 그 안내(언제 다시
/// 되는지)를, 아니면 까닭별 안내를. Only for a reply with a fallback.
String assistantFallbackMessage(AssistantReply r, String Function(String) t) {
  final notice = aiPersonalLimitNotice(r.fallback, r.limit);
  if (notice != null) return '${t(notice)} ${t('관련 있어 보이는 장소만 보여 드려요.')}';
  return t(
    assistantFallbackText[r.fallback] ?? assistantFallbackText['error']!,
  );
}

/// EXAMPLE_GROUPS.
const assistantExamples = [
  (
    key: 'plan',
    title: '코스 짜기',
    items: [
      '다음 주말 1박 2일, 부모님과 걷기 편한 동쪽 바다 코스',
      '아이와 3박 4일, 비 오는 날은 실내로 돌릴 수 있게',
      '혼자 떠나는 당일치기 — 오름 하나, 바다 보이는 카페 하나',
    ],
  ),
  (
    key: 'theme',
    title: '테마로 떠나기',
    items: [
      '「폭싹 속았수다」 촬영지를 따라가는 하루',
      '휠체어·유모차로 다니기 편한 무장애 여행지 위주로',
      '유네스코 세계자연유산 중심 2일 코스',
    ],
  ),
  (
    key: 'edit',
    title: '코스 다듬기',
    items: [
      '혼잡 예상인 곳은 덜 붐비는 곳으로 바꿔 줘',
      '비 소식 있는 날은 실내 일정으로 바꿔 줘',
      '점심으로 흑돼지나 고기국수 맛집 하나 넣어 줘',
      '이동이 긴 곳은 빼고 가까운 곳으로 채워 줘',
    ],
  ),
];

/// A replace over a non-empty course asks first.
bool assistantNeedsConfirm(CourseDraft d, AssistantAction a) =>
    a.type == AssistantActionType.replace && d.placeIds.isNotEmpty;

/// The draft after applying [a] (store.replace + date patch / add / remove).
CourseDraft applyAssistantAction(CourseDraft d, AssistantAction a) {
  switch (a.type) {
    case AssistantActionType.none:
      return d;
    case AssistantActionType.replace:
      var next = d.copyWith(
        placeIds: {...a.placeIds}.toList(),
        stayOv: const {},
        planId: null,
      );
      if (a.startDate != null) {
        next = next.copyWith(
          startDate: a.startDate,
          endDate: a.endDate ?? a.startDate,
        );
      }
      return next;
    case AssistantActionType.add:
      final ids = [...d.placeIds];
      for (final id in a.placeIds) {
        if (!ids.contains(id)) ids.add(id);
      }
      return d.copyWith(placeIds: ids);
    case AssistantActionType.remove:
      final drop = a.placeIds.toSet();
      final ov = {...d.stayOv}..removeWhere((k, _) => drop.contains(k));
      return d.copyWith(
        placeIds: d.placeIds.where((x) => !drop.contains(x)).toList(),
        stayOv: ov,
      );
  }
}
