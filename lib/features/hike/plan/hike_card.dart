/// ⛰️ 등반일 상세 (client/features/plan/HikeCard.tsx) — 입산·하산 시각, 현장
/// 확인, 탐방예약 기록, 루트 비교 · 탐방로 비교 · 지형(경사) 카드.
library;

import 'package:flutter/material.dart';

import '../../../i18n/i18n.dart';
import '../../../models/json.dart';
import '../../../models/plan.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/containers.dart';
import '../../../ui/icons/oreum_icons.dart';
import '../../../ui/pressable.dart';
import '../../../ui/wx_credit_widget.dart';
import '../records/hike_record_panel.dart';
import '../records/records_store.dart';
import '../widgets.dart';
import 'hike_field.dart';

String _km1(Object? v) => (v is num ? v.toDouble() : 0.0).toStringAsFixed(1);

class HikeCard extends StatefulWidget {
  const HikeCard({super.key, required this.hike});
  final HikeInfo hike;

  @override
  State<HikeCard> createState() => _HikeCardState();
}

class _HikeCardState extends State<HikeCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final locale = context.appLocale;
    final h = widget.hike;
    final field = h.field;
    final resv = field?.reservation ?? field?.reservationError;
    final resvTrail = asStringOrNull(resv?['trail']);
    String hm(Object? m) => minToHM(asInt(m), locale);

    Widget stat(String label, String value) => Container(
      decoration: BoxDecoration(
        color: k.fill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: StatTile(label: label, value: value),
    );

    final children = <Widget>[
      Row(
        children: [
          Expanded(child: stat(t('입산'), h.start)),
          const SizedBox(width: 8),
          Expanded(child: stat(t('하산'), h.end)),
        ],
      ),
      if (field != null && HikeField.hasContent(field)) HikeField(f: field),
      if (resv != null && isResvTrail(resvTrail))
        HikeRecordPanel(trail: resvTrail!, date: asString(resv['date'])),
      _Disclosure(
        label: t('루트 · 지형'),
        open: _open,
        onTap: () => setState(() => _open = !_open),
      ),
      if (_open) ...[
        if (h.combos.isNotEmpty)
          _Table(
            caption: t('완봉 루트 비교 (페이스·날씨 보정, 정상 휴식 30분 포함)'),
            head: [
              t('루트'),
              t('거리'),
              t('오름'),
              t('내림'),
              t('총 소요'),
              t('입산 마감 역산'),
            ],
            rows: [
              for (final c in h.combos)
                _TableRowData(
                  selected: c['key'] == h.selected,
                  first: _FirstCell(
                    label: t(asString(c['label'])),
                    selected: c['key'] == h.selected,
                    note: asStrings(c['notes']).isEmpty
                        ? null
                        : asStrings(
                            c['notes'],
                          ).map((n) => translatePublicText(t, n)).join(' · '),
                  ),
                  cells: [
                    '${_km1(c['km'])}km',
                    hm(c['upMin']),
                    hm(c['downMin']),
                    hm(c['total']),
                    t('{hm} 전 출발', {'hm': c['latestStart']}),
                  ],
                ),
            ],
          ),
        if (h.trails.isNotEmpty)
          _Table(
            caption: t('탐방로 {n}곳 비교 (백록담은 성판악·관음사만, 왕복 기준)', {
              'n': h.trails.length,
            }),
            head: [t('탐방로'), t('목적지'), t('편도'), t('오름'), t('내림'), t('왕복 소요')],
            rows: [
              for (final tr in h.trails)
                _TableRowData(
                  selected: asBool(tr['selected']),
                  first: _FirstCell(
                    label: t(asString(tr['name'])),
                    selected: asBool(tr['selected']),
                    tail: asBool(tr['reserve']) ? t('예약제') : null,
                  ),
                  goal: asBool(tr['summit'])
                      ? t('백록담 완봉')
                      : translatePublicText(t, asString(tr['goal'])),
                  goalStrong: asBool(tr['summit']),
                  cells: [
                    '${_km1(tr['km'])}km',
                    hm(tr['upMin']),
                    hm(tr['downMin']),
                    hm(tr['total']),
                  ],
                ),
            ],
          ),
        _SlopeGrid(slope: h.slope),
      ],
      WxCredit(
        spec: specFromSummitAssess(h.weather, h.weatherRaw),
        margin: EdgeInsets.zero,
      ),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _Disclosure extends StatelessWidget {
  const _Disclosure({
    required this.label,
    required this.open,
    required this.onTap,
  });
  final String label;
  final bool open;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Align(
      alignment: Alignment.centerLeft,
      child: Pressable(
        onTap: onTap,
        toggled: open,
        borderRadius: BorderRadius.circular(8),
        semanticLabel: label,
        builder: (context, s) {
          final c = s.hovered ? k.fg : k.fgMuted;
          return ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: OreumType.label
                      .weight(FontWeight.w600)
                      .copyWith(color: c),
                ),
                const SizedBox(width: 4),
                AnimatedRotation(
                  turns: open ? .5 : 0,
                  duration: const Duration(milliseconds: 150),
                  child: OreumIcon('chevron-down', size: 16, color: c),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _FirstCell {
  const _FirstCell({
    required this.label,
    required this.selected,
    this.note,
    this.tail,
  });
  final String label;
  final bool selected;
  final String? note;
  final String? tail;
}

class _TableRowData {
  const _TableRowData({
    required this.selected,
    required this.first,
    required this.cells,
    this.goal,
    this.goalStrong = false,
  });
  final bool selected;
  final _FirstCell first;
  final List<String> cells;
  final String? goal;
  final bool goalStrong;
}

/// 비교 표 — a 1 px line box that scrolls sideways on narrow screens
/// (min width 520).
class _Table extends StatelessWidget {
  const _Table({required this.caption, required this.head, required this.rows});
  final String caption;
  final List<String> head;
  final List<_TableRowData> rows;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    const tab = [FontFeature.tabularFigures()];
    final headStyle = OreumType.micro
        .weight(FontWeight.w600)
        .copyWith(color: k.fgSubtle);
    Widget cell(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: child,
    );
    TextStyle body(bool sel) =>
        (sel
                ? OreumType.caption
                      .weight(FontWeight.w600)
                      .copyWith(color: k.fg)
                : OreumType.caption.copyWith(color: k.fgMuted))
            .copyWith(fontFeatures: tab);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: k.line),
      ),
      child: LayoutBuilder(
        builder: (context, box) => _scrollWide(
          box.maxWidth,
          520,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                child: Text(
                  caption,
                  style: OreumType.caption
                      .weight(FontWeight.w700)
                      .copyWith(color: k.fg),
                ),
              ),
              Table(
                defaultColumnWidth: const IntrinsicColumnWidth(flex: 1),
                defaultVerticalAlignment: TableCellVerticalAlignment.top,
                children: [
                  TableRow(
                    decoration: BoxDecoration(color: k.fillWeak),
                    children: [
                      for (final h in head) cell(Text(h, style: headStyle)),
                    ],
                  ),
                  for (final r in rows)
                    TableRow(
                      decoration: BoxDecoration(
                        color: r.selected
                            ? k.primaryWeak.withValues(alpha: .6)
                            : null,
                        border: Border(top: BorderSide(color: k.line)),
                      ),
                      children: [
                        cell(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  if (r.first.selected) ...[
                                    OreumIcon(
                                      'check',
                                      size: 14,
                                      strokeWidth: 3,
                                      color: k.primary,
                                    ),
                                    const SizedBox(width: 4),
                                  ],
                                  Text(r.first.label, style: body(r.selected)),
                                  if (r.first.tail != null) ...[
                                    const SizedBox(width: 4),
                                    Text(
                                      r.first.tail!,
                                      style: OreumType.micro.copyWith(
                                        color: k.fgSubtle,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              if (r.first.note != null)
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 220,
                                  ),
                                  child: Text(
                                    r.first.note!,
                                    style: OreumType.micro.copyWith(
                                      color: k.fgSubtle,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (r.goal != null)
                          cell(
                            Text(
                              r.goal!,
                              style: r.goalStrong
                                  ? OreumType.caption
                                        .weight(FontWeight.w600)
                                        .copyWith(color: k.textPrimary)
                                  : body(r.selected),
                            ),
                          ),
                        for (final c in r.cells)
                          cell(Text(c, style: body(r.selected))),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A [minWidth] wide box that scrolls sideways when the space is narrower.
Widget _scrollWide(double width, double minWidth, Widget child) {
  final w = width.isFinite ? width : minWidth;
  if (w >= minWidth) return SizedBox(width: w, child: child);
  return SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: SizedBox(width: minWidth, child: child),
  );
}

/// 탐방로 지형 (Copernicus 30m) cards — 2 columns from sm.
class _SlopeGrid extends StatelessWidget {
  const _SlopeGrid({required this.slope});
  final List<JsonMap> slope;

  @override
  Widget build(BuildContext context) {
    if (slope.isEmpty) return const SizedBox.shrink();
    final wide = MediaQuery.sizeOf(context).width >= 640;
    final cards = [for (final s in slope) _SlopeCard(s: s)];
    if (!wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            cards[i],
          ],
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < cards.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 8),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: cards[i]),
                const SizedBox(width: 8),
                Expanded(
                  child: i + 1 < cards.length
                      ? cards[i + 1]
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _SlopeCard extends StatelessWidget {
  const _SlopeCard({required this.s});
  final JsonMap s;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final pc = asDouble(s['steep20_pc']);
    final top = asMaps(s['steep_top']);
    final shelters = asMaps(s['shelters']);
    final micro = OreumType.micro.copyWith(color: k.fgSubtle);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: k.fill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t('{name} 탐방로 지형 (Copernicus 30m)', {
              'name': t(asString(s['name'])),
            }),
            style: OreumType.caption
                .weight(FontWeight.w700)
                .copyWith(color: k.fg),
          ),
          const SizedBox(height: 4),
          Text(
            t('평균 {a}° · 최대 {b}° · 20°↑ 급경사 {m}m', {
              'a': s['mean_deg'],
              'b': s['max_deg'],
              'm': s['steep20_m'],
            }),
            style: OreumType.caption.copyWith(color: k.fgMuted),
          ),
          const SizedBox(height: 8),
          Semantics(
            label: t('급경사 비율 {p}%', {'p': s['steep20_pc']}),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: Container(
                height: 6,
                color: k.surface,
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: (pc * 3 / 100).clamp(0, 1).toDouble(),
                  child: Container(color: k.danger),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${t('급경사 비율 {p}%', {'p': s['steep20_pc']})}${top.isNotEmpty ? ' · ${t('최장 급경사: {km}km 지점 {m}m(평균 {deg}°)', {'km': top.first['from_km'], 'm': top.first['len_m'], 'deg': top.first['mean_deg']})}' : ''}',
            style: micro,
          ),
          if (shelters.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '${t('대피소')}: ${shelters.map((x) => '${t(asString(x['name']))} ${js(x['km'])}km').join(' · ')}',
                style: micro,
              ),
            ),
        ],
      ),
    );
  }
}
