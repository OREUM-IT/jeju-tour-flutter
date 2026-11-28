/// 🗺️ 일정 경로 지도 (client/features/plan/RouteMap.tsx) — day-coloured road
/// lines (Kakao Mobility / OSRM, straight dashed when missing), olle (dashed
/// green) and trail (amber) lines, numbered pins; the 도로 경로 source credit.
library;

import 'package:flutter/material.dart';

import '../../../i18n/i18n.dart';
import '../../../models/plan.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/map/oreum_map.dart';
import '../../../ui/map/pins.dart';

/// 'all' (지도 list) or a day index.
typedef ActiveDay = int?;

/// The road-source credit (Kakao Mobility · © OpenStreetMap · OSRM).
String? roadCredit(Plan plan, Translate t) {
  final src = plan.summary['roadSource'];
  if (src is! String || src.isEmpty) return null;
  final name = switch (src) {
    'osrm' => '© OpenStreetMap · OSRM',
    'mixed' => 'Kakao Mobility · © OpenStreetMap · OSRM',
    _ => 'Kakao Mobility',
  };
  final predicted = plan.summary['roadPredicted'] == true;
  return '${t('도로 경로')}: $name${src != 'osrm' ? ' · ${t(predicted ? '출발 시각 교통 예측' : '교통 반영')}' : ''}';
}

class RouteMap extends StatefulWidget {
  const RouteMap({
    super.key,
    required this.plan,
    required this.activeDay,
    this.onSelectStep,
  });
  final Plan plan;

  /// null = every day ('all').
  final ActiveDay activeDay;
  final void Function(int day, int step)? onSelectStep;

  /// Tests replace the tile map (no network in widget tests).
  static Widget Function(BuildContext context, RouteMap map)? debugBuilder;

  @override
  State<RouteMap> createState() => _RouteMapState();
}

class _RouteMapState extends State<RouteMap> {
  final _map = OreumMapController();
  String? _popup;

  @override
  void initState() {
    super.initState();
    _fit();
  }

  @override
  void didUpdateWidget(RouteMap old) {
    super.didUpdateWidget(old);
    if (old.plan != widget.plan || old.activeDay != widget.activeDay) {
      _popup = null;
      _fit();
    }
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  bool _active(int di) => widget.activeDay == null || widget.activeDay == di;

  List<LatLng> _bounds() => [
    for (var di = 0; di < widget.plan.days.length; di++)
      if (_active(di))
        for (final s in widget.plan.days[di].steps)
          if (s.place != null &&
              !['rest', 'wake'].contains(s.type) &&
              s.place!.lat.isFinite &&
              s.place!.lon.isFinite)
            LatLng(s.place!.lat, s.place!.lon),
  ];

  void _fit() => _map.fit(_bounds(), padding: 30, maxZoom: 13);

  @override
  Widget build(BuildContext context) {
    final debug = RouteMap.debugBuilder;
    if (debug != null) return debug(context, widget);
    final k = context.tokens;
    final t = context.translator.fn;
    final lines = <Polyline>[];
    final roads = <Polyline>[];
    final markers = <ZMarker>[];
    final days = widget.plan.days;
    for (var di = 0; di < days.length; di++) {
      final d = days[di];
      final active = _active(di);
      final color = DayColors.plannerDay(di);
      for (final ln in d.lines) {
        final trail = ln.kind == 'trail';
        for (final seg in ln.polylines) {
          if (seg.length < 2) continue;
          lines.add(
            Polyline(
              points: [for (final p in seg) LatLng(p.lat, p.lon)],
              strokeWidth: trail ? 5 : 4,
              color: (trail ? const Color(0xFFB45309) : const Color(0xFF16A34A))
                  .withValues(alpha: active ? .9 : .15),
              pattern: ln.kind == 'olle'
                  ? StrokePattern.dashed(segments: const [8, 6])
                  : const StrokePattern.solid(),
            ),
          );
        }
      }
      final road = d.roadLine.length > 1 ? d.roadLine : d.route;
      if (road.length > 1) {
        roads.add(
          Polyline(
            points: [for (final p in road) LatLng(p.lat, p.lon)],
            strokeWidth: 3,
            color: color.withValues(alpha: active ? .85 : .12),
            pattern: identical(road, d.route) || d.roadLine.length <= 1
                ? StrokePattern.dashed(segments: const [6, 4])
                : const StrokePattern.solid(),
          ),
        );
      }
      var n = 0;
      for (var si = 0; si < d.steps.length; si++) {
        final s = d.steps[si];
        final p = s.place;
        if (p == null || ['rest', 'wake'].contains(s.type)) continue;
        if (!p.lat.isFinite || !p.lon.isFinite) continue;
        n += 1;
        final size = active ? 24.0 : 16.0;
        final name = translatePublicText(t, s.title);
        final title = 'D${d.day} · ${s.time} ${s.icon} $name';
        final label = active ? '$n' : '';
        markers.add(
          ZMarker(
            Marker(
              point: LatLng(p.lat, p.lon),
              width: size,
              height: size,
              child: Opacity(
                opacity: active ? 1 : .15,
                child: Tooltip(
                  message: title,
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _popup = title);
                      widget.onSelectStep?.call(di, si);
                    },
                    child: NumberPin(
                      label: label,
                      color: color,
                      size: size,
                      fontSize: active ? 11 : 9,
                    ),
                  ),
                ),
              ),
            ),
            active ? 1000 : 0,
          ),
        );
      }
    }
    final credit = roadCredit(widget.plan, t);
    return OreumMap(
      controller: _map,
      radius: 16,
      initialFit: _bounds(),
      semanticLabel: t('일정 경로 지도'),
      layers: [
        PolylineLayer(polylines: lines),
        PolylineLayer(polylines: roads),
        MarkerLayer(markers: zSorted(markers)),
      ],
      overlays: [
        if (_popup != null)
          Positioned(
            top: 8,
            left: 8,
            right: 8,
            child: Align(
              alignment: Alignment.topLeft,
              child: GestureDetector(
                onTap: () => setState(() => _popup = null),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: k.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: k.line),
                  ),
                  child: Text(
                    _popup!,
                    style: OreumType.caption.copyWith(color: k.fg),
                  ),
                ),
              ),
            ),
          ),
        if (credit != null)
          Positioned(
            left: 8,
            bottom: 24,
            right: 72,
            child: Align(
              alignment: Alignment.bottomLeft,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: k.surface.withValues(alpha: .9),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: k.line),
                  ),
                  child: Text(
                    credit,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: OreumType.micro.copyWith(color: k.fgSubtle),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
