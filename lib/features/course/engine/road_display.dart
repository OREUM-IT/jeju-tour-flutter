import 'dart:math' as math;

import '../../../models/course_place.dart';
import 'course_leg.dart';
import 'schedule.dart';

/// 'road' | 'access' | 'estimate'.
enum RouteKind { road, access, estimate }

class RouteLine {
  const RouteLine(this.path, this.kind);
  final List<Pair> path;
  final RouteKind kind;
}

Pair _point(LatLon p) => (p.lat, p.lon);
bool _separated(Pair a, Pair b) =>
    math.sqrt(math.pow(a.$1 - b.$1, 2) + math.pow((a.$2 - b.$2) * 0.835, 2)) >
    0.000025;

/// road-display.ts routeLines — keep the routing geometry intact; POI-to-road
/// gaps are access connectors, not driving roads.
List<RouteLine> routeLines(LatLon from, LatLon to, Leg leg) {
  final a = _point(from), b = _point(to);
  final path = leg.path;
  if (!leg.road || path == null || path.length < 2) {
    return [
      RouteLine([a, b], RouteKind.estimate),
    ];
  }
  final lines = [RouteLine(path, RouteKind.road)];
  if (_separated(a, path.first)) {
    lines.add(RouteLine([a, path.first], RouteKind.access));
  }
  if (_separated(path.last, b)) {
    lines.add(RouteLine([path.last, b], RouteKind.access));
  }
  return lines;
}
