/// 내 진행 현황 (challenge/MyProgress.tsx) — 이름을 넣으면 달성 단계 · 최고
/// 고도 · 받은 배지.
library;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/containers.dart';
import '../../ui/feedback.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/inputs.dart';
import 'ch_ui.dart';
import 'models.dart';
import 'nickname.dart';
import 'peaks.dart';

String thousands(num n) => NumberFormat.decimalPattern('en_US').format(n);

/// The 이름 field (maxLength 20 UTF-16 units).
class NickField extends StatelessWidget {
  const NickField({
    super.key,
    required this.controller,
    required this.onChanged,
  });
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => OreumInput(
    label: context.t('이름'),
    controller: controller,
    onChanged: onChanged,
    hint: context.t('기록에 남을 이름'),
    inputFormatters: const [Utf16LengthFormatter()],
  );
}

class MyProgress extends StatelessWidget {
  const MyProgress({
    super.key,
    required this.controller,
    required this.nickname,
    required this.onNickname,
    required this.me,
    required this.loading,
  });
  final TextEditingController controller;
  final String nickname;
  final ValueChanged<String> onNickname;
  final HallEntry? me;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final tr = context.translator;
    final w = MediaQuery.sizeOf(context).width;
    final sm = w >= 640;
    final nick = challengeNick(nickname);
    final stages = me?.stages ?? const <String, HallRec>{};
    final done = peaks.where((p) => stages.containsKey(p.id)).toList();
    final trails = me?.trails ?? const <String, HallRec>{};
    final badges = [
      for (final p in done) (p.id, stages[p.id]!, peakName(p, tr.fn)),
      for (final e in trails.entries)
        (e.key, e.value, translatePublicText(tr.fn, e.value.courseName)),
    ];

    final head = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(context.t('내 진행 현황'), style: UiText.sectionTitle(k)),
        ),
        const SizedBox(height: 4),
        Text(
          context.t('이름을 넣으면 아래 인증이 이 이름으로 기록되고, 달성 단계와 배지가 여기에 쌓입니다.'),
          style: UiText.desc(k),
        ),
      ],
    );
    final field = NickField(controller: controller, onChanged: onNickname);

    Widget body;
    if (nick.isEmpty) {
      body = Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: k.fillWeak,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: k.line),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: OreumIcon('user', size: 16, color: k.fgSubtle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                context.t('이름을 입력하면 내 진행 현황이 보입니다.'),
                style: OreumType.label.copyWith(color: k.fgMuted),
              ),
            ),
          ],
        ),
      );
    } else if (loading && me == null) {
      body = Row(
        children: [
          const Spinner(),
          const SizedBox(width: 6),
          Text(
            context.t('불러오는 중…'),
            style: OreumType.label.copyWith(color: k.fgSubtle),
          ),
        ],
      );
    } else {
      final stageRows = [
        for (var i = 0; i < peaks.length; i++)
          _StageCell(index: i, rec: stages[peaks[i].id], wide: sm),
      ];
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LineGrid(
            cols: sm ? 4 : 2,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ChStat(
                    label: context.t('달성 단계'),
                    value: '${done.length}/5',
                    sub: me?.completed == true ? context.t('모두 달성') : null,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: ProgressBar(done.length / 5),
                  ),
                ],
              ),
              ChStat(
                label: context.t('최고 고도'),
                value: (me?.maxElev ?? 0) > 0
                    ? '${thousands(me!.maxElev)}m'
                    : '—',
              ),
              ChStat(
                label: context.t('받은 배지'),
                value: context.t('{n}개', {'n': badges.length}),
                sub: trails.isNotEmpty
                    ? context.t('기타 탐방로 {n}', {'n': trails.length})
                    : null,
              ),
              ChStat(
                label: context.t('안전 하산'),
                value: context.t('{n}회', {'n': me?.safety ?? 0}),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (sm)
            Container(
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
                    for (var i = 0; i < stageRows.length; i++) ...[
                      if (i > 0)
                        VerticalDivider(width: 1, thickness: 1, color: k.line),
                      Expanded(child: stageRows[i]),
                    ],
                  ],
                ),
              ),
            )
          else
            ListCard(children: stageRows),
          const SizedBox(height: 12),
          if (badges.isNotEmpty)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final b in badges)
                  OreumTag(
                    '${b.$2.icon} ${b.$3} ${context.t(tierNames[b.$2.tier] ?? b.$2.tier)}',
                  ),
              ],
            )
          else
            Text(
              context.t('아직 받은 배지가 없습니다. 아래에서 첫 단계를 인증해 보세요.'),
              style: OreumType.caption.copyWith(color: k.fgMuted),
            ),
          if (me?.completed == true)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                children: [
                  OreumIcon('trophy', size: 20, color: k.success),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.t('다섯 단계를 모두 달성했습니다. 명예의 전당에 올랐습니다.'),
                      style: OreumType.label
                          .weight(FontWeight.w600)
                          .copyWith(color: k.success),
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    }

    return Semantics(
      container: true,
      label: context.t('내 진행 현황'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sm)
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: head),
                const SizedBox(width: 24),
                SizedBox(width: 256, child: field),
              ],
            )
          else ...[
            head,
            const SizedBox(height: 12),
            field,
          ],
          const SizedBox(height: 16),
          body,
        ],
      ),
    );
  }
}

class _StageCell extends StatelessWidget {
  const _StageCell({
    required this.index,
    required this.rec,
    required this.wide,
  });
  final int index;
  final HallRec? rec;
  final bool wide;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final p = peaks[index];
    final got = rec;
    final circle = Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: got != null ? k.success : k.fill,
        shape: BoxShape.circle,
      ),
      child: got != null
          ? OreumIcon('check', size: 16, color: k.surface, strokeWidth: 2.6)
          : Text(
              '${index + 1}',
              style: OreumType.caption
                  .weight(FontWeight.w700)
                  .copyWith(color: k.fgSubtle, fontFeatures: tabular),
            ),
    );
    final status = got != null
        ? '${got.icon} ${context.t(tierNames[got.tier] ?? got.tier)}'
              '${got.elapsedMin != null ? ' · ${context.t('{n}분', {'n': got.elapsedMin})}' : ' · ${context.t('정상석')}'}'
        : context.t('아직');
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${context.t('{n}단계', {'n': index + 1})} · ${p.peak}',
          style: UiText.kicker(k),
        ),
        const SizedBox(height: 2),
        Text(
          '${context.t(p.place)} (${p.elev})',
          style: OreumType.label
              .weight(FontWeight.w600)
              .copyWith(color: k.fg, height: 1.375),
        ),
        const SizedBox(height: 2),
        Text(
          status,
          style: OreumType.caption
              .weight(got != null ? FontWeight.w500 : FontWeight.w400)
              .copyWith(color: got != null ? k.success : k.fgSubtle),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: wide
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [circle, const SizedBox(height: 4), text],
            )
          : Row(
              children: [
                circle,
                const SizedBox(width: 12),
                Expanded(child: text),
              ],
            ),
    );
  }
}
