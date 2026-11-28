/// 검토한 설문 조건 (client/features/course/QuestionnaireSummary.tsx) — the
/// reviewed questionnaire answers kept in memory for this run, shown on the
/// course builder below its summary line. Nothing when the session is
/// empty.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../i18n/i18n.dart';
import '../../../models/json.dart';
import '../../../stores/questionnaire_session.dart';
import '../../../theme/breakpoints.dart';
import '../../../theme/tokens.dart';
import '../../../ui/buttons.dart';
import '../logic/trip_questionnaire.dart';
import 'parts.dart';

/// The session's JSON answers (written by ThemeQuiz) as typed answers.
QuestionnaireAnswers sessionAnswers(QuestionnaireSession s) => {
  for (final e in s.answers.entries)
    if (e.value is List)
      e.key: [for (final x in e.value as List) '$x']
    else if (e.value != null)
      e.key: '${e.value}',
};

/// The session's JSON context (QuestionnaireContext.toJson()).
QuestionnaireContext sessionContext(JsonMap json) => QuestionnaireContext(
  stage: json['stage'] is String ? json['stage'] as String : null,
  candidateCount: json['candidateCount'] is num
      ? (json['candidateCount'] as num).toInt()
      : null,
  hasPopularity: json['hasPopularity'] is bool
      ? json['hasPopularity'] as bool
      : null,
  similarCandidates: json['similarCandidates'] is bool
      ? json['similarCandidates'] as bool
      : null,
);

class QuestionnaireSummaryPanel extends ConsumerWidget {
  const QuestionnaireSummaryPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final holder = ref.watch(questionnaireSessionProvider);
    final session = holder.value;
    if (session == null) return const SizedBox.shrink();
    final Translate t = context.translator.call;
    final k = context.tokens;
    final answers = sessionAnswers(session);
    final groups = summary(answers, sessionContext(session.context));
    final pending = requiredConditionTexts(answers);
    final wide = context.screen.sm;
    final caption = QText2.caption(k);
    return Semantics(
      container: true,
      label: t('검토한 설문 조건'),
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: wide ? 20 : 16, vertical: 12),
        decoration: BoxDecoration(
          color: k.fillWeak,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: k.line),
        ),
        child: Disclosure(
          summary: t('검토한 설문 조건'),
          summaryStyle: QText2.label(k, w: FontWeight.w700),
          boxed: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),
                Text(
                  t('설문 조건을 참고해 장소와 일정을 확인해 주세요. 이 요약은 새로고침하면 지워져요.'),
                  style: caption,
                ),
                if (pending.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: k.warningWeak,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          t('먼저 확인할 필수 조건'),
                          style: QText2.label(
                            k,
                            w: FontWeight.w600,
                            c: k.warning,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Bullets(
                          [for (final c in pending) translateQText(t, c)],
                          style: caption.copyWith(color: k.fg),
                          gap: 4,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          t('직접 담은 장소도 이 조건을 충족하는지 별도로 확인해야 해요.'),
                          style: caption,
                        ),
                      ],
                    ),
                  ),
                ],
                for (final g in groups) ...[
                  const SizedBox(height: 16),
                  Semantics(
                    header: true,
                    child: Text(
                      '${g.id} · ${t(g.title)}',
                      style: QText2.label(k, w: FontWeight.w600),
                    ),
                  ),
                  for (final item in g.items) ...[
                    const SizedBox(height: 8),
                    Text(t(item.label), style: caption),
                    const SizedBox(height: 2),
                    // Typed answers are shown as written; only the chosen
                    // options are translated (never sent to machine
                    // translation).
                    Text(
                      summaryValue(t, item),
                      style: caption.copyWith(color: k.fg),
                    ),
                  ],
                ],
                const SizedBox(height: 16),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OreumButton(
                    variant: ButtonVariant.ghost,
                    size: ButtonSize.sm,
                    onPressed: holder.clear,
                    child: Text(t('설문 요약 지우기')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
