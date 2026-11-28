import 'package:flutter/material.dart';

import '../../../i18n/locale_controller.dart';
import '../../../models/categories.dart';
import '../../../models/course_place.dart';
import '../../../theme/tokens.dart';
import '../../../ui/containers.dart';
import '../../../ui/icons/oreum_icons.dart';
import '../data/agent_recommendation.dart';
import '../logic/agent_place_reasons.dart';
import 'parts.dart';

const agentActionLabels = {
  'recommend': 'AI가 제안한 등록 장소 후보예요.',
  'cannot_confirm': '장소 후보를 찾았지만, 필수 조건은 확인이 필요해요.',
  'ask_clarification': '여행 조건을 더 확인해야 해요. 응답을 검토해 주세요.',
  'impossible': '현재 조건으로 제안할 수 있는 장소를 찾지 못했어요.',
};

/// AgentResultSummary.tsx — one rendering for a live AI result and a stored
/// history record.
class AgentResultSummary extends StatelessWidget {
  const AgentResultSummary({
    super.key,
    required this.response,
    required this.metadata,
    required this.places,
    required this.notes,
    required this.omittedCount,
    this.missingCount = 0,
  });
  final AgentAnswer response;
  final AgentMetadata metadata;
  final List<CoursePlace> places;

  /// Index-aligned with [places]; empty when the answers are unknown.
  final List<PlaceSurveyNote> notes;
  final int omittedCount;
  final int missingCount;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final warn = QText2.label(k, c: k.warning);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          t(agentActionLabels[response.action]!),
          style: QText2.label(k, w: FontWeight.w600),
        ),
        if (omittedCount > 0)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              t('음식점 제외 조건에 따라 {count}곳을 제외했어요. 남은 장소는 탐색 후보로만 보여드려요.', {
                'count': omittedCount,
              }),
              style: warn,
            ),
          ),
        if (missingCount > 0)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              t('지금 장소 목록에서 찾을 수 없는 {count}곳은 표시하지 않았어요.', {
                'count': missingCount,
              }),
              style: warn,
            ),
          ),
        if (response.noticeTopics.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Bullets([
              for (final topic in response.noticeTopics)
                t(agentNoticeLabels[topic]!),
            ], style: warn),
          ),
        if (metadata.unsupportedConditions.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: k.fill,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  t('아직 검증할 수 없는 여행 조건'),
                  style: QText2.label(k, w: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                // Server text, shown as is.
                Bullets(
                  metadata.unsupportedConditions,
                  style: QText2.caption(k),
                  gap: 4,
                ),
              ],
            ),
          ),
        if (metadata.notices.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Bullets(metadata.notices, style: QText2.caption(k), gap: 4),
          ),
        if (places.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              t(
                notes.length == places.length
                    ? '장소마다 내 설문 답변과 맞는 점을 함께 보여드려요. AI가 고른 이유를 옮긴 것은 아니며, 영업·시설·비용 조건을 확인한 결과도 아니에요.'
                    : '이전 설문 버전으로 받은 기록이라 설문과 맞는 점은 표시하지 않아요.',
              ),
              style: QText2.caption(k),
            ),
          ),
          const SizedBox(height: 12),
          ListCard(
            children: [
              for (final (i, p) in places.indexed)
                ListRow(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t(p.name),
                            style: QText2.label(k, w: FontWeight.w600),
                          ),
                          Text(
                            t(catOf[p.cat]!.label),
                            style: QText2.caption(k, c: k.fgSubtle),
                          ),
                          if (i < notes.length) SurveyNote(note: notes[i]),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// One survey-match line plus neutral catalogue facts.
class SurveyNote extends StatelessWidget {
  const SurveyNote({super.key, required this.note});
  final PlaceSurveyNote note;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final match = note.match;
    final text = match == null
        ? t('설문과 직접 맞는 항목은 없어요')
        : match.questionId == 'Q07'
        ? t('관심 테마 {rank}순위 ‘{label}’${withParticle(match.label)} 맞아요', {
            'rank': match.rank,
            'label': t(match.label),
          })
        : t('포함하고 싶은 경험 ‘{label}’${withParticle(match.label)} 맞아요', {
            'label': t(match.label),
          });
    final facts = [
      for (final b in note.badges) t(badgeLabel[b]!),
      if (note.popRank != null) t('인기 {n}위', {'n': note.popRank}),
      if (match == null && zoneNames[note.zone] != null)
        t(zoneNames[note.zone]!),
    ];
    final color = match != null ? k.textPrimary : k.fgMuted;
    return Padding(
      key: ValueKey(
        'survey-match-${match == null ? 'none' : '${match.questionId}:${match.value}'}',
      ),
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2, right: 4),
                child: OreumIcon('sparkles', size: 14, color: color),
              ),
              Expanded(
                child: Text(text, style: QText2.caption(k, c: color)),
              ),
            ],
          ),
          if (facts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 18, top: 2),
              child: Text(
                facts.join(' · '),
                style: QText2.caption(k, c: k.fgSubtle),
              ),
            ),
        ],
      ),
    );
  }
}
