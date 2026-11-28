/// 판정 결과 (client/features/rules/ResultView.tsx) — 결과 카드 · 근거 · 달라지는
/// 경우 · 증빙 · 허가 절차 · 벌칙 · 아직 확인할 것 · 함께 볼 규제 · 정보 기준일.
/// Item ids (R1-다 · P3 …) are never shown.
library;

import 'package:flutter/material.dart';

import '../../../i18n/i18n.dart' hide m2, won;
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/common.dart' show openLink;
import '../../../ui/containers.dart';
import '../engine/format.dart';
import '../engine/verdict.dart';
import 'parts.dart';

class ResultView extends StatelessWidget {
  const ResultView({super.key, required this.result, this.onOpenCard});
  final CheckResult result;
  final ValueChanged<String>? onOpenCard;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final r = result;
    final fin = r.finalVerdict;
    final pre = r.preliminary;
    final differs = pre.value != fin.value;
    final asOfDate = r.asOf.sourceRetrievedAt ?? r.asOf.cardExtractedAt ?? '—';
    final korean = context.appLocale == AppLocale.ko;
    final caption = OreumType.caption.copyWith(color: k.fgSubtle);

    final children = <Widget>[
      OreumCard.compact(
        key: const ValueKey('rules-final'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  context.t('결과'),
                  style: OreumType.caption
                      .weight(FontWeight.w600)
                      .copyWith(color: k.fgMuted),
                ),
                TextLinkButton(
                  small: true,
                  onTap: onOpenCard == null
                      ? null
                      : () => onOpenCard!(r.card.cardId),
                  child: Original(r.card.title, pair: true),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  VerdictPill(fin.value, size: VerdictSize.lg),
                  if (differs)
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          context.t('규정대로라면'),
                          style: OreumType.label.copyWith(color: k.fgMuted),
                        ),
                        VerdictPill(pre.value),
                        if (pre.referenceOnly)
                          Text(context.t('(기간 밖이라 참고만)'), style: caption),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            for (final m in pre.summary)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  msgText(context, m),
                  style: OreumType.body.copyWith(color: k.fg, height: 1.625),
                ),
              ),
            if (pre.value != V.check)
              Text(context.t(verdictInfo[pre.value]!.meaning), style: caption),
            if (r.premise != null) ...[
              const SizedBox(height: 12),
              NoteBox(
                key: const ValueKey('rules-premise'),
                color: k.warningWeak,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${context.t('전제')}: ',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      TextSpan(text: msgText(context, r.premise!)),
                    ],
                  ),
                  style: OreumType.label.copyWith(color: k.fg),
                ),
              ),
            ],
            if (fin.reasons.isNotEmpty) ...[
              const SizedBox(height: 16),
              NoteBox(
                key: const ValueKey('rules-reasons'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      context.t('확정하지 않은 이유'),
                      style: OreumType.caption
                          .weight(FontWeight.w600)
                          .copyWith(color: k.fg),
                    ),
                    for (final reason in fin.reasons)
                      Padding(
                        key: ValueKey('reason-${reason.code.id}'),
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              margin: const EdgeInsets.only(top: 8, right: 8),
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: k.fgSubtle,
                                shape: BoxShape.circle,
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    msgText(context, reason.message),
                                    style: OreumType.label.copyWith(
                                      color: k.fgMuted,
                                    ),
                                  ),
                                  if (reason.detail != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Text.rich(
                                        TextSpan(
                                          children: [
                                            TextSpan(
                                              text:
                                                  '${msgText(context, reason.detail!.label)}: ',
                                            ),
                                            ...originalSpans(
                                              context,
                                              reason.detail!.original,
                                            ),
                                          ],
                                        ),
                                        style: caption,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      if (r.citations.isNotEmpty)
        RulesPanel(
          title: '근거',
          children: [Citations(list: r.citations)],
        ),
      if (r.alternatives.isNotEmpty)
        RulesPanel(
          title: '이렇게 하면 달라져요',
          children: [
            BulletList(
              items: [
                for (final a in r.alternatives) Text(msgText(context, a.text)),
              ],
            ),
          ],
        ),
      if (r.proof != null)
        RulesPanel(
          title: '준비할 증빙',
          children: [
            Original(r.proof!.summary, block: true),
            if (r.proof!.quote != null)
              Original('“${r.proof!.quote}”', pair: true, style: caption),
          ],
        ),
      if (r.procedure != null)
        RulesPanel(
          title: '허가 절차',
          children: [
            if (r.procedure!.authority != null)
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '${context.t('허가권자')}: '),
                    ...originalSpans(context, r.procedure!.authority!),
                  ],
                ),
              ),
            for (var i = 0; i < r.procedure!.steps.length; i++)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 24,
                    child: Text(
                      '${i + 1}',
                      textAlign: TextAlign.center,
                      style: OreumType.bodyLg
                          .weight(FontWeight.w700)
                          .copyWith(color: k.textPrimary),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text:
                                '${msgText(context, r.procedure!.steps[i].label)} ',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: k.fg,
                            ),
                          ),
                          ...originalSpans(
                            context,
                            r.procedure!.steps[i].summary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            Text.rich(
              TextSpan(
                children: [
                  ...originalSpans(context, r.procedure!.document, pair: true),
                  if (r.procedure!.locator != null) ...[
                    const TextSpan(text: ' · '),
                    ...originalSpans(context, r.procedure!.locator!),
                  ],
                ],
              ),
              style: caption,
            ),
          ],
        ),
      if (r.penalties.isNotEmpty)
        RulesPanel(
          title: '위반하면',
          children: [
            for (final p in r.penalties) _PenaltyLine(p: p, korean: korean),
          ],
        ),
      if (r.openQuestions.isNotEmpty)
        RulesPanel(
          title: '아직 확인할 것',
          children: [
            BulletList(items: [for (final q in r.openQuestions) Original(q)]),
          ],
        ),
      if (r.related.isNotEmpty)
        RulesPanel(
          title: '함께 볼 규제',
          note: '이 화면에서는 판정하지 않아요',
          children: [
            for (final rel in r.related)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (rel.cardId != null)
                    TextLinkButton(
                      minHeight: 32,
                      onTap: onOpenCard == null
                          ? null
                          : () => onOpenCard!(rel.cardId!),
                      child: Original(rel.name, pair: true),
                    )
                  else
                    Original(
                      rel.name,
                      pair: true,
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: k.fg,
                      ),
                    ),
                  Text.rich(
                    TextSpan(
                      children: [
                        if (rel.note is OriginalNote)
                          ...originalSpans(
                            context,
                            (rel.note as OriginalNote).original,
                          )
                        else
                          TextSpan(text: msgOr(context, rel.note)),
                        TextSpan(text: ' · ${msgOr(context, rel.status)}'),
                      ],
                    ),
                    style: caption,
                  ),
                ],
              ),
          ],
        ),
      if (r.notes.isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final n in r.notes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        const TextSpan(text: '※ '),
                        if (n is OriginalNote) ...[
                          ...originalSpans(context, n.original),
                          if (n.locator != null) ...[
                            const TextSpan(text: ' ('),
                            ...originalSpans(context, n.locator!),
                            const TextSpan(text: ')'),
                          ],
                        ] else
                          TextSpan(text: msgOr(context, n)),
                      ],
                    ),
                    style: OreumType.label.copyWith(color: k.fgMuted),
                  ),
                ),
            ],
          ),
        ),
      NoteBox(
        key: const ValueKey('rules-as-of'),
        radius: 16,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: DefaultTextStyle.merge(
          style: OreumType.caption.copyWith(color: k.fgMuted),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                [
                  context.t('정보 기준일 {date}', {'date': asOfDate}),
                  if (r.asOf.sourcePublished != null)
                    context.t('원문 게재 {date}', {'date': r.asOf.sourcePublished}),
                  msgOr(context, labelMsg(gradeLabel, r.card.evidenceGrade)),
                ].join(' · '),
              ),
              const SizedBox(height: 4),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: msgText(context, r.disclaimer)),
                    if (r.card.issuer != null) ...[
                      TextSpan(text: ' (${context.t('발행')}: '),
                      ...originalSpans(context, r.card.issuer!, pair: true),
                      const TextSpan(text: ')'),
                    ],
                  ],
                ),
              ),
              if (r.card.url != null)
                TextLinkButton(
                  minHeight: 32,
                  small: true,
                  onTap: () => openLink(context, r.card.url!),
                  trailingIcon: 'external-link',
                  child: Text(context.t('원문 출처 열기')),
                ),
            ],
          ),
        ),
      ),
    ];
    return Semantics(
      container: true,
      label: context.t('판정 결과'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 16),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _PenaltyLine extends StatelessWidget {
  const _PenaltyLine({required this.p, required this.korean});
  final PenaltyView p;
  final bool korean;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final bold = TextStyle(fontWeight: FontWeight.w600, color: k.fg);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            style: bold,
            children: p.summary != null
                ? originalSpans(context, p.summary!)
                : [
                    ...originalSpans(context, p.type),
                    if (p.amount != null)
                      TextSpan(text: ' ${won(p.amount!, korean)}'),
                    if (p.amountMax != null)
                      TextSpan(
                        text:
                            ' ${context.t('{amount} 이하', {'amount': won(p.amountMax!, korean)})}',
                      ),
                  ],
          ),
        ),
        const SizedBox(height: 4),
        Original(p.violation),
        if (p.ranges.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: BulletList(
              spacing: 2,
              items: [
                for (final r in p.ranges)
                  Text.rich(
                    TextSpan(
                      children: [
                        ...originalSpans(context, r.vehicle),
                        TextSpan(
                          text:
                              ': ${won(r.min, korean)} ~ ${won(r.max, korean)}',
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 4),
        Text.rich(
          TextSpan(
            children: [
              if (p.basis != null) ...[
                ...originalSpans(context, p.basis!, pair: true),
                const TextSpan(text: ' · '),
              ],
              ...originalSpans(context, p.document, pair: true),
              if (p.locator != null) ...[
                const TextSpan(text: ' · '),
                ...originalSpans(context, p.locator!),
              ],
            ],
          ),
          style: OreumType.caption.copyWith(color: k.fgSubtle),
        ),
      ],
    );
  }
}
