/// 오버투어리즘 진단 (client/features/rules/OvertourismPanel.tsx) — 제주 전역:
/// 개요와 14곳 표; 시: 그 시의 지역 표와 고른(또는 가장 높은) 지역의 진단;
/// 우도: 우도면의 진단 · 근거 지표 · 상위 관광지 · 한계.
library;

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../i18n/i18n.dart';
import '../../../theme/breakpoints.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/buttons.dart';
import '../../../ui/common.dart' show openLink;
import '../../../ui/containers.dart';
import '../../../ui/icons/oreum_icons.dart';
import '../../../ui/pressable.dart';
import '../engine/json.dart';
import '../engine/overtourism.dart';
import '../engine/regions.dart';
import 'parts.dart';
import 'providers.dart';
import 'region_map_view.dart' show LevelChip, regionFullName;

const _order = {
  DiagLevel.high: 0,
  DiagLevel.watch: 1,
  DiagLevel.normal: 2,
  DiagLevel.insufficient: 3,
};

/// 보고서가 담는 지역.
List<String> regionsOfScope(String scope) => scope == 'jeju'
    ? [for (final r in regions) r.value]
    : scope == 'udo'
    ? const ['udo']
    : [
        for (final r in regions)
          if (r.city == scope) r.value,
      ];

/// 진단 단계가 높은 지역부터(같으면 혼잡 예측 비율이 높은 곳부터).
List<({RegionDiagnosis d, RegionIndicators ind})> ranked(
  Overtourism data,
  List<String> ids,
) {
  final rows = [
    for (final d in data.diagnoses)
      if (ids.contains(d.id) && data.indicatorsOf(d.id) != null)
        (d: d, ind: data.indicatorsOf(d.id)!),
  ];
  // Array.prototype.sort is stable — keep the server's order on ties.
  mergeSort(
    rows,
    compare: (a, b) {
      final o = _order[a.d.level]! - _order[b.d.level]!;
      if (o != 0) return o;
      return ((b.ind.highShare ?? -1) - (a.ind.highShare ?? -1)).sign.toInt();
    },
  );
  return rows;
}

String evidenceValue(BuildContext context, String key, RegionIndicators r) =>
    switch (key) {
      'crowd.highShare' => pct(r.highShare),
      'crowd.mean' => r.mean == null ? '—' : '${_n(r.mean!)}%',
      'crowd.peak' => r.peak == null ? '—' : '${_n(jn(r.peak!['rate']) ?? 0)}%',
      'crowd.spots' => context.t('{n}곳', {'n': r.spots}),
      'lodging.rooms' => context.t('{n}실', {'n': enNumber(r.rooms)}),
      'places' => context.t('{n}곳', {'n': r.places}),
      'regulation.places' => context.t('{n}곳', {'n': r.regulationPlaces}),
      'regulation.ended' => context.t('{n}건', {'n': r.endedCards.length}),
      _ => '—',
    };

String _n(num v) => v == v.truncate() ? '${v.toInt()}' : '$v';

class OvertourismPanel extends ConsumerStatefulWidget {
  const OvertourismPanel({
    super.key,
    required this.scope,
    required this.onSelect,
    this.focus,
  });
  final String scope;
  final String? focus;
  final ValueChanged<String> onSelect;

  @override
  ConsumerState<OvertourismPanel> createState() => _OvertourismPanelState();
}

class _OvertourismPanelState extends ConsumerState<OvertourismPanel> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(overtourismStoreProvider).ensure();
    });
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final ot = ref.watch(overtourismStoreProvider);
    final scope = widget.scope;
    final ids = regionsOfScope(scope);
    final city = scope == 'udo' || scope == 'jeju' ? null : getCity(scope);
    final data = ot.data;
    String? open;
    if (scope == 'udo') {
      open = 'udo';
    } else if (city != null && data != null) {
      final focus = widget.focus;
      open = focus != null && ids.contains(focus)
          ? focus
          : (ranked(data, ids).firstOrNull?.d.id);
    }
    final title = scope == 'udo'
        ? context.t('{name} 오버투어리즘 진단', {
            'name': regionFullName(context, 'udo'),
          })
        : city != null
        ? context.t('{name} 오버투어리즘 진단', {'name': context.t(city.name)})
        : context.t('오버투어리즘 진단');

    final body = <Widget>[];
    if (ot.status == OtStatus.ready && data != null) {
      body.add(_Engine(data: data));
      if (scope == 'udo') {
        body.add(_RegionDetail(id: 'udo', data: data));
      } else if (city != null) {
        body.add(
          _Overview(
            data: data,
            ids: ids,
            focus: open,
            onSelect: widget.onSelect,
            showOverview: false,
          ),
        );
        if (open != null) {
          body.add(_RegionDetail(id: open, data: data, named: true));
        }
      } else {
        body.add(
          _Overview(
            data: data,
            ids: ids,
            focus: null,
            onSelect: widget.onSelect,
            showOverview: true,
          ),
        );
      }
      body.add(_Limits(data: data));
    } else if (ot.status == OtStatus.error) {
      body.add(
        NoteBox(
          key: const ValueKey('rules-ot-error'),
          color: k.dangerWeak,
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                context.t('진단을 불러오지 못했어요.'),
                style: OreumType.label.copyWith(color: k.danger),
              ),
              OreumButton(
                variant: ButtonVariant.ghost,
                size: ButtonSize.sm,
                onPressed: () =>
                    ref.read(overtourismStoreProvider).load(force: true),
                child: Text(context.t('다시 시도')),
              ),
            ],
          ),
        ),
      );
    } else {
      body.add(
        Semantics(
          liveRegion: true,
          child: Text(
            context.t('진단을 불러오는 중이에요.'),
            style: OreumType.caption.copyWith(color: k.fgMuted),
          ),
        ),
      );
    }

    return OreumCard.compact(
      key: const ValueKey('rules-ot'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                header: true,
                child: Text(title, style: UiText.sectionTitle(k)),
              ),
              OreumBadge(context.t('시범'), tone: BadgeTone.purple),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            context.t(
              '관광공사 혼잡 예측 · 숙박 · 규제 카드의 실제 지표를 진단 에이전트가 읽고 지역마다 진단해요. 예측 · 등록 자료라 실제 방문객 수는 아니에요.',
            ),
            style: UiText.desc(k),
          ),
          for (final w in body) ...[const SizedBox(height: 16), w],
        ],
      ),
    );
  }
}

class _Engine extends StatelessWidget {
  const _Engine({required this.data});
  final Overtourism data;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final rules = data.engine == 'rules';
    final window = data.window;
    final mono = OreumType.micro.copyWith(
      fontFamily: 'monospace',
      color: k.fgMuted,
    );
    return DefaultTextStyle.merge(
      style: OreumType.caption.copyWith(color: k.fgMuted),
      child: Wrap(
        key: ValueKey('rules-ot-engine-${data.engine}'),
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          KindBadge(
            context.t(engineLabel[data.engine] ?? '규칙 진단'),
            rules ? BadgeTone.slate : BadgeTone.purple,
            icon: rules ? 'list' : 'sparkles',
          ),
          if (data.model != null) Text(data.model!, style: mono),
          if (data.engine == 'gateway')
            Text('AWS · Langflow · MCP', style: mono),
          Text(
            '· ${context.t('진단 {date}', {'date': data.at.length >= 10 ? data.at.substring(0, 10) : data.at})}',
          ),
          if (window != null)
            Text(
              '· ${context.t('혼잡 예측 {from} ~ {to}', {'from': js(window['from']) ?? '', 'to': js(window['to']) ?? ''})}',
            ),
        ],
      ),
    );
  }
}

class _Limits extends StatefulWidget {
  const _Limits({required this.data});
  final Overtourism data;

  @override
  State<_Limits> createState() => _LimitsState();
}

class _LimitsState extends State<_Limits> {
  bool open = false;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final data = widget.data;
    final c = data.crowd;
    final ok = c['ok'] == true;
    return DefaultTextStyle.merge(
      style: OreumType.caption.copyWith(color: k.fgMuted),
      child: Column(
        key: const ValueKey('rules-ot-limits'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Disclosure(
            open: open,
            onTap: () => setState(() => open = !open),
            label: context.t('근거 자료와 한계'),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    context.t(
                      '진단 에이전트는 아래 지표만 읽고 지역마다 단계와 한 줄 진단을 써요. 서버가 응답을 검증해 숫자 · 날짜를 지어낸 글, 지표와 크게 어긋난 단계는 규칙 진단으로 바꿔요.',
                    ),
                  ),
                  if (data.engine == 'gateway')
                    Text(
                      context.t(
                        '이 진단은 운영 서버(AWS Docker)의 Langflow 에이전트가 MCP 지표 도구로 지표를 읽고 썼어요. 앱 서버는 받은 지표가 직접 계산한 지표와 같은지 확인하고 같은 규칙으로 다시 검증해요.',
                      ),
                    ),
                  Text(
                    context.t(
                      '규칙 단계: 혼잡 예측 비율 30% 이상 높음 · 15% 이상 주의 · 그 밖 보통, 예측 관광지가 3곳 미만이면 자료 부족 (이 앱의 시범 기준).',
                    ),
                  ),
                  if (ok)
                    Text(
                      context.t(
                        '혼잡 예측 관광지 {a}곳 가운데 {b}곳을 읍·면·동에 배정했어요(이름 · 주소 사전 · 좌표). 배정하지 못한 {c}곳은 지표에서 빠졌어요.',
                        {
                          'a': jn(c['spots']) ?? 0,
                          'b': jn(c['mapped']) ?? 0,
                          'c': jl(c['unmapped']).length,
                        },
                      ),
                    ),
                  if (!ok)
                    Text(
                      context.t('혼잡 예측을 받지 못해 숙박 · 규제 자료만 보여요.'),
                      style: TextStyle(color: k.danger),
                    ),
                  if (c['stale'] == true)
                    Text(context.t('혼잡 예측 갱신이 늦어 24시간 안의 최근 예측을 썼어요.')),
                  if (data.note != null) Original(data.note!),
                  BulletList(
                    items: [
                      for (final s in data.sources)
                        Text.rich(
                          TextSpan(
                            children: [
                              WidgetSpan(
                                alignment: PlaceholderAlignment.baseline,
                                baseline: TextBaseline.alphabetic,
                                child: GestureDetector(
                                  onTap: () =>
                                      openLink(context, js(s['url']) ?? ''),
                                  child: Text.rich(
                                    TextSpan(
                                      children: originalSpans(
                                        context,
                                        js(s['title']) ?? '',
                                        pair: true,
                                      ),
                                    ),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: k.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                              if (js(s['asOf']) != null)
                                TextSpan(text: ' · ${s['asOf']}'),
                              const TextSpan(text: ' — '),
                              ...originalSpans(context, js(s['use']) ?? ''),
                            ],
                          ),
                        ),
                    ],
                  ),
                  Text(
                    context.t(
                      '실제 방문객 수 · 주민 인구 · 교통량은 아직 넣지 않았어요. 법률 자문이 아니에요.',
                    ),
                  ),
                ].expand((w) => [w, const SizedBox(height: 8)]).toList()..removeLast(),
              ),
            ),
        ],
      ),
    );
  }
}

/// `<details><summary>` — a toggle row.
class _Disclosure extends StatelessWidget {
  const _Disclosure({
    required this.open,
    required this.onTap,
    required this.label,
  });
  final bool open;
  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) =>
      RulesDisclosure(open: open, onTap: onTap, label: label);
}

/// A `<details>` summary row (▸ label).
class RulesDisclosure extends StatelessWidget {
  const RulesDisclosure({
    super.key,
    required this.open,
    required this.onTap,
    required this.label,
  });
  final bool open;
  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Pressable(
      onTap: onTap,
      toggled: open,
      borderRadius: BorderRadius.circular(8),
      builder: (context, s) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 32),
        child: Row(
          children: [
            AnimatedRotation(
              turns: open ? .25 : 0,
              duration: const Duration(milliseconds: 150),
              child: OreumIcon(
                'chevron-right',
                size: 14,
                color: s.hovered ? k.fg : k.fgMuted,
              ),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                style: OreumType.caption
                    .weight(FontWeight.w600)
                    .copyWith(color: s.hovered ? k.fg : k.fgMuted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RegionDetail extends StatelessWidget {
  const _RegionDetail({
    required this.id,
    required this.data,
    this.named = false,
  });
  final String id;
  final Overtourism data;
  final bool named;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final ind = data.indicatorsOf(id);
    final dx = data.diagnosisOf(id);
    if (ind == null || dx == null) return const SizedBox.shrink();
    final ended = ind.endedCards;
    const keys = [
      'crowd.highShare',
      'crowd.spots',
      'crowd.mean',
      'lodging.rooms',
      'places',
      'regulation.places',
    ];
    final tiles = [
      for (final key in keys)
        Container(
          key: ValueKey('evidence-$key'),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: dx.evidence.contains(key) ? k.primaryWeak : k.fillWeak,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  context.t(evidenceLabel[key]!),
                  style: OreumType.caption.copyWith(color: k.fgMuted),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                evidenceValue(context, key, ind),
                style: OreumType.label
                    .weight(FontWeight.w600)
                    .copyWith(
                      color: k.fg,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
            ],
          ),
        ),
    ];
    final two = context.screen.sm;
    return Column(
      key: ValueKey('rules-ot-region-$id'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (named)
              Text(
                regionFullName(context, id),
                style: OreumType.body
                    .weight(FontWeight.w600)
                    .copyWith(color: k.fg),
              ),
            LevelChip(dx.level, md: true),
            if (dx.adjusted)
              Text(
                context.t('일부를 검증 규칙으로 바꿨어요'),
                style: OreumType.micro.copyWith(color: k.fgSubtle),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Original(
          dx.summary,
          style: OreumType.body.copyWith(color: k.fg, height: 1.625),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, box) {
            final w = two ? (box.maxWidth - 8) / 2 : box.maxWidth;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final t in tiles) SizedBox(width: w, child: t)],
            );
          },
        ),
        if (ind.top.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            context.t('혼잡 예측이 많은 관광지'),
            style: OreumType.caption
                .weight(FontWeight.w600)
                .copyWith(color: k.fg),
          ),
          const SizedBox(height: 4),
          for (final s in ind.top)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text.rich(
                TextSpan(
                  children: [
                    ...originalSpans(
                      context,
                      js(s['spot']) ?? '',
                      pair: true,
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: k.fg,
                      ),
                    ),
                    TextSpan(
                      text:
                          '  ${context.t('혼잡일 {n}일 · 가장 높은 예측 {p}% ({date})', {'n': jn(s['highDays']) ?? 0, 'p': jn(s['peak']) ?? 0, 'date': js(s['date']) ?? ''})}',
                    ),
                  ],
                ),
                style: OreumType.label.copyWith(color: k.fgMuted),
              ),
            ),
        ],
        const SizedBox(height: 16),
        NoteBox(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.t('규제와의 관계'),
                style: OreumType.caption
                    .weight(FontWeight.w600)
                    .copyWith(color: k.fg),
              ),
              const SizedBox(height: 4),
              Original(
                dx.policy,
                style: OreumType.label.copyWith(color: k.fgMuted),
              ),
              for (final c in ended)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      OreumIcon('clock', size: 14, color: k.warning),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              ...originalSpans(
                                context,
                                js(c['title']) ?? '',
                                pair: true,
                              ),
                              TextSpan(
                                text:
                                    ' · ${context.t('기간 {date}에 끝남', {'date': js(c['validUntil']) ?? '—'})}',
                              ),
                            ],
                          ),
                          style: OreumType.caption.copyWith(color: k.warning),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (dx.suggestions.isNotEmpty) ...[
          const SizedBox(height: 16),
          Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                context.t('대응 제안'),
                style: OreumType.caption
                    .weight(FontWeight.w600)
                    .copyWith(color: k.fg),
              ),
              OreumBadge(context.t('제안'), tone: BadgeTone.purple),
            ],
          ),
          const SizedBox(height: 4),
          DefaultTextStyle.merge(
            style: OreumType.label.copyWith(color: k.fgMuted),
            child: BulletList(
              spacing: 4,
              items: [for (final s in dx.suggestions) Original(s)],
            ),
          ),
        ],
        if (dx.missing.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '${context.t('더 있으면 좋은 자료')}: '),
                for (final (i, m) in dx.missing.indexed) ...[
                  if (i > 0) const TextSpan(text: ' · '),
                  ...originalSpans(context, m),
                ],
              ],
            ),
            style: OreumType.caption.copyWith(color: k.fgSubtle),
          ),
        ],
      ],
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({
    required this.data,
    required this.ids,
    required this.focus,
    required this.onSelect,
    required this.showOverview,
  });
  final Overtourism data;
  final List<String> ids;
  final String? focus;
  final ValueChanged<String> onSelect;
  final bool showOverview;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final rows = ranked(data, ids);
    final focusIndex = rows.indexWhere((r) => r.d.id == focus);
    return Column(
      key: const ValueKey('rules-ot-overview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showOverview) ...[
          Original(
            data.overview,
            style: OreumType.body.copyWith(color: k.fg, height: 1.625),
          ),
          const SizedBox(height: 12),
        ],
        ScrollTable(
          minWidth: 544,
          highlight: focusIndex < 0 ? null : focusIndex,
          numeric: const {2, 3, 4},
          columnWidths: const {
            0: IntrinsicColumnWidth(),
            1: MaxColumnWidth(IntrinsicColumnWidth(), FixedColumnWidth(104)),
            2: IntrinsicColumnWidth(),
            3: IntrinsicColumnWidth(),
            4: IntrinsicColumnWidth(),
            5: FlexColumnWidth(),
          },
          columns: [
            context.t('지역'),
            context.t('진단'),
            context.t('혼잡 예측 비율'),
            context.t('예측 관광지 수'),
            context.t('등록 객실 수'),
            context.t('한 줄 진단'),
          ],
          rows: [
            for (final r in rows)
              [
                Pressable(
                  key: ValueKey('ot-row-${r.d.id}'),
                  onTap: () => onSelect(r.d.id),
                  selected: focus == r.d.id,
                  builder: (context, s) => Text(
                    regionFullName(context, r.d.id),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: k.textPrimary,
                      decoration: s.hovered ? TextDecoration.underline : null,
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: LevelChip(r.d.level),
                ),
                Text(pct(r.ind.highShare)),
                Text('${r.ind.spots}'),
                Text(enNumber(r.ind.rooms)),
                Original(r.d.summary, style: TextStyle(color: k.fgMuted)),
              ],
          ],
        ),
      ],
    );
  }
}
