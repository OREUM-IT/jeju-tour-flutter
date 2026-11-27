/// Local weather rules shared by the home board and 실시간 기상
/// (client/features/weather/local-weather.ts). Pure Dart; times are epoch ms.
library;

import '../../models/kma.dart';
import 'kma_stations.dart';

enum StationGroup { coast, inland, mountain }

/// coast · inland (≥150 m) · mountain (MOUNTAIN_STNS).
StationGroup stationGroup(KmaAwsStation s) => mountainStns.contains(s.stn)
    ? StationGroup.mountain
    : s.elev >= 150
    ? StationGroup.inland
    : StationGroup.coast;

final _stamp12 = RegExp(r'^\d{12}$');

/// KMA time 'yyyyMMddHHmm' (KST) → epoch ms; null when unreadable.
int? kmaTimeMs(String? stamp) {
  if (stamp == null || !_stamp12.hasMatch(stamp)) return null;
  int p(int a, int b) => int.parse(stamp.substring(a, b));
  return DateTime.utc(
    p(0, 4),
    p(4, 6),
    p(6, 8),
    p(8, 10),
    p(10, 12),
  ).subtract(const Duration(hours: 9)).millisecondsSinceEpoch;
}

int nowMs() => DateTime.now().millisecondsSinceEpoch;

const _min = 60 * 1000;

/// An observation from the last 20 minutes (5 min of clock skew allowed).
bool freshObs(KmaAwsStation s, [int? now]) {
  final at = kmaTimeMs(s.obs?.tm);
  if (at == null) return false;
  final d = (now ?? nowMs()) - at;
  return d >= -5 * _min && d <= 20 * _min;
}

/// JS `n.toFixed(digits)` with '-0' shown as '0'; '–' when missing.
String reading(num? n, [int digits = 1]) {
  if (n == null || !n.isFinite) return '–';
  final s = n.toDouble().toStringAsFixed(digits);
  return RegExp(r'^-0(\.0+)?$').hasMatch(s) ? s.substring(1) : s;
}

enum SkyKind { sun, cloudy, cloud, rain, snow, unknown }

/// LocalWeatherSymbol SKY_LABEL (i18n keys).
const Map<SkyKind, String> skyLabel = {
  SkyKind.sun: '맑음',
  SkyKind.cloudy: '구름많음',
  SkyKind.cloud: '흐림',
  SkyKind.rain: '강수',
  SkyKind.snow: '눈 또는 비/눈',
  SkyKind.unknown: '하늘상태 자료 없음',
};

/// Daily WMO weather code → sky.
SkyKind dailySky(num? code) {
  if (code == null || !code.isFinite) return SkyKind.unknown;
  if (code == 0) return SkyKind.sun;
  if (code <= 2) return SkyKind.cloudy;
  if (code <= 48) return SkyKind.cloud;
  if ((code >= 71 && code <= 77) || code == 85 || code == 86) {
    return SkyKind.snow;
  }
  return SkyKind.rain;
}

/// The 초단기예보 hour within an hour of [now] (nearest; later on ties), only
/// while the forecast base is under 3 h old.
KmaFcstHour? localForecastHour(KmaNow? data, [int? now]) {
  final t = now ?? nowMs();
  final base = kmaTimeMs(data?.fcstBase);
  if (base == null || t - base < -5 * _min || t - base >= 180 * _min) {
    return null;
  }
  int dist(KmaFcstHour h) {
    final at = kmaTimeMs(h.time);
    return at == null ? 1 << 62 : (at - t).abs();
  }

  final hours = data!.hours.where((h) {
    final at = kmaTimeMs(h.time);
    return at != null && (at - t).abs() <= 60 * _min;
  }).toList();
  if (hours.isEmpty) return null;
  hours.sort((a, b) {
    final d = dist(a) - dist(b);
    if (d != 0) return d;
    return (kmaTimeMs(b.time) ?? 0) - (kmaTimeMs(a.time) ?? 0);
  });
  return hours.first;
}

/// The pin icon: a fresh raining AWS reading wins, then the forecast hour's
/// precipitation type, then its sky; otherwise unknown (a dry sensor says
/// nothing about cloud cover).
SkyKind localSky(KmaAwsStation station, KmaNow? data, [int? now]) {
  final t = now ?? nowMs();
  final hour = localForecastHour(data, t);
  if (freshObs(station, t) && station.obs?.raining == true) return SkyKind.rain;
  final pty = hour?.pty;
  if (pty != null && pty > 0) {
    return const [2, 3, 6, 7].contains(pty) ? SkyKind.snow : SkyKind.rain;
  }
  return switch (hour?.sky) {
    1 => SkyKind.sun,
    3 => SkyKind.cloudy,
    4 => SkyKind.cloud,
    _ => SkyKind.unknown,
  };
}

class Extremes {
  const Extremes(this.count, this.warm, this.cold, this.rain, this.wind);
  final int count;
  final KmaAwsStation? warm, cold, rain, wind;
}

/// Warmest · coldest · wettest · windiest among fresh observations.
Extremes extremes(List<KmaAwsStation> stations, [int? now]) {
  final t = now ?? nowMs();
  final fresh = stations.where((s) => freshObs(s, t)).toList();
  KmaAwsStation? ranked(double? Function(KmaAwsObs o) key, bool descending) {
    final list = fresh.where((s) => key(s.obs!) != null).toList();
    if (list.isEmpty) return null;
    // Stable like Array.prototype.sort.
    final indexed = [for (var i = 0; i < list.length; i++) (i, list[i])];
    indexed.sort((a, b) {
      final d = (key(a.$2.obs!)! - key(b.$2.obs!)!) * (descending ? -1 : 1);
      return d != 0 ? d.sign.toInt() : a.$1 - b.$1;
    });
    return indexed.first.$2;
  }

  return Extremes(
    fresh.length,
    ranked((o) => o.ta, true),
    ranked((o) => o.ta, false),
    ranked((o) => o.rn60, true),
    ranked((o) => o.ws10, true),
  );
}
