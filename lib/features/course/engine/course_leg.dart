import '../../../models/json.dart';

/// A [lat, lon] pair (types.ts Pair).
typedef Pair = (double, double);

/// GET /api/course/leg (src/shared/types.ts CourseLeg) — a road leg from
/// Kakao Mobility or OSRM.
class CourseLeg {
  const CourseLeg({
    required this.km,
    required this.min,
    this.path = const [],
    this.provider,
    this.trafficApplied = false,
    this.fetchedAt,
    this.trafficSegments,
    this.predicted = false,
    this.departure,
    this.fallbackReason,
  });

  final double km;
  final double min;
  final List<Pair> path;

  /// 'kakao' | 'osrm'.
  final String? provider;
  final bool trafficApplied;
  final String? fetchedAt;
  final int? trafficSegments;

  /// Kakao future-departure prediction; [departure] is that KST
  /// yyyyMMddHHmm (10-minute steps).
  final bool predicted;
  final String? departure;
  final String? fallbackReason;

  factory CourseLeg.fromJson(Object? json) {
    final m = asMap(json);
    final path = <Pair>[];
    for (final p in asList(m['path'])) {
      final xs = asList(p);
      if (xs.length >= 2 && xs[0] is num && xs[1] is num) {
        path.add(((xs[0] as num).toDouble(), (xs[1] as num).toDouble()));
      }
    }
    return CourseLeg(
      km: asDouble(m['km']),
      min: asDouble(m['min']),
      path: path,
      provider: asStringOrNull(m['provider']),
      trafficApplied: asBool(m['trafficApplied']),
      fetchedAt: asStringOrNull(m['fetchedAt']),
      trafficSegments: asIntOrNull(m['trafficSegments']),
      predicted: asBool(m['predicted']),
      departure: asStringOrNull(m['departure']),
      fallbackReason: asStringOrNull(m['fallbackReason']),
    );
  }
}
