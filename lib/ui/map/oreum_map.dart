import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../theme/tokens.dart';

export 'package:flutter_map/flutter_map.dart'
    show
        CircleLayer,
        CircleMarker,
        MapCamera,
        MapOptions,
        Marker,
        MarkerLayer,
        Polyline,
        PolylineLayer,
        StrokePattern,
        TileLayer;
export 'package:latlong2/latlong.dart' show LatLng;

/// Base-map tiles. The web draws Google Maps with a browser key that must not
/// be reused in the app (plan.json architecture §7), so the app uses an
/// OSM-based raster provider chosen at build time:
///
/// ```
/// --dart-define=MAP_TILE_URL=https://…/{z}/{x}/{y}.png
/// --dart-define=MAP_TILE_ATTRIBUTION="© OpenStreetMap contributors © …"
/// --dart-define=MAP_TILE_SUBDOMAINS=a,b,c
/// ```
///
/// The default is CARTO Voyager (OSM data, not tile.openstreetmap.org, whose
/// policy forbids app traffic). Replace it with the licensed production
/// provider once chosen.
abstract final class MapTiles {
  static const url = String.fromEnvironment(
    'MAP_TILE_URL',
    defaultValue:
        'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png',
  );
  static const attribution = String.fromEnvironment(
    'MAP_TILE_ATTRIBUTION',
    defaultValue: '© OpenStreetMap contributors © CARTO',
  );
  static const attributionUrl = String.fromEnvironment(
    'MAP_TILE_ATTRIBUTION_URL',
    defaultValue: 'https://www.openstreetmap.org/copyright',
  );
  static const _subdomains = String.fromEnvironment(
    'MAP_TILE_SUBDOMAINS',
    defaultValue: 'a,b,c,d',
  );
  static List<String> get subdomains =>
      _subdomains.isEmpty ? const [] : _subdomains.split(',');

  /// Optional satellite layer for 실시간 기상 (WP7) — empty until a licensed
  /// imagery source is chosen; callers fall back to the road map.
  static const satelliteUrl = String.fromEnvironment('MAP_SATELLITE_URL');
  static const satelliteAttribution = String.fromEnvironment(
    'MAP_SATELLITE_ATTRIBUTION',
  );

  static const userAgent = 'kr.oreumit.app';

  /// The tile layer.
  static TileLayer layer({bool satellite = false}) => TileLayer(
    urlTemplate: satellite && satelliteUrl.isNotEmpty ? satelliteUrl : url,
    // The road template keeps its {s} subdomains when no satellite source
    // is configured (else 'https://.basemaps.cartocdn.com').
    subdomains: satellite && satelliteUrl.isNotEmpty ? const [] : subdomains,
    userAgentPackageName: userAgent,
    retinaMode: false,
    maxNativeZoom: 19,
  );
}

/// Jeju centre (JEJU_CENTER) and the island box.
const jejuCenter = LatLng(33.38, 126.55);

/// Fits/pans the map without recreating it (no ValueKey rebuilds). Create
/// one per map and dispose it with the owner.
class OreumMapController {
  OreumMapController() : map = MapController();
  final MapController map;
  bool _ready = false;
  final _pending = <void Function()>[];

  bool get ready => _ready;

  void _onReady() {
    _ready = true;
    for (final f in _pending) {
      f();
    }
    _pending.clear();
  }

  void _run(void Function() f) => _ready ? f() : _pending.add(f);

  /// fitTo — bounds of [points] with [padding] px, capped at [maxZoom].
  /// One point → centre on it at [singleZoom].
  void fit(
    List<LatLng> points, {
    double padding = 36,
    double maxZoom = 16,
    double singleZoom = 14,
  }) {
    if (points.isEmpty) return;
    _run(() {
      if (points.length == 1) {
        map.move(points.first, singleZoom);
        return;
      }
      map.fitCamera(
        CameraFit.coordinates(
          coordinates: points,
          padding: EdgeInsets.all(padding),
          maxZoom: maxZoom,
        ),
      );
    });
  }

  void move(LatLng center, [double? zoom]) =>
      _run(() => map.move(center, zoom ?? map.camera.zoom));

  /// Current camera, or null before the first frame.
  MapCamera? get camera => _ready ? map.camera : null;

  void dispose() => map.dispose();
}

/// Viewport for clustering (MapBounds) — taken from the camera.
class MapViewport {
  const MapViewport({
    required this.zoom,
    required this.north,
    required this.south,
    required this.east,
    required this.west,
  });
  final double zoom;
  final double north, south, east, west;

  factory MapViewport.of(MapCamera c) {
    final b = c.visibleBounds;
    return MapViewport(
      zoom: c.zoom,
      north: b.north,
      south: b.south,
      east: b.east,
      west: b.west,
    );
  }
}

/// The app's base map: tiles + attribution + caller layers, rounded and
/// clipped. Layers are flutter_map children (PolylineLayer, MarkerLayer …).
///
/// ```dart
/// OreumMap(controller: c, height: 360, layers: [
///   PolylineLayer(polylines: casedLine(points, color: DayColors.courseDay(0))),
///   MarkerLayer(markers: zSorted(markers)),
/// ])
/// ```
class OreumMap extends StatefulWidget {
  const OreumMap({
    super.key,
    this.controller,
    this.layers = const [],
    this.initialCenter = jejuCenter,
    this.initialZoom = 10,
    this.initialFit,
    this.onTap,
    this.onLongPress,
    this.onViewportChanged,
    this.interactive = true,
    this.minZoom = 8,
    this.maxZoom = 19,
    this.height,
    this.radius = 12,
    this.satellite = false,
    this.overlays = const [],
    this.semanticLabel,
  });

  final OreumMapController? controller;
  final List<Widget> layers;
  final LatLng initialCenter;
  final double initialZoom;

  /// Points to fit on the first frame.
  final List<LatLng>? initialFit;
  final void Function(LatLng point)? onTap;
  final void Function(LatLng point)? onLongPress;

  /// Called on every camera change (idle sync for clustering).
  final ValueChanged<MapViewport>? onViewportChanged;
  final bool interactive;
  final double minZoom;
  final double maxZoom;

  /// Fixed height; null fills the parent.
  final double? height;
  final double radius;
  final bool satellite;

  /// Flutter widgets drawn above the map (WxCreditOverlay, buttons …).
  final List<Widget> overlays;
  final String? semanticLabel;

  @override
  State<OreumMap> createState() => _OreumMapState();
}

class _OreumMapState extends State<OreumMap> {
  OreumMapController? _own;
  OreumMapController get _c =>
      widget.controller ?? (_own ??= OreumMapController());

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final fit = widget.initialFit;
    final attribution = widget.satellite && MapTiles.satelliteUrl.isNotEmpty
        ? MapTiles.satelliteAttribution
        : MapTiles.attribution;
    Widget map = FlutterMap(
      mapController: _c.map,
      options: MapOptions(
        initialCenter: widget.initialCenter,
        initialZoom: widget.initialZoom,
        initialCameraFit: fit != null && fit.length >= 2
            ? CameraFit.coordinates(
                coordinates: fit,
                padding: const EdgeInsets.all(36),
                maxZoom: 16,
              )
            : null,
        minZoom: widget.minZoom,
        maxZoom: widget.maxZoom,
        backgroundColor: k.fill,
        interactionOptions: InteractionOptions(
          flags: widget.interactive
              ? InteractiveFlag.all & ~InteractiveFlag.rotate
              : InteractiveFlag.none,
        ),
        onMapReady: _c._onReady,
        onTap: widget.onTap == null ? null : (_, p) => widget.onTap!(p),
        onLongPress: widget.onLongPress == null
            ? null
            : (_, p) => widget.onLongPress!(p),
        onPositionChanged: widget.onViewportChanged == null
            ? null
            : (camera, _) => widget.onViewportChanged!(MapViewport.of(camera)),
      ),
      children: [
        MapTiles.layer(satellite: widget.satellite),
        ...widget.layers,
        RichAttributionWidget(
          alignment: AttributionAlignment.bottomRight,
          attributions: [
            TextSourceAttribution(
              attribution,
              onTap: MapTiles.attributionUrl.isEmpty
                  ? null
                  : () => launchUrl(
                      Uri.parse(MapTiles.attributionUrl),
                      mode: LaunchMode.externalApplication,
                    ),
            ),
          ],
        ),
      ],
    );
    map = ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: Stack(
        children: [
          Positioned.fill(child: map),
          ...widget.overlays,
        ],
      ),
    );
    if (widget.semanticLabel != null) {
      map = Semantics(label: widget.semanticLabel, child: map);
    }
    return widget.height == null
        ? map
        : SizedBox(height: widget.height, child: map);
  }
}

/// A road line with the web's white casing (7 px white @ .9 under the
/// 4 px coloured line). Straight/unknown legs: 2 px dashed at 60% opacity.
List<Polyline> casedLine(
  List<LatLng> points, {
  required Color color,
  bool road = true,
}) {
  if (points.length < 2) return const [];
  if (!road) {
    return [
      Polyline(
        points: points,
        strokeWidth: 2,
        color: color.withValues(alpha: .6),
        pattern: StrokePattern.dashed(segments: const [6, 4]),
      ),
    ];
  }
  return [
    Polyline(
      points: points,
      strokeWidth: 7,
      color: Colors.white.withValues(alpha: .9),
    ),
    Polyline(
      points: points,
      strokeWidth: 4,
      color: color.withValues(alpha: .95),
    ),
  ];
}

/// Access stub colour (slate-500) for walk-in legs.
const accessLegColor = Color(0xFF64748B);

/// A marker with a z-index; flutter_map paints markers in list order.
class ZMarker {
  const ZMarker(this.marker, this.z);
  final Marker marker;
  final int z;
}

/// Stable sort by z (higher on top) — the web's marker zIndex.
List<Marker> zSorted(List<ZMarker> markers) {
  final indexed = [for (var i = 0; i < markers.length; i++) (i, markers[i])];
  indexed.sort((a, b) {
    final c = a.$2.z.compareTo(b.$2.z);
    return c != 0 ? c : a.$1.compareTo(b.$1);
  });
  return [for (final e in indexed) e.$2.marker];
}
