/// Pixel-grid clusters (client/features/course/map-clusters.ts) — an exact
/// port: every visible record stays represented (coincident points too), the
/// grid cell starts at 56 px and grows ×1.7 until at most [max] groups remain
/// (one slot is kept for the selected place, which is never grouped).
library;

import 'dart:math' as math;

import '../../models/course_place.dart';

/// `{north, south, east, west}` (MapBounds).
class MapBounds {
  const MapBounds({
    required this.north,
    required this.south,
    required this.east,
    required this.west,
  });
  final double north, south, east, west;

  bool contains(double lat, double lon) =>
      lat >= south && lat <= north && lon >= west && lon <= east;
}

/// One map marker: a single place or a numbered group (PlaceCluster).
class PlaceCluster {
  const PlaceCluster(this.places, this.lat, this.lon);
  final List<CoursePlace> places;
  final double lat;
  final double lon;
  bool get single => places.length == 1;
}

/// CourseMap MAX_PINS.
const maxPins = 400;

/// clusterPlaces(places, zoom, selectedId, bounds?, max = 400).
List<PlaceCluster> clusterPlaces(
  List<CoursePlace> places,
  double zoom,
  String? selectedId, {
  MapBounds? bounds,
  int max = maxPins,
}) {
  final valid = places.where((p) => p.lat.isFinite && p.lon.isFinite).toList();
  CoursePlace? selected;
  for (final p in valid) {
    if (p.id == selectedId) {
      selected = p;
      break;
    }
  }
  final visible = valid
      .where(
        (p) =>
            p.id != selectedId &&
            (bounds == null || bounds.contains(p.lat, p.lon)),
      )
      .toList();
  final scale = 256 * math.pow(2, math.min(22, math.max(0, zoom))).toDouble();
  // Projected pixels do not depend on the cell size — compute them once.
  final xs = List<double>.filled(visible.length, 0);
  final ys = List<double>.filled(visible.length, 0);
  for (var i = 0; i < visible.length; i++) {
    final p = visible[i];
    final sin = math.sin(p.lat * math.pi / 180);
    xs[i] = (p.lon + 180) / 360 * scale;
    ys[i] = (0.5 - math.log((1 + sin) / (1 - sin)) / (4 * math.pi)) * scale;
  }
  final limit = math.max(1, max - (selected != null ? 1 : 0));
  var cell = 56.0;
  // Insertion-ordered like the JS Map.
  var groups = <String, List<CoursePlace>>{};
  do {
    groups = <String, List<CoursePlace>>{};
    for (var i = 0; i < visible.length; i++) {
      final key = '${(xs[i] / cell).floor()},${(ys[i] / cell).floor()}';
      (groups[key] ??= []).add(visible[i]);
    }
    cell *= 1.7;
  } while (groups.length > limit);
  final result = [
    for (final ps in groups.values)
      PlaceCluster(
        ps,
        ps.fold<double>(0, (s, p) => s + p.lat) / ps.length,
        ps.fold<double>(0, (s, p) => s + p.lon) / ps.length,
      ),
  ];
  if (selected != null) {
    result.add(PlaceCluster([selected], selected.lat, selected.lon));
  }
  return result;
}

/// Whether every place of a group sits on the same point (CourseMap: a tap
/// then opens the chooser instead of zooming).
bool sameSpot(PlaceCluster g) => g.places.every(
  (p) => (p.lat - g.lat).abs() < 0.00001 && (p.lon - g.lon).abs() < 0.00001,
);
