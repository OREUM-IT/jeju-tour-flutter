/// 🗺️ 일정 동선 지도 (CourseBuilderMap.tsx · CourseMap showCourse ·
/// TrafficStatus.tsx).
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/kst.dart';
import '../../i18n/i18n.dart';
import '../../models/course_place.dart';
import '../../theme/tokens.dart';
import '../../ui/buttons.dart';
import '../../ui/common.dart' show openLink;
import '../../ui/icons/oreum_icons.dart';
import '../../ui/map/oreum_map.dart';
import '../../ui/map/pins.dart';
import 'course_ctx.dart';
import 'course_tab.dart' show roadRetry;
import 'engine/road_display.dart';
import 'engine/schedule.dart';
import 'engine/stable_sort.dart';
import '../../ui/fab_avoid.dart';
import 'widgets.dart';

LatLng _ll(LatLon p) => LatLng(p.lat, p.lon);

class CourseBuilderMap extends StatefulWidget {
  const CourseBuilderMap({super.key, required this.ctx});
  final CourseCtx ctx;
  @override
  State<CourseBuilderMap> createState() => _CourseBuilderMapState();
}

class _CourseBuilderMapState extends State<CourseBuilderMap> {
  bool _showAll = false;
  final _map = OreumMapController();

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  List<LatLng> _coursePoints() => [
    for (final p in widget.ctx.coursePlaces)
      if (p.located) _ll(p.position),
  ];

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final ctx = widget.ctx;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    final coursePlaces = ctx.coursePlaces.where((p) => p.located).toList();
    final inCourse = ctx.draft.placeIds.toSet();
    final others = _showAll
        ? (ctx.places
                  .where((p) => !inCourse.contains(p.id) && p.located)
                  .toList()
                ..sortStable(
                  (a, b) => _rank(a, 9999).compareTo(_rank(b, 9999)),
                ))
              .take(300)
              .toList()
        : const <CoursePlace>[];
    final schedule = ctx.schedule;
    final days = schedule?.days ?? const <DayPlan>[];
    final lines = <Polyline>[];
    final markers = <ZMarker>[];
    void legLines(LatLon from, LatLon to, Leg? leg, Color color) {
      if (leg == null || leg.mode == LegMode.walk) return;
      for (final l in routeLines(from, to, leg)) {
        final pts = [for (final p in l.path) LatLng(p.$1, p.$2)];
        lines.addAll(switch (l.kind) {
          RouteKind.road => casedLine(pts, color: color),
          RouteKind.access => casedLine(
            pts,
            color: accessLegColor,
            road: false,
          ),
          RouteKind.estimate => casedLine(pts, color: color, road: false),
        });
      }
    }

    for (final (i, d) in days.indexed) {
      final color = DayColors.courseDay(i);
      for (final s in d.stops) {
        if (s.from != null) legLines(s.from!, s.place.position, s.move, color);
        markers.add(
          ZMarker(
            Marker(
              point: _ll(s.place.position),
              width: 30,
              height: 30,
              child: GestureDetector(
                onTap: () => ctx.openPlace(context, s.place.id),
                child: Semantics(
                  label:
                      '${t('{n}일차', {'n': d.day})} ${s.order} ${s.place.name}',
                  child: NumberPin(label: '${s.order}', color: color),
                ),
              ),
            ),
            20,
          ),
        );
      }
      if (d.lodging != null && d.lodgingFrom != null) {
        legLines(d.lodgingFrom!, d.lodging!.position, d.lodgingMove, color);
      }
    }
    if (schedule?.lastLeg != null &&
        schedule?.lastPlace != null &&
        schedule?.outbound != null) {
      legLines(
        schedule!.lastPlace!,
        schedule.outbound!.hub,
        schedule.lastLeg,
        DayColors.courseDay(days.length - 1),
      );
    }
    for (final p in coursePlaces.where((p) => p.cat == CourseCat.stay)) {
      markers.add(
        ZMarker(
          Marker(
            point: _ll(p.position),
            width: 30,
            height: 30,
            child: GestureDetector(
              onTap: () => ctx.openPlace(context, p.id),
              child: Semantics(label: p.name, child: const NumberPin.lodging()),
            ),
          ),
          15,
        ),
      );
    }
    final scheduled = {
      for (final d in days)
        for (final s in d.stops) s.place.id,
    };
    for (final p in [
      ...coursePlaces.where(
        (p) => p.cat != CourseCat.stay && !scheduled.contains(p.id),
      ),
      ...others,
    ]) {
      markers.add(
        ZMarker(
          Marker(
            point: _ll(p.position),
            width: PlacePin.boxFor(false),
            height: PlacePin.boxFor(false),
            child: GestureDetector(
              onTap: () => ctx.openPlace(context, p.id),
              child: Semantics(
                label: p.name,
                child: PlacePin(place: p),
              ),
            ),
          ),
          inCourse.contains(p.id) ? 10 : 1,
        ),
      );
    }
    final points = _coursePoints();
    final dropped = schedule?.dropped.length ?? 0;
    final h = (MediaQuery.sizeOf(context).height * 0.46).clamp(300.0, 460.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text(t('코스 지도'), style: sectionTitle(context)),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                InkWell(
                  onTap: () => setState(() => _showAll = !_showAll),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Checkbox(
                          value: _showAll,
                          activeColor: k.primary,
                          onChanged: (v) =>
                              setState(() => _showAll = v ?? false),
                        ),
                        Text(
                          t('다른 장소도 보기'),
                          style: caption(context, w: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ),
                OreumButton.icon(
                  size: ButtonSize.sm,
                  variant: ButtonVariant.secondary,
                  icon: 'route',
                  onPressed: points.isEmpty ? null : () => _map.fit(points),
                  child: Text(t('코스에 맞춰 보기')),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        FabAvoid(
          child: SizedBox(
            height: h,
            child: Stack(
              children: [
                Positioned.fill(
                  child: OreumMap(
                    controller: _map,
                    radius: 0,
                    initialFit: points.isEmpty ? null : points,
                    semanticLabel: t('코스 지도'),
                    layers: [
                      PolylineLayer(polylines: lines),
                      MarkerLayer(markers: zSorted(markers)),
                    ],
                  ),
                ),
                if (coursePlaces.isEmpty)
                  Positioned(
                    left: 12,
                    right: 12,
                    top: 12,
                    child: IgnorePointer(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: k.surface.withValues(alpha: .95),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: k.line),
                        ),
                        child: Row(
                          children: [
                            OreumIcon('info', size: 16, color: k.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                t('장소를 담으면 일자별 동선이 지도에 그려져요'),
                                style: caption(context, w: FontWeight.w500),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (days.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                for (final (i, d) in days.indexed)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 20,
                        height: 8,
                        decoration: BoxDecoration(
                          color: DayColors.courseDay(i),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${t('{n}일차', {'n': d.day})} · ${t('{n}곳', {'n': d.stops.length})} · ${d.km.round()}km',
                        style: caption(context),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Text(
          '${dropped > 0 ? '${t('시간이 모자라 {n}곳은 일정에 넣지 못했어요', {'n': dropped})} · ' : ''}'
          '${t('실선: 자동차 도로 · 회색 점선: 장소와 도로 사이 진입 연결 · 색 점선: 경로 미확인')}',
          style: micro(context, color: dropped > 0 ? k.danger : null),
        ),
        const SizedBox(height: 4),
        Text(
          t('진입 연결선은 실제 보행로나 차량 진입로를 보장하지 않습니다. 대중교통 경로는 별도 확인이 필요합니다.'),
          style: micro(context),
        ),
        if (ctx.legs.paused) roadRetry(context, ctx.legs.retry),
        TrafficStatus(ctx: ctx),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('${t('도로 경로')}: Kakao Mobility / ', style: micro(context)),
              TextLink(
                '© OpenStreetMap contributors · OSRM',
                small: true,
                color: k.fgSubtle,
                onPressed: () => openLink(
                  context,
                  'https://www.openstreetmap.org/copyright',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// TrafficStatus — which legs use Kakao's live traffic or predictions.
class TrafficStatus extends StatefulWidget {
  const TrafficStatus({super.key, required this.ctx});
  final CourseCtx ctx;
  @override
  State<TrafficStatus> createState() => _TrafficStatusState();
}

class _TrafficStatusState extends State<TrafficStatus> {
  late Timer _tick;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(
      const Duration(seconds: 30),
      (_) => setState(() => _now = DateTime.now()),
    );
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    final s = widget.ctx.schedule;
    final moves = <Leg>[
      if (s != null)
        for (final d in s.days) ...[
          for (final st in d.stops) ?st.move,
          ?d.lodgingMove,
        ],
      ?s?.lastLeg,
    ].where((l) => l.mode != LegMode.walk).toList();
    if (moves.isEmpty) return const SizedBox.shrink();
    final predicted = moves
        .where(
          (l) =>
              l.depart != null &&
              (l.source?.predicted ?? false) &&
              l.source?.departure == l.depart &&
              l.mode != LegMode.transit,
        )
        .toList();
    final live = moves.where((l) {
      final src = l.source;
      if (src == null ||
          !src.trafficApplied ||
          src.predicted ||
          l.mode == LegMode.transit) {
        return false;
      }
      final at = DateTime.tryParse(src.fetchedAt ?? '');
      return at != null && _now.difference(at).inMilliseconds <= 120000;
    }).toList();
    final future = moves.any((l) => l.depart != null);
    final current = moves.any((l) => l.depart == null);
    String? at;
    if (live.isNotEmpty) {
      final times =
          live.map((l) => DateTime.parse(l.source!.fetchedAt!)).toList()
            ..sort();
      final stamp = Kst.stamp(times.first.toIso8601String());
      at = stamp.length >= 16 ? stamp.substring(11, 16) : stamp;
    }
    final lines = [
      if (predicted.isNotEmpty)
        t('카카오 출발 시각 교통 예측 반영: {n}/{total}구간', {
          'n': predicted.length,
          'total': moves.length,
        }),
      if (live.isNotEmpty)
        t('카카오 현재 교통 반영: {n}/{total}구간 · 조회 {time} KST', {
          'n': live.length,
          'total': moves.length,
          'time': at ?? '',
        }),
    ];
    final applied = lines.isNotEmpty;
    if (!applied) {
      lines.add(
        future && !current
            ? t('교통 예측 미반영 · 도로 기반 예상 시간')
            : t('현재 교통정보 미반영 · 도로 기반 예상 시간'),
      );
    }
    final legs = widget.ctx.legs;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: k.fill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Semantics(
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                OreumIcon(
                  applied ? 'car' : 'clock',
                  size: 16,
                  color: applied ? k.primary : k.fgSubtle,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final x in lines)
                        Text(
                          x,
                          style: caption(
                            context,
                            color: k.fg,
                            w: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              [
                if (current) t('오늘 일정 구간은 지금 출발하는 자동차 기준 현재 교통입니다.'),
                if (future)
                  t('오늘이 아닌 여행일 구간은 일정의 출발 시각(10분 단위)에 맞춘 카카오 교통 예측입니다.'),
                t('실시간 버스 시간표가 아니며, 미반영 구간은 일반 도로 예상 시간입니다.'),
              ].join(' '),
              style: micro(context),
            ),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextLink(
                  t('교통정보 새로고침'),
                  icon: 'refresh',
                  small: true,
                  onPressed: legs.pending > 0
                      ? null
                      : () {
                          setState(() => _now = DateTime.now());
                          legs.retry();
                        },
                ),
                if (live.any((l) => l.depart == null))
                  Text(t('최대 1분 캐시 · 화면을 보는 동안 갱신'), style: micro(context)),
                if (predicted.isNotEmpty)
                  Text(t('예측은 최대 30분 캐시'), style: micro(context)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// `p.popRank || fallback` — a popRank of 0 counts as unranked.
int _rank(CoursePlace p, int fallback) {
  final r = p.popRank;
  return r == null || r == 0 ? fallback : r;
}
