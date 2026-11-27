/// 챌린지 화면 머리말 (challenge/ChallengeIntro.tsx) — 무엇을 하나요 · 왜
/// 인증하나요 · 보상 (meta.tiers), and 참여 방법 3단계.
library;

import 'package:flutter/material.dart';

import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/containers.dart';
import 'ch_ui.dart';
import 'models.dart';
import 'peaks.dart';

String tierRule(Translate t, double? f) {
  if (f == null) return t('제한 시간을 넘겨도 완주 인정');
  if (f == 1) return t('기준 시간 이내');
  return t('기준 시간의 {p}% 이내', {'p': (f * 100).round()});
}

class ChallengeIntro extends StatelessWidget {
  const ChallengeIntro({super.key, required this.meta});
  final ChallengeMeta? meta;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final tr = context.translator;
    final body = OreumType.label.copyWith(color: k.fgMuted, height: 1.625);
    final tiers = meta?.tiers ?? const <TierInfo>[];
    final cells = <Widget>[
      _Cell(
        title: context.t('무엇을 하나요'),
        children: [
          Text(context.t('해발 0m에서 1,947m까지 다섯 단계를 하나씩 올라 인증합니다.'), style: body),
          const SizedBox(height: 12),
          for (var i = 0; i < peaks.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 16,
                    child: Text(
                      '${i + 1}',
                      textAlign: TextAlign.center,
                      style: OreumType.label
                          .weight(FontWeight.w700)
                          .copyWith(
                            color: k.textPrimary,
                            fontFeatures: tabular,
                          ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      peakName(peaks[i], tr.fn),
                      style: OreumType.label.copyWith(color: k.fg),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      _Cell(
        title: context.t('왜 인증하나요'),
        children: [
          Text(
            context.t(
              '출발점과 도착점에서 GPS 위치와 현장 사진으로 직접 올랐음을 확인합니다. 인증한 구간은 배지로 남고, 내 진행 현황에 쌓입니다.',
            ),
            style: body,
          ),
        ],
      ),
      _Cell(
        title: context.t('보상'),
        children: [
          if (tiers.isEmpty)
            Text(context.t('불러오는 중…'), style: body)
          else
            for (var i = 0; i < tiers.length; i++)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 12 : 10),
                child: Row(
                  children: [
                    IconCircle(emoji: tiers[i].icon),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.t(tiers[i].label),
                            style: OreumType.label
                                .weight(FontWeight.w600)
                                .copyWith(color: k.fg),
                          ),
                          Text(
                            tierRule(tr.fn, tiers[i].f),
                            style: OreumType.caption.copyWith(
                              color: k.fgSubtle,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          const SizedBox(height: 12),
          Text(
            context.t('다섯 단계를 모두 채우면 명예의 전당에 오릅니다.'),
            style: OreumType.caption.copyWith(color: k.fgMuted),
          ),
        ],
      ),
    ];
    final lg = MediaQuery.sizeOf(context).width >= 1024;
    if (!lg) return ListCard(children: cells);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < cells.length; i++) ...[
              if (i > 0) VerticalDivider(width: 1, thickness: 1, color: k.line),
              Expanded(child: cells[i]),
            ],
          ],
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: UiText.cardTitle(context.tokens)),
        ),
        const SizedBox(height: 4),
        ...children,
      ],
    ),
  );
}

const _steps = [
  ('단계 고르기', '올레부터 백록담까지, 도전할 단계를 골라요.'),
  ('일정 받기', '고른 단계가 여행 일정 안에 나눠 들어가요.'),
  ('현장 인증·배지 받기', '현장에서 위치와 사진으로 인증하면 배지가 쌓여요.'),
];

/// 참여 방법 3단계.
class ChallengeSteps extends StatelessWidget {
  const ChallengeSteps({super.key});
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(context.t('참여 방법 3단계'), style: UiText.cardTitle(k)),
        ),
        const SizedBox(height: 12),
        ListCard(
          children: [
            for (var i = 0; i < _steps.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Rank(i + 1),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.t(_steps[i].$1),
                            style: OreumType.body
                                .weight(FontWeight.w600)
                                .copyWith(color: k.fg),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            context.t(_steps[i].$2),
                            style: OreumType.caption.copyWith(color: k.fgMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}
