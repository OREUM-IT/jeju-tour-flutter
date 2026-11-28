/// 명예의 전당 (challenge/HallOfFame.tsx). The web shows a fixed sample of
/// five people (no API); the app does the same. Build with
/// `--dart-define=CHALLENGE_LIVE_HALL=true` to rank the live
/// GET /api/challenge/hall instead, with the same ranking.
library;

import 'package:flutter/material.dart';

import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/containers.dart';
import 'ch_ui.dart';
import 'models.dart';
import 'my_progress.dart' show thousands;
import 'peaks.dart';

const liveHall = bool.fromEnvironment('CHALLENGE_LIVE_HALL');

Map<String, Object?> _rec(String tier, String courseName, int? elapsedMin) => {
  'tier': tier,
  'icon': '',
  'courseName': courseName,
  'elapsedMin': elapsedMin,
  'demo': true,
  'date': '2026-10-12',
};

Map<String, Object?> _person(
  String nickname,
  bool completed,
  int stageCount,
  int maxElev,
  Map<String, Object?> stages,
) => {
  'nickname': nickname,
  'demo': true,
  'completed': completed,
  'stageCount': stageCount,
  'maxElev': maxElev,
  'safety': 0,
  'trails': <String, Object?>{},
  'firstAt': null,
  'lastAt': null,
  'stages': stages,
};

/// SAMPLE — the web's capture rows.
final hallSample = <HallEntry>[
  HallEntry(
    _person('한라지기', true, 5, 1947, {
      'zero': _rec('gold', '제주올레 7코스', 68),
      'p600': _rec('gold', '한라산둘레길 사려니숲길', 131),
      'p1100': _rec('gold', '어승생악', 42),
      'p1700': _rec('gold', '영실 탐방로', 98),
      'p1947': _rec('gold', '성판악 탐방로', 312),
    }),
  ),
  HallEntry(
    _person('백록', true, 5, 1947, {
      'zero': _rec('gold', '제주올레 5코스', 81),
      'p600': _rec('silver', '한라산둘레길 돌오름길', 157),
      'p1100': _rec('gold', '사라오름', 148),
      'p1700': _rec('silver', '어리목 탐방로', 126),
      'p1947': _rec('silver', '관음사 탐방로', 348),
    }),
  ),
  HallEntry(
    _person('올레꾼', false, 4, 1700, {
      'zero': _rec('silver', '제주올레 1코스', 90),
      'p600': _rec('silver', '한라산둘레길 천아숲길', 174),
      'p1100': _rec('bronze', '어승생악', 58),
      'p1700': _rec('bronze', '영실 탐방로', 141),
    }),
  ),
  HallEntry(
    _person('윗세바람', false, 3, 1100, {
      'zero': _rec('bronze', '제주올레 10코스', 103),
      'p600': _rec('bronze', '한라산둘레길 절물조릿대길', 200),
      'p1100': _rec('silver', '어승생악', 51),
    }),
  ),
  HallEntry(
    _person('돌오름', false, 3, 1100, {
      'zero': _rec('bronze', '제주올레 18코스', 117),
      'p600': _rec('bronze', '한라산둘레길 수악길', 226),
      'p1100': _rec('bronze', '사라오름', 168),
    }),
  ),
];

Peak? _lastPeak(HallEntry p) {
  final s = p.stages;
  for (final pk in peaks.reversed) {
    if (s.containsKey(pk.id)) return pk;
  }
  return null;
}

Peak? _nextPeak(HallEntry p) {
  final s = p.stages;
  for (final pk in peaks) {
    if (!s.containsKey(pk.id)) return pk;
  }
  return null;
}

int? peakMin(HallEntry p) {
  final pk = _lastPeak(p);
  return pk == null ? null : p.stages[pk.id]?.elapsedMin;
}

/// rank — stages, then altitude, then the last stage's time.
int hallRank(HallEntry a, HallEntry b) {
  if (b.stageCount != a.stageCount) return b.stageCount - a.stageCount;
  if (b.maxElev != a.maxElev) return b.maxElev - a.maxElev;
  final am = peakMin(a), bm = peakMin(b);
  if (am != null && bm != null && am != bm) return am - bm;
  return 0;
}

/// Stable sort (Array.prototype.sort is stable).
List<HallEntry> rankHall(List<HallEntry> list) {
  final idx = [for (var i = 0; i < list.length; i++) (i, list[i])];
  idx.sort((x, y) {
    final c = hallRank(x.$2, y.$2);
    return c != 0 ? c : x.$1 - y.$1;
  });
  return [for (final e in idx) e.$2];
}

int? timeGap(HallEntry lead, HallEntry p) {
  if (!lead.completed || !p.completed) return null;
  final a = peakMin(lead), b = peakMin(p);
  if (a == null || b == null) return null;
  return b - a;
}

int remainM(HallEntry p) => (1947 - p.maxElev).clamp(0, 1947);

class HallOfFame extends StatelessWidget {
  const HallOfFame({super.key, this.live});

  /// Live rows (when [liveHall]); null uses the fixed sample.
  final List<HallEntry>? live;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final list = rankHall(live ?? hallSample);
    final top = list.take(3).toList();
    final rest = list.skip(3).toList();
    final lead = top.isNotEmpty ? top.first : null;
    final second = top.length > 1 ? top[1] : null;
    final gap = lead != null && second != null ? timeGap(lead, second) : null;
    final desc = lead != null
        ? '${context.t('{name}가 정상을 점유 중.', {'name': lead.nickname})}'
              '${gap != null ? ' ${context.t('2위와 {n}분 차.', {'n': gap})}' : ''}'
              ' ${context.t('이 기록을 깨면 1위입니다.')}'
        : context.t('백록담이 1등 자리입니다. 다섯 단계를 채우면 정상에 이름이 남습니다.');
    return Gap(
      gap: 20,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Kicker('HALL OF FAME'),
            const SizedBox(height: 4),
            Semantics(
              header: true,
              child: Text(context.t('명예의 전당'), style: UiText.sectionTitle(k)),
            ),
            const SizedBox(height: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 576),
              child: Text(
                desc,
                style: OreumType.label.copyWith(
                  color: k.fgMuted,
                  height: 1.625,
                ),
              ),
            ),
          ],
        ),
        if (lead != null) ...[
          _RaceStrip(top: top),
          ListCard(
            children: [
              for (var i = 0; i < top.length; i++)
                _RankRow(p: top[i], i: i, lead: lead),
            ],
          ),
        ],
        if (rest.isNotEmpty && lead != null)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(context.t('추격 대열'), style: UiText.kicker(k)),
              ),
              ListCard(
                children: [
                  for (var i = 0; i < rest.length; i++)
                    _RankRow(p: rest[i], i: i + top.length, lead: lead),
                ],
              ),
            ],
          ),
      ],
    );
  }
}

class _RaceStrip extends StatelessWidget {
  const _RaceStrip({required this.top});
  final List<HallEntry> top;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final sm = MediaQuery.sizeOf(context).width >= 640;
    final lead = top[0];
    final second = top.length > 1 ? top[1] : null;
    final third = top.length > 2 ? top[2] : null;
    final record = peakMin(lead);
    final gap = second != null ? timeGap(lead, second) : null;
    final left = third != null ? remainM(third) : null;
    final cells = <(String, String, String)>[
      (
        context.t('1위 기록'),
        record != null
            ? context.t('{n}분', {'n': record})
            : '${thousands(lead.maxElev)}m',
        lead.nickname,
      ),
      if (second != null)
        (
          context.t('2위 시차'),
          gap != null
              ? '+${context.t('{n}분', {'n': gap})}'
              : context.t('정상까지 {m}m', {'m': thousands(remainM(second))}),
          second.nickname,
        ),
      if (third != null)
        (
          context.t('3위 거리'),
          left != null && left > 0
              ? context.t('{m}m 남음', {'m': thousands(left)})
              : context.t('정상'),
          third.nickname,
        ),
    ];
    return LineGrid(
      cols: cells.length,
      children: [
        for (final c in cells)
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: sm ? 16 : 8,
              vertical: 16,
            ),
            child: Column(
              children: [
                Text(
                  c.$1,
                  textAlign: TextAlign.center,
                  style: UiText.kicker(k),
                ),
                const SizedBox(height: 6),
                Text(
                  c.$2,
                  textAlign: TextAlign.center,
                  style: (sm ? OreumType.headline : OreumType.bodyLg)
                      .weight(FontWeight.w700)
                      .copyWith(
                        color: k.fg,
                        height: 1.25,
                        fontFeatures: tabular,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  c.$3,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: OreumType.caption.copyWith(color: k.fgSubtle),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _RankRow extends StatelessWidget {
  const _RankRow({required this.p, required this.i, required this.lead});
  final HallEntry p;
  final int i;
  final HallEntry lead;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final sm = MediaQuery.sizeOf(context).width >= 640;
    final next = _nextPeak(p);
    final left = remainM(p);
    final pct = ((p.maxElev / 1947) * 100).round().clamp(8, 100);
    final gap = timeGap(lead, p);
    final first = i == 0;
    final min = peakMin(p);
    final tag = i > 2
        ? null
        : first
        ? context.t('점유')
        : gap != null
        ? context.t('추격')
        : context.t('등정');
    final value = first
        ? (min != null
              ? context.t('{n}분', {'n': min})
              : '${thousands(p.maxElev)}m')
        : gap != null
        ? '+${context.t('{n}분', {'n': gap})}'
        : left > 0
        ? '${thousands(left)}m'
        : context.t('정상');
    final caption = first
        ? context.t('깨야 할 1위 기록')
        : gap != null
        ? context.t('1위와 시차')
        : left > 0
        ? (i > 2 ? context.t('1위까지') : context.t('정상까지 남은 거리'))
        : context.t('완주');
    final cta = i > 2
        ? null
        : first
        ? context.t('이 시간 깨면 1위')
        : gap != null
        ? context.t('지금 따라잡는 중')
        : next != null
        ? context.t('{place}까지 {n}구간', {
            'place': context.t(next.place),
            'n': 5 - p.stageCount,
          })
        : context.t('오르는 중');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Rank(i + 1),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    Text(
                      p.nickname,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: OreumType.body
                          .weight(FontWeight.w600)
                          .copyWith(color: k.fg),
                    ),
                    if (tag != null) Text(tag, style: UiText.kicker(k)),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    if (!first) ...[
                      SizedBox(
                        width: sm ? 80 : 56,
                        child: ProgressBar(pct / 100),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        context.t('{n}/5 단계', {'n': p.stageCount}),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: OreumType.caption.copyWith(color: k.fgMuted),
                      ),
                    ),
                  ],
                ),
                if (first) _StageMeter(stages: p.stages.keys.toSet()),
                Padding(
                  padding: EdgeInsets.only(top: first ? 6 : 2),
                  child: cta != null
                      ? Text(
                          cta,
                          style: OreumType.caption
                              .weight(FontWeight.w600)
                              .copyWith(color: k.textPrimary, height: 1.375),
                        )
                      : Text(
                          next != null
                              ? context.t('다음 목표 · {peak} {place}', {
                                  'peak': next.peak,
                                  'place': context.t(next.place),
                                })
                              : context.t('다섯 단계 달성'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: OreumType.caption.copyWith(color: k.fgSubtle),
                        ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * .36,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  value,
                  textAlign: TextAlign.right,
                  style: OreumType.label
                      .weight(FontWeight.w700)
                      .copyWith(
                        color: first ? k.textPrimary : k.fg,
                        fontFeatures: tabular,
                      ),
                ),
                Text(
                  caption,
                  textAlign: TextAlign.right,
                  style: OreumType.caption.copyWith(
                    color: k.fgSubtle,
                    height: 1.375,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StageMeter extends StatelessWidget {
  const _StageMeter({required this.stages});
  final Set<String> stages;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 256),
        child: Semantics(
          label: context.t('달성 단계'),
          child: Row(
            children: [
              for (var i = 0; i < peaks.length; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  child: Tooltip(
                    message: stages.contains(peaks[i].id)
                        ? context.t('{place} 달성', {
                            'place': context.t(peaks[i].place),
                          })
                        : context.t('{place} 미달성', {
                            'place': context.t(peaks[i].place),
                          }),
                    child: Column(
                      children: [
                        Container(
                          height: 6,
                          decoration: BoxDecoration(
                            color: stages.contains(peaks[i].id)
                                ? k.primaryBright
                                : k.fill,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          stages.contains(peaks[i].id)
                              ? '✓'
                              : peaks[i].elev.replaceAll('m', ''),
                          style: OreumType.micro
                              .weight(FontWeight.w600)
                              .copyWith(
                                height: 1,
                                fontFeatures: tabular,
                                color: stages.contains(peaks[i].id)
                                    ? k.textPrimary
                                    : k.fgSubtle,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
