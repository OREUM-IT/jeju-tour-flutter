/// 지역별 현황 지도 (client/features/rules/RegionMap.tsx) — 14 circles on the
/// Jeju coastline, two layers: 오버투어리즘 진단 (default) and 규제 장소. A tap
/// selects the region (opens its report); a long press (or hover tooltip on
/// desktop) shows the details.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_drawing/path_drawing.dart';

import '../../../i18n/i18n.dart';
import '../../../theme/breakpoints.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/containers.dart';
import '../../../ui/icons/oreum_icons.dart';
import '../../../ui/inputs.dart';
import '../../../ui/pressable.dart';
import '../data/jeju_coast.g.dart';
import '../engine/json.dart';
import '../engine/overtourism.dart';
import '../engine/region_map.dart';
import '../engine/regions.dart';
import 'parts.dart';
import 'providers.dart';
import 'wrap_segmented.dart';

/// 진단 단계 표 — 아이콘 + 이름 (never colour alone).
class LevelChip extends StatelessWidget {
  const LevelChip(this.level, {super.key, this.md = false});
  final DiagLevel level;
  final bool md;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final (bg, fg) = levelChipColors(k, level);
    return Container(
      key: ValueKey('level-${level.id}'),
      padding: EdgeInsets.symmetric(
        horizontal: md ? 10 : 8,
        vertical: md ? 4 : 2,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          OreumIcon(levelIcon[level]!, size: md ? 16 : 12, color: fg),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              context.t(levelLabel[level]!),
              style: (md ? OreumType.label : OreumType.micro)
                  .weight(FontWeight.w600)
                  .copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

(Color, Color) levelChipColors(OreumTokens k, DiagLevel l) => switch (l) {
  DiagLevel.high => (k.dangerWeak, k.danger),
  DiagLevel.watch => (k.warningWeak, k.warning),
  DiagLevel.normal => (k.primaryWeak, k.primaryStrong),
  DiagLevel.insufficient => (k.fill, k.fgMuted),
};

String regionLabelText(BuildContext context, String id) =>
    msgText(context, regionLabel(getRegion(id)!));

String regionFullName(BuildContext context, String id) =>
    msgText(context, regionName(getRegion(id)!));

Path? _coast;
Path get coastPath =>
    _coast ??= parseSvgPathData(jejuCoastPath)..fillType = PathFillType.evenOdd;

class _CoastPainter extends CustomPainter {
  _CoastPainter(this.fill, this.line);
  final Color fill;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 800, size.height / 500);
    canvas.drawPath(coastPath, Paint()..color = fill);
    canvas.drawPath(
      coastPath,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    // 추자도 — 틀 밖(북쪽)이라 왼쪽 위 상자에.
    final box = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(14, 12, 164, 118),
          const Radius.circular(16),
        ),
      );
    final dash = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final m in box.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 12) {
        canvas.drawPath(m.extractPath(d, d + 6), dash);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CoastPainter old) => old.fill != fill || old.line != line;
}

enum MapLayer { diagnosis, regulation }

class RegionMapView extends ConsumerStatefulWidget {
  const RegionMapView({
    super.key,
    required this.today,
    required this.selected,
    required this.onSelect,
    this.focus,
  });
  final String today;

  /// The chosen report scope (circles in scope get a 2 px outline).
  final String selected;
  final String? focus;
  final ValueChanged<String> onSelect;

  @override
  ConsumerState<RegionMapView> createState() => _RegionMapViewState();
}

class _RegionMapViewState extends ConsumerState<RegionMapView> {
  MapLayer layer = MapLayer.diagnosis;
  late RegionMapData data = regionMapData(widget.today);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(overtourismStoreProvider).ensure();
    });
  }

  @override
  void didUpdateWidget(RegionMapView old) {
    super.didUpdateWidget(old);
    if (old.today != widget.today) data = regionMapData(widget.today);
  }

  void _showTip(Widget tip) => showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    backgroundColor: context.tokens.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: DefaultTextStyle.merge(
          style: OreumType.caption.copyWith(color: ctx.tokens.fgMuted),
          child: tip,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final ot = ref.watch(overtourismStoreProvider);
    final diag = layer == MapLayer.diagnosis ? ot.data : null;
    DiagLevel? levelOf(String id) => diag?.diagnosisOf(id)?.level;
    bool inScope(String id) => regionInScope(widget.selected, id);
    final sm = context.screen.sm;

    final segment = WrapSegmented<MapLayer>(
      label: context.t('지도 보기'),
      value: layer,
      onChanged: (v) => setState(() => layer = v),
      options: [
        SelectOption(MapLayer.diagnosis, context.t('오버투어리즘 진단')),
        SelectOption(MapLayer.regulation, context.t('규제 장소')),
      ],
    );

    final mapBox = LayoutBuilder(
      builder: (context, box) {
        final w = math.min(box.maxWidth, 768.0);
        final h = w * 500 / 800;
        final spots = <Widget>[];
        for (final r in data.regions) {
          final (px, py) = regionPoint(r.id);
          final double size;
          final Widget content;
          final BoxDecoration? deco;
          final bool dashed;
          final Color fg;
          final bool alert;
          final String label;
          final Widget tip;
          if (layer == MapLayer.regulation) {
            size = math.max(
              r.active > 0 ? 28.0 : 24.0,
              bubbleSize(r.active) / 100 * w,
            );
            dashed = r.active == 0;
            fg = r.active > 0 ? Colors.white : k.fgSubtle;
            deco = r.active > 0
                ? BoxDecoration(
                    color: k.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: k.surface, width: 2),
                  )
                : null;
            content = Text('${r.active}');
            alert = r.periodAlert;
            label = [
              context.t('{name}: 규제 장소 {n}곳', {
                'name': regionFullName(context, r.id),
                'n': r.active,
              }),
              if (r.periodAlert) context.t('기간이 끝났거나 곧 끝나는 규제가 있어요.'),
            ].join(' ');
            tip = _RegulationTip(r: r);
          } else {
            size = math.max(diagMinRem * 16, diagSize / 100 * w);
            final level = levelOf(r.id);
            final ind = diag?.indicatorsOf(r.id);
            final share = ind?.highShare;
            dashed = level == DiagLevel.insufficient;
            (fg, deco) = switch (level) {
              DiagLevel.high => (
                Colors.white,
                BoxDecoration(
                  color: k.danger,
                  shape: BoxShape.circle,
                  border: Border.all(color: k.surface, width: 2),
                ),
              ),
              DiagLevel.watch => (
                Colors.white,
                BoxDecoration(
                  color: k.warning,
                  shape: BoxShape.circle,
                  border: Border.all(color: k.surface, width: 2),
                ),
              ),
              DiagLevel.normal => (
                k.primaryStrong,
                BoxDecoration(
                  color: k.primaryWeak,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: k.primaryBright.withValues(alpha: .4),
                    width: 2,
                  ),
                ),
              ),
              DiagLevel.insufficient => (k.fgSubtle, null),
              null => (
                k.fgSubtle,
                BoxDecoration(color: k.fill, shape: BoxShape.circle),
              ),
            };
            content = level == DiagLevel.insufficient || share == null
                ? OreumIcon('minus', size: 14, color: fg)
                : Text('${(share * 100).round()}');
            alert = ind?.endedCards.isNotEmpty ?? false;
            label = level != null
                ? '${regionFullName(context, r.id)}: ${context.t(levelLabel[level]!)}${share == null ? '' : ' · ${context.t('혼잡 예측 비율 {p}', {'p': pct(share)})}'}'
                : regionFullName(context, r.id);
            tip = diag != null
                ? _DiagnosisTip(id: r.id, data: diag)
                : Text(
                    regionFullName(context, r.id),
                    style: OreumType.label
                        .weight(FontWeight.w600)
                        .copyWith(color: k.fg),
                  );
          }
          final focused = layer == MapLayer.diagnosis && widget.focus == r.id;
          final selected = inScope(r.id);
          final circle = SizedBox(
            width: size,
            height: size,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: dashed
                      ? DashedBox(
                          circle: true,
                          width: 2,
                          fill: k.surface.withValues(alpha: .8),
                          child: const SizedBox.expand(),
                        )
                      : DecoratedBox(decoration: deco!),
                ),
                Center(
                  child: DefaultTextStyle.merge(
                    style: OreumType.caption
                        .weight(FontWeight.w700)
                        .copyWith(
                          color: fg,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                    child: content,
                  ),
                ),
                if (selected)
                  Positioned(
                    left: -4,
                    top: -4,
                    right: -4,
                    bottom: -4,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: k.fg, width: 2),
                        ),
                      ),
                    ),
                  ),
                if (alert)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      width: 16,
                      height: 16,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: k.warningWeak,
                        shape: BoxShape.circle,
                        border: Border.all(color: k.surface, width: 2),
                      ),
                      child: OreumIcon('clock', size: 10, color: k.warning),
                    ),
                  ),
              ],
            ),
          );
          spots.add(
            Positioned(
              key: ValueKey('region-${r.id}'),
              left: px / 100 * w - size / 2,
              top: py / 100 * h - size / 2,
              width: size,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Pressable(
                    onTap: () => widget.onSelect(r.id),
                    onLongPress: () => _showTip(tip),
                    semanticLabel: label,
                    selected: selected,
                    borderRadius: BorderRadius.circular(size),
                    builder: (context, s) => Transform.scale(
                      scale: s.hovered ? 1.05 : 1,
                      child: circle,
                    ),
                  ),
                ],
              ),
            ),
          );
          if (sm) {
            spots.add(
              Positioned(
                left: px / 100 * w - 60,
                top: py / 100 * h + size / 2 + 2,
                width: 120,
                child: IgnorePointer(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: focused
                            ? k.fg
                            : k.surface.withValues(alpha: .85),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        regionLabelText(context, r.id),
                        softWrap: false,
                        overflow: TextOverflow.fade,
                        style: OreumType.micro
                            .weight(FontWeight.w600)
                            .copyWith(color: focused ? k.surface : k.fg),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }
        }
        return Center(
          child: SizedBox(
            width: w,
            height: h,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: CustomPaint(painter: _CoastPainter(k.fill, k.line)),
                  ),
                ),
                Positioned(
                  left: w * .025,
                  top: h * .275,
                  child: ExcludeSemantics(
                    child: Text(
                      context.t('추자도'),
                      style: OreumType.micro.copyWith(color: k.fgSubtle),
                    ),
                  ),
                ),
                Semantics(
                  container: true,
                  label: context.t(
                    layer == MapLayer.diagnosis
                        ? '지역별 오버투어리즘 진단'
                        : '지역별 규제 장소 수',
                  ),
                  child: Stack(clipBehavior: Clip.none, children: spots),
                ),
              ],
            ),
          ),
        );
      },
    );

    final legendRow = layer == MapLayer.diagnosis
        ? Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final l in DiagLevel.values) LevelChip(l),
              _clockLegend(context, context.t('기간이 끝난 규제')),
            ],
          )
        : Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              _dotLegend(
                context,
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: k.primary,
                    shape: BoxShape.circle,
                  ),
                ),
                context.t('이름으로 적힌 규제 장소가 있는 지역(숫자는 장소 수)'),
              ),
              _dotLegend(
                context,
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: DashedBox(
                    circle: true,
                    width: 2,
                    child: SizedBox.expand(),
                  ),
                ),
                context.t('이름으로 적힌 장소 없음 — 규제가 없다는 뜻은 아니에요'),
              ),
              _clockLegend(context, context.t('기간이 끝났거나 곧 끝나는 규제')),
            ],
          );
    // <ul aria-label="지도 읽는 법"> — both legends.
    final legend = Semantics(
      container: true,
      explicitChildNodes: true,
      label: context.t('지도 읽는 법'),
      child: legendRow,
    );

    final list = LayoutBuilder(
      builder: (context, box) {
        final two = sm;
        final cols = [
          for (final city in cities)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    context.t(city.name),
                    style: OreumType.caption
                        .weight(FontWeight.w600)
                        .copyWith(color: k.fg),
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: lineRing(k),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (final (i, r)
                          in data.regions
                              .where((r) => r.city == city.value)
                              .indexed)
                        _ListRow(
                          key: ValueKey('region-row-${r.id}'),
                          first: i == 0,
                          r: r,
                          layer: layer,
                          level: levelOf(r.id),
                          share: diag?.indicatorsOf(r.id)?.highShare,
                          inScope: inScope(r.id),
                          sm: sm,
                          onTap: () => widget.onSelect(r.id),
                        ),
                    ],
                  ),
                ),
              ],
            ),
        ];
        if (!two) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [cols[0], const SizedBox(height: 12), cols[1]],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: cols[0]),
            const SizedBox(width: 12),
            Expanded(child: cols[1]),
          ],
        );
      },
    );

    final subtle = OreumType.caption.copyWith(color: k.fgSubtle);
    return OreumCard.compact(
      key: const ValueKey('rules-region-map'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 12,
            runSpacing: 12,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      context.t('지역별 현황'),
                      style: UiText.sectionTitle(k),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    layer == MapLayer.diagnosis
                        ? context.t(
                            '원의 색은 오버투어리즘 진단 단계, 숫자는 앞으로 한 달 혼잡으로 예측된 관광지·날의 비율(%)이에요. 원을 누르면 그 지역 진단을 열어요.',
                          )
                        : context.t(
                            '원의 크기와 숫자는 규제 카드에 소재지가 그 지역으로 적힌 규제 장소 수예요(해제된 곳 제외). 원을 누르면 그 지역이 속한 시의 보고서를 열어요(우도면은 우도 보고서).',
                          ),
                    style: UiText.desc(k),
                  ),
                ],
              ),
              SizedBox(width: sm ? 304 : double.infinity, child: segment),
            ],
          ),
          if (layer == MapLayer.diagnosis && ot.status != OtStatus.ready) ...[
            const SizedBox(height: 16),
            NoteBox(
              key: const ValueKey('rules-region-map-status'),
              color: ot.status == OtStatus.error ? k.dangerWeak : k.fill,
              child: Text(
                ot.status == OtStatus.error
                    ? context.t('진단을 불러오지 못했어요. 규제 장소 보기는 그대로 쓸 수 있어요.')
                    : context.t('진단을 불러오는 중이에요.'),
                style: OreumType.caption.copyWith(
                  color: ot.status == OtStatus.error ? k.danger : k.fgMuted,
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          mapBox,
          const SizedBox(height: 16),
          DefaultTextStyle.merge(
            style: OreumType.caption.copyWith(color: k.fgMuted),
            child: legend,
          ),
          const SizedBox(height: 16),
          list,
          const SizedBox(height: 16),
          Text(
            layer == MapLayer.diagnosis
                ? context.t(
                    '진단은 예측 · 등록 자료로 본 것이고 실제 방문객 수가 아니에요. 자세한 근거와 한계는 아래 「오버투어리즘 진단」에 있어요.',
                  )
                : context.t(
                    '지도에 넣지 않은 것: 제주 전역에 걸리는 규제 {a}건 · 지정 고시와 도면의 구역으로 정해지는 규제 {b}건 · 소재지를 읍·면·동으로 정할 수 없는 장소 {c}곳',
                    {
                      'a': data.jurisdiction,
                      'b': data.zones,
                      'c': data.unplaced.length,
                    },
                  ),
            style: subtle,
          ),
          const SizedBox(height: 4),
          Text(
            context.t('원의 자리는 읍·면사무소(동지역은 시청) 근처의 대표 지점이고 행정 경계가 아니에요.'),
            style: subtle,
          ),
          const SizedBox(height: 4),
          Text(
            'Coastline: Copernicus GLO-30 DSM — $jejuCoastLicense',
            locale: const Locale('en'),
            style: subtle,
          ),
        ],
      ),
    );
  }
}

Widget _clockLegend(BuildContext context, String text) {
  final k = context.tokens;
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 16,
        height: 16,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: k.warningWeak, shape: BoxShape.circle),
        child: OreumIcon('clock', size: 12, color: k.warning),
      ),
      const SizedBox(width: 6),
      Flexible(child: Text(text)),
    ],
  );
}

Widget _dotLegend(BuildContext context, Widget dot, String text) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    dot,
    const SizedBox(width: 6),
    Flexible(child: Text(text)),
  ],
);

class _ListRow extends StatelessWidget {
  const _ListRow({
    super.key,
    required this.first,
    required this.r,
    required this.layer,
    required this.level,
    required this.share,
    required this.inScope,
    required this.sm,
    required this.onTap,
  });
  final bool first;
  final RegionStat r;
  final MapLayer layer;
  final DiagLevel? level;
  final num? share;
  final bool inScope;
  final bool sm;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final text = (sm ? OreumType.label : OreumType.caption).copyWith(
      color: inScope ? k.primaryStrong : k.fg,
      fontWeight: inScope ? FontWeight.w600 : null,
    );
    return Pressable(
      onTap: onTap,
      selected: inScope,
      focusInset: true,
      builder: (context, s) => Container(
        constraints: BoxConstraints(minHeight: sm ? 40 : 36),
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: sm ? 6 : 4),
        decoration: BoxDecoration(
          color: inScope ? k.primaryWeak : (s.hovered ? k.fillWeak : null),
          border: first ? null : Border(top: BorderSide(color: k.line)),
        ),
        child: Row(
          children: [
            Expanded(child: Text(regionLabelText(context, r.id), style: text)),
            if (layer == MapLayer.diagnosis) ...[
              if (level != null) LevelChip(level!),
              SizedBox(
                width: 44,
                child: Text(
                  pct(share),
                  textAlign: TextAlign.right,
                  style: text.copyWith(
                    color: k.fgMuted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ] else ...[
              if (r.periodAlert)
                OreumIcon(
                  'clock',
                  size: 14,
                  color: k.warning,
                  semanticLabel: context.t('기간이 끝났거나 곧 끝나는 규제'),
                ),
              if (r.lifted > 0)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    context.t('해제 {n}', {'n': r.lifted}),
                    style: OreumType.micro.copyWith(color: k.fgSubtle),
                  ),
                ),
              const SizedBox(width: 8),
              Text(
                context.t('{n}곳', {'n': r.active}),
                style: text.copyWith(
                  fontWeight: r.active > 0 ? FontWeight.w700 : null,
                  color: r.active > 0 ? text.color : k.fgSubtle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String _scopeLabel(BuildContext context, String id) {
  final scope = regionScope(id);
  return scope == 'udo' ? context.t('우도') : context.t(getCity(scope)!.name);
}

class _RegulationTip extends StatelessWidget {
  const _RegulationTip({required this.r});
  final RegionStat r;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          regionFullName(context, r.id),
          style: OreumType.label.weight(FontWeight.w600).copyWith(color: k.fg),
        ),
        const SizedBox(height: 2),
        Text(context.t('이름으로 적힌 규제 장소 {n}곳', {'n': r.active})),
        for (final c in r.cards)
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: '· '),
                ...originalSpans(context, c.title, pair: true),
                TextSpan(text: ' ${context.t('{n}곳', {'n': c.n})}'),
              ],
            ),
          ),
        if (r.lifted > 0)
          Text(context.t('해제된 곳 {n}곳(숫자에 넣지 않음)', {'n': r.lifted})),
        if (r.periodAlert)
          Row(
            children: [
              OreumIcon('clock', size: 14, color: k.warning),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  context.t('기간이 끝났거나 곧 끝나는 규제가 있어요.'),
                  style: TextStyle(color: k.warning),
                ),
              ),
            ],
          ),
        const SizedBox(height: 6),
        Text(
          context.t('눌러서 {name} 보고서 보기', {'name': _scopeLabel(context, r.id)}),
          style: TextStyle(fontWeight: FontWeight.w600, color: k.textPrimary),
        ),
      ],
    );
  }
}

class _DiagnosisTip extends StatelessWidget {
  const _DiagnosisTip({required this.id, required this.data});
  final String id;
  final Overtourism data;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final ind = data.indicatorsOf(id);
    final dx = data.diagnosisOf(id);
    final peak = ind?.peak;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              regionFullName(context, id),
              style: OreumType.label
                  .weight(FontWeight.w600)
                  .copyWith(color: k.fg),
            ),
            if (dx != null) LevelChip(dx.level),
          ],
        ),
        if (dx != null) ...[
          const SizedBox(height: 4),
          Original(dx.summary, style: TextStyle(color: k.fg)),
        ],
        if (ind != null) ...[
          const SizedBox(height: 6),
          Text(
            context.t('혼잡 예측 비율 {p} · 예측 관광지 {n}곳', {
              'p': pct(ind.highShare),
              'n': ind.spots,
            }),
          ),
          if (peak != null)
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '${context.t('가장 높은 예측')}: '),
                  ...originalSpans(context, js(peak['spot']) ?? '', pair: true),
                  TextSpan(
                    text:
                        ' ${_jsNum(peak['rate'])}% (${js(peak['date']) ?? ''})',
                  ),
                ],
              ),
            ),
          Text(
            '${context.t('등록 객실 {n}실', {'n': enNumber(ind.rooms)})} · ${context.t('규제 장소 {n}곳', {'n': ind.regulationPlaces})}',
          ),
          if (ind.endedCards.isNotEmpty)
            Row(
              children: [
                OreumIcon('clock', size: 14, color: k.warning),
                const SizedBox(width: 4),
                Text(
                  context.t('기간이 끝난 규제가 있어요.'),
                  style: TextStyle(color: k.warning),
                ),
              ],
            ),
        ],
        const SizedBox(height: 6),
        Text(
          context.t('눌러서 이 지역 진단 보기'),
          style: TextStyle(fontWeight: FontWeight.w600, color: k.textPrimary),
        ),
      ],
    );
  }
}

/// JS `String(n)` for indicator numbers.
String _jsNum(Object? v) {
  if (v is num) return v == v.truncate() ? '${v.toInt()}' : '$v';
  return '${v ?? ''}';
}
