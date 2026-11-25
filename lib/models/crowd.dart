import '../core/kst.dart';
import 'json.dart';

/// GET /api/course/crowd — 관광지 집중률 예측 (한국관광공사).
/// `places[id][i]` = rate (%) on `start + i` days.
class CrowdForecast {
  const CrowdForecast({
    required this.ok,
    this.stale = false,
    this.at,
    this.start,
    this.src = '',
    this.places = const {},
  });
  final bool ok;
  final bool stale;
  final String? at;
  final String? start;
  final String src;
  final Map<String, List<double?>> places;

  factory CrowdForecast.fromJson(Object? json) {
    final m = asMap(json);
    return CrowdForecast(
      ok: asBool(m['ok']),
      stale: asBool(m['stale']),
      at: asStringOrNull(m['at']),
      start: asStringOrNull(m['start']),
      src: asString(m['src']),
      places: {
        for (final e in asMap(m['places']).entries)
          e.key: asList(e.value).map(asDoubleOrNull).toList(),
      },
    );
  }

  /// crowdOn — rate and level for a place on a date, or null.
  ({double rate, CrowdLevel level})? on(String placeId, String date) {
    final rate = forecastRate(start, places[placeId], date);
    return rate == null ? null : (rate: rate, level: crowdLevel(rate));
  }
}

/// '여유' | '보통' | '혼잡' (i18n keys in [CrowdLevel.label]).
enum CrowdLevel {
  quiet('여유'),
  normal('보통'),
  busy('혼잡');

  const CrowdLevel(this.label);
  final String label;
}

/// crowd.tsx crowdLevel (same thresholds as the server).
CrowdLevel crowdLevel(double rate) => rate >= 60
    ? CrowdLevel.busy
    : rate >= 30
    ? CrowdLevel.normal
    : CrowdLevel.quiet;

/// crowd-policy.ts validRate.
bool validRate(Object? v) => v is num && v.isFinite && v >= 0 && v <= 100;

/// crowd-policy.ts forecastRate.
double? forecastRate(String? start, List<double?>? values, String date) {
  if (start == null || !Kst.isIsoDate(start) || !Kst.isIsoDate(date)) {
    return null;
  }
  final i = Kst.daysBetween(start, date);
  if (values == null || i < 0 || i >= values.length) return null;
  final v = values[i];
  return validRate(v) ? v : null;
}
