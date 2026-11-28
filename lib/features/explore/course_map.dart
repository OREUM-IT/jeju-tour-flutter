/// 🗺️ 코스 빌더 지도 (CourseMap.tsx) on OreumMap — category pins (design B,
/// ♿ badge) and numbered clusters for everything inside the viewport (at most
/// 400 markers, the selected place never grouped), the cluster chooser at
/// zoom ≥ 18 or for coincident points, and the course overlay: day-coloured
/// lines with the white casing on road legs, grey access stubs, dashed
/// unverified legs, numbered stop pins, lodging pins and the 공항 · 항 labels.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../i18n/i18n.dart';
import '../../models/categories.dart';
import '../../models/course_place.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/map/oreum_map.dart';
import '../../ui/map/pins.dart';
import '../../ui/pressable.dart';
import 'map_clusters.dart';

/// JEJU_CENTER_PAIR.
const jejuCenterPair = LatLng(33.37, 126.55);

/// HUB_AIR / HUB_PORT.
const hubAir = (name: '제주국제공항', lat: 33.5104, lon: 126.4914);
const hubPort = (name: '제주항 여객터미널', lat: 33.5247, lon: 126.5407);

/// One drawn piece of a leg (road-display.ts routeLines kinds).
enum MapLineKind { road, access, straight }

class MapLine {
  const MapLine(this.path, this.kind);
  final List<LatLng> path;
  final MapLineKind kind;
}

class MapCourseStop {
  const MapCourseStop({
    required this.place,
    required this.order,
    this.lines = const [],
  });
  final CoursePlace place;
  final int order;

  /// The leg arriving at this stop.
  final List<MapLine> lines;
}

class MapCourseDay {
  const MapCourseDay({
    required this.day,
    required this.stops,
    this.lodging,
    this.lodgingLines = const [],
  });
  final int day;
  final List<MapCourseStop> stops;
  final CoursePlace? lodging;
  final List<MapLine> lodgingLines;
}

/// What the course overlay draws (a schedule's days, legs already split
/// into road / access / straight pieces).
class MapCourse {
  const MapCourse({required this.days, this.lastLines = const []});
  final List<MapCourseDay> days;

  /// Last place → outbound hub.
  final List<MapLine> lastLines;

  /// Stops in day order, for fitting.
  List<LatLng> points({bool withPaths = true}) => [
    for (final d in days) ...[
      for (final s in d.stops) ...[
        LatLng(s.place.lat, s.place.lon),
        if (withPaths)
          for (final l in s.lines) ...l.path,
      ],
      if (d.lodging != null) LatLng(d.lodging!.lat, d.lodging!.lon),
      if (withPaths)
        for (final l in d.lodgingLines) ...l.path,
    ],
    if (withPaths)
      for (final l in lastLines) ...l.path,
  ];

  /// courseKey — the stop ids per day.
  String get key =>
      days.map((d) => d.stops.map((s) => s.place.id).join(',')).join('|');
}

/// The draft as an overlay when no schedule was supplied: one day, stops in
/// draft order joined by straight (unverified, dashed) lines; a stay place
/// is the day's lodging.
MapCourse? draftCourse(List<String> ids, Map<String, CoursePlace> byId) {
  final places = [
    for (final id in ids)
      if (byId[id] case final p? when p.located) p,
  ];
  if (places.isEmpty) return null;
  final stops = <MapCourseStop>[];
  CoursePlace? lodging;
  for (final p in places) {
    if (p.cat == CourseCat.stay) {
      lodging ??= p;
      continue;
    }
    final prev = stops.isEmpty ? null : stops.last.place;
    stops.add(
      MapCourseStop(
        place: p,
        order: stops.length + 1,
        lines: prev == null
            ? const []
            : [
                MapLine([
                  LatLng(prev.lat, prev.lon),
                  LatLng(p.lat, p.lon),
                ], MapLineKind.straight),
              ],
      ),
    );
  }
  final last = stops.isEmpty ? null : stops.last.place;
  return MapCourse(
    days: [
      MapCourseDay(
        day: 1,
        stops: stops,
        lodging: lodging,
        lodgingLines: lodging != null && last != null
            ? [
                MapLine([
                  LatLng(last.lat, last.lon),
                  LatLng(lodging.lat, lodging.lon),
                ], MapLineKind.straight),
              ]
            : const [],
      ),
    ],
  );
}

/// Polylines of one leg (CourseMap addLeg): road = white 7 px casing + 4 px
/// day colour; access = grey dashed; straight = dashed day colour.
List<Polyline> legPolylines(List<MapLine> lines, Color color) => [
  for (final l in lines)
    if (l.path.length >= 2)
      ...switch (l.kind) {
        MapLineKind.road => casedLine(l.path, color: color),
        MapLineKind.access => casedLine(
          l.path,
          color: accessLegColor,
          road: false,
        ),
        MapLineKind.straight => casedLine(l.path, color: color, road: false),
      },
];

/// Fit requests are counters: a change triggers the fit (web *Key props).
class CourseMap extends StatefulWidget {
  const CourseMap({
    super.key,
    required this.places,
    required this.selectedId,
    required this.onSelect,
    this.course,
    this.showCourse = true,
    this.fitCourseKey = 0,
    this.fitAllKey = 0,
    this.autoFit = false,
    this.fitResultsKey,
    this.height,
    this.radius = 0,
  });
  final List<CoursePlace> places;
  final String? selectedId;
  final ValueChanged<String> onSelect;
  final MapCourse? course;
  final bool showCourse;
  final int fitCourseKey;
  final int fitAllKey;
  final bool autoFit;
  final String? fitResultsKey;
  final double? height;
  final double radius;

  @override
  State<CourseMap> createState() => CourseMapState();
}

class CourseMapState extends State<CourseMap> {
  final _c = OreumMapController();
  MapViewport? _viewport;
  Timer? _idle, _fitTimer;
  List<CoursePlace> _choice = const [];
  ({String text, LatLng at})? _popup;

  /// The clusters currently drawn (tests).
  List<PlaceCluster> clusters = const [];

  double get _zoom => _viewport?.zoom ?? 10;

  /// The filtered set's identity by content (the web's memoised `filtered`
  /// changes only when its inputs do; a rebuilt list with the same places
  /// is the same set).
  late String _placesSig = _sig(widget.places);

  static String _sig(List<CoursePlace> ps) =>
      '${ps.length}:${Object.hashAll([for (final p in ps) p.id])}';

  @override
  void initState() {
    super.initState();
    // Mount with a preset (theme / badge / search): fit once the map is
    // ready (the controller queues the fit until then).
    _fitResults();
  }

  @override
  void didUpdateWidget(CourseMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final sig = _sig(widget.places);
    final placesChanged = sig != _placesSig;
    _placesSig = sig;
    if (placesChanged) _choice = const [];
    if (oldWidget.fitCourseKey != widget.fitCourseKey) {
      _fitCourse(withPaths: true);
    }
    if (oldWidget.fitAllKey != widget.fitAllKey) _c.move(jejuCenterPair, 10);
    if (oldWidget.fitResultsKey != widget.fitResultsKey || placesChanged) {
      _fitResults();
    }
    if (widget.autoFit &&
        (widget.course?.key ?? '') != (oldWidget.course?.key ?? '')) {
      _fitCourse(withPaths: false);
    }
    if (oldWidget.selectedId != widget.selectedId) _panToSelected();
  }

  @override
  void dispose() {
    _idle?.cancel();
    _fitTimer?.cancel();
    _c.dispose();
    super.dispose();
  }

  void _fitCourse({required bool withPaths}) {
    final pts = widget.course?.points(withPaths: withPaths) ?? const [];
    if (pts.isNotEmpty) _c.fit(pts, padding: 40, maxZoom: 14);
  }

  void _fitResults() {
    final key = widget.fitResultsKey;
    _fitTimer?.cancel();
    if (key == null || key.isEmpty || key == '|all||') return;
    _fitTimer = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      final pts = [
        for (final p in widget.places)
          if (p.located) LatLng(p.lat, p.lon),
      ];
      if (pts.isNotEmpty) _c.fit(pts, padding: 40, maxZoom: 15);
    });
  }

  void _panToSelected() {
    CoursePlace? p;
    for (final x in widget.places) {
      if (x.id == widget.selectedId) {
        p = x;
        break;
      }
    }
    if (p == null || !p.located) return;
    _c.move(LatLng(p.lat, p.lon), math.max(_zoom, 11));
  }

  /// Camera idle (≈ 'idle' event): re-cluster with the new bounds.
  void _onViewport(MapViewport v) {
    _idle?.cancel();
    _idle = Timer(const Duration(milliseconds: 120), () {
      if (mounted) setState(() => _viewport = v);
    });
  }

  void _tapCluster(PlaceCluster g) {
    if (_zoom >= 18 || sameSpot(g)) {
      setState(() => _choice = g.places);
      return;
    }
    _c.fit(
      [for (final p in g.places) LatLng(p.lat, p.lon)],
      padding: 36,
      maxZoom: math.min(19, _zoom + 3),
      singleZoom: math.min(19, _zoom + 3),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.translator;
    final v = _viewport;
    clusters = clusterPlaces(
      widget.places,
      _zoom,
      widget.selectedId,
      bounds: v == null
          ? null
          : MapBounds(
              north: v.north,
              south: v.south,
              east: v.east,
              west: v.west,
            ),
    );
    final markers = <ZMarker>[];
    for (final g in clusters) {
      if (g.places.length > 1) {
        markers.add(
          PinMarkers.cluster(
            LatLng(g.lat, g.lon),
            g.places.length,
            label: t('장소 {n}곳 · 확대해서 보기', {'n': g.places.length}),
            onTap: () => _tapCluster(g),
          ),
        );
        continue;
      }
      final p = g.places.first;
      markers.add(
        PinMarkers.place(
          p,
          selected: p.id == widget.selectedId,
          onTap: () => widget.onSelect(p.id),
        ),
      );
    }
    final polylines = <Polyline>[];
    final course = widget.showCourse ? widget.course : null;
    if (course != null) {
      for (var di = 0; di < course.days.length; di++) {
        final d = course.days[di];
        final color = DayColors.courseDay(di);
        for (final s in d.stops) {
          polylines.addAll(legPolylines(s.lines, color));
          final title =
              '${t('{n}일차', {'n': d.day})} ${s.order}. ${s.place.name}';
          markers.add(
            PinMarkers.number(
              LatLng(s.place.lat, s.place.lon),
              '${s.order}',
              color,
              z: 3000 - di * 100 - s.order,
              title: title,
              onTap: () {
                setState(
                  () => _popup = (
                    text:
                        '${t('{n}일차', {'n': d.day})} · ${s.order}\n${s.place.name}',
                    at: LatLng(s.place.lat, s.place.lon),
                  ),
                );
                widget.onSelect(s.place.id);
              },
            ),
          );
        }
        final lodging = d.lodging;
        if (lodging != null) {
          polylines.addAll(legPolylines(d.lodgingLines, color));
          final title = '${t('{n}일차 숙소', {'n': d.day})} · ${lodging.name}';
          markers.add(
            ZMarker(
              Marker(
                point: LatLng(lodging.lat, lodging.lon),
                width: 30,
                height: 30,
                child: Semantics(
                  label: title,
                  child: Tooltip(
                    message: title,
                    child: const NumberPin.lodging(),
                  ),
                ),
              ),
              2500,
            ),
          );
        }
      }
      polylines.addAll(
        legPolylines(
          course.lastLines,
          DayColors.courseDay(math.max(0, course.days.length - 1)),
        ),
      );
      for (final h in [hubAir, hubPort]) {
        final label = h == hubAir ? '✈ ${t('제주공항')}' : '⛴ ${t('제주항')}';
        markers.add(
          ZMarker(
            Marker(
              point: LatLng(h.lat, h.lon),
              width: 120,
              height: 22,
              alignment: Alignment.topCenter,
              child: Semantics(
                label: t(h.name),
                child: Center(child: _HubLabel(label)),
              ),
            ),
            50,
          ),
        );
      }
    }
    final popup = _popup;
    // Greedy gestures inside the page: flutter_map's interactive viewer
    // already claims vertical and horizontal drags for its scale/pan team
    // (captain = the scale recognizer), so 2-D pans and pinch-zoom win
    // against the tab's Scrollable; no extra recognizer here.
    return _map(context, markers, polylines, popup);
  }

  Widget _map(
    BuildContext context,
    List<ZMarker> markers,
    List<Polyline> polylines,
    ({String text, LatLng at})? popup,
  ) {
    final k = context.tokens;
    final t = context.translator;
    return OreumMap(
      controller: _c,
      height: widget.height,
      radius: widget.radius,
      initialCenter: jejuCenterPair,
      initialZoom: 10,
      semanticLabel: t('코스 빌더 지도'),
      onViewportChanged: _onViewport,
      onTap: (_) {
        if (_popup != null) setState(() => _popup = null);
      },
      layers: [
        if (polylines.isNotEmpty) PolylineLayer(polylines: polylines),
        MarkerLayer(markers: zSorted(markers)),
        if (popup != null)
          MarkerLayer(
            markers: [
              Marker(
                point: popup.at,
                width: 180,
                height: 64,
                alignment: Alignment.topCenter,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 18),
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
                    popup.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: OreumType.caption.copyWith(color: k.fg),
                  ),
                ),
              ),
            ],
          ),
      ],
      overlays: [
        if (_choice.isNotEmpty)
          Positioned(
            left: 12,
            right: 12,
            top: 12,
            child: _ClusterChooser(
              places: _choice,
              onClose: () => setState(() => _choice = const []),
              onPick: (id) {
                setState(() => _choice = const []);
                widget.onSelect(id);
              },
            ),
          ),
      ],
    );
  }
}

class _HubLabel extends StatelessWidget {
  const _HubLabel(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: const Color(0xFF111111),
      borderRadius: BorderRadius.circular(6),
      boxShadow: const [
        BoxShadow(
          color: Color(0x4D000000),
          blurRadius: 3,
          offset: Offset(0, 1),
        ),
      ],
    ),
    child: Text(
      text,
      maxLines: 1,
      softWrap: false,
      style: OreumType.w(
        const TextStyle(
          fontFamily: OreumType.family,
          fontSize: 10,
          height: 1.3,
          color: Colors.white,
        ),
        FontWeight.w700,
      ),
    ),
  );
}

/// 가까운 장소 선택 (role=dialog over the map).
class _ClusterChooser extends StatelessWidget {
  const _ClusterChooser({
    required this.places,
    required this.onClose,
    required this.onPick,
  });
  final List<CoursePlace> places;
  final VoidCallback onClose;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator;
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      label: t('가까운 장소 선택'),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .4,
        ),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: k.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: k.line),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    t('장소 {n}곳', {'n': places.length}),
                    style: OreumType.body
                        .weight(FontWeight.w700)
                        .copyWith(color: k.fg),
                  ),
                ),
                Pressable(
                  onTap: onClose,
                  borderRadius: BorderRadius.circular(8),
                  builder: (_, _) => Container(
                    constraints: const BoxConstraints(minHeight: 40),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    child: Text(
                      t('닫기'),
                      style: OreumType.label.copyWith(color: k.fg),
                    ),
                  ),
                ),
              ],
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: [
                  for (final p in places)
                    Pressable(
                      onTap: () => onPick(p.id),
                      builder: (_, _) => Container(
                        constraints: const BoxConstraints(minHeight: 44),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        alignment: Alignment.centerLeft,
                        decoration: BoxDecoration(
                          border: Border(top: BorderSide(color: k.line)),
                        ),
                        child: Text(
                          '${p.name} · ${p.kind ?? t(catOf[p.cat]!.label)}',
                          style: OreumType.caption.copyWith(color: k.fg),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
