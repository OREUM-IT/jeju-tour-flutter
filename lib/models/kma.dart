import 'dart:math' as math;

import 'course_place.dart' show LatLon;
import 'json.dart';
import 'weather.dart' show WxAttribution;

/// GET /api/kma/status.
class KmaStatus {
  const KmaStatus(this.raw);
  final JsonMap raw;
  bool get configured => asBool(raw['configured']);
  String get hub => asString(raw['hub']);
  String get note => asString(raw['note']);
}

/// 초단기실황 (5 km grid, on the hour). Missing values are null.
class KmaNcst {
  const KmaNcst(this.raw);
  final JsonMap raw;
  String get base => asString(raw['base']);
  double? get t1h => asDoubleOrNull(raw['t1h']);
  double? get rn1 => asDoubleOrNull(raw['rn1']);
  double? get reh => asDoubleOrNull(raw['reh']);
  double? get wsd => asDoubleOrNull(raw['wsd']);
  double? get vec => asDoubleOrNull(raw['vec']);
  int? get pty => asIntOrNull(raw['pty']);
  double? get uuu => asDoubleOrNull(raw['uuu']);
  double? get vvv => asDoubleOrNull(raw['vvv']);
}

/// 초단기예보 one hour. `rn1` is the original text ('강수없음'·'1mm 미만'…),
/// `rn1Mm` its lower bound in mm.
class KmaFcstHour {
  const KmaFcstHour(this.raw);
  final JsonMap raw;
  String get time => asString(raw['time']);
  double? get t1h => asDoubleOrNull(raw['t1h']);
  String get rn1 => asString(raw['rn1']);
  double get rn1Mm => asDouble(raw['rn1Mm']);
  int? get sky => asIntOrNull(raw['sky']);
  int? get pty => asIntOrNull(raw['pty']);
  double? get reh => asDoubleOrNull(raw['reh']);
  double? get wsd => asDoubleOrNull(raw['wsd']);
  double? get vec => asDoubleOrNull(raw['vec']);
  double? get lgt => asDoubleOrNull(raw['lgt']);
}

/// Elevation-adjusted values at the viewer's point (KmaDerived).
class KmaDerived {
  const KmaDerived(this.raw);
  final JsonMap raw;
  double? get elev => asDoubleOrNull(raw['elev']);
  double? get pointElev => asDoubleOrNull(raw['pointElev']);
  double get dz => asDouble(raw['dz']);
  double get cellT => asDouble(raw['cellT']);
  double? get td => asDoubleOrNull(raw['td']);
  double? get rh => asDoubleOrNull(raw['rh']);
  double? get dewdep => asDoubleOrNull(raw['dewdep']);
  double? get lclAlt => asDoubleOrNull(raw['lclAlt']);
  double get apparent => asDouble(raw['apparent']);
  double get apparentDiff => asDouble(raw['apparentDiff']);
  bool get fogPossible => asBool(raw['fogPossible']);
  bool get inCloud => asBool(raw['inCloud']);
  String get formula => asString(raw['formula']);
  String? get basis => asStringOrNull(raw['basis']);
}

/// GET /api/kma/now?lat&lon.
class KmaNow {
  const KmaNow(this.raw);
  final JsonMap raw;
  JsonMap get point => asMap(raw['point']);
  KmaNcst? get ncst => raw['ncst'] is Map ? KmaNcst(asMap(raw['ncst'])) : null;
  String? get fcstBase =>
      raw['fcst'] is Map ? asString(asMap(raw['fcst'])['base']) : null;
  List<KmaFcstHour> get hours => raw['fcst'] is Map
      ? asMaps(asMap(raw['fcst'])['hours']).map(KmaFcstHour.new).toList()
      : const [];
  KmaDerived? get derived =>
      raw['derived'] is Map ? KmaDerived(asMap(raw['derived'])) : null;
  List<String> get errors => asStrings(raw['errors']);
  String get fetchedAt => asString(raw['fetchedAt']);
  WxAttribution? get attribution => WxAttribution.fromJson(raw['attribution']);
}

/// One AWS minute observation.
class KmaAwsObs {
  const KmaAwsObs(this.raw);
  final JsonMap raw;
  String get tm => asString(raw['tm']);
  double? get ta => asDoubleOrNull(raw['ta']);
  double? get td => asDoubleOrNull(raw['td']);
  double? get hm => asDoubleOrNull(raw['hm']);
  double? get ws10 => asDoubleOrNull(raw['ws10']);
  double? get wd10 => asDoubleOrNull(raw['wd10']);
  double? get wsGust => asDoubleOrNull(raw['wsGust']);
  double? get rn15 => asDoubleOrNull(raw['rn15']);
  double? get rn60 => asDoubleOrNull(raw['rn60']);
  double? get rn12h => asDoubleOrNull(raw['rn12h']);
  double? get rnDay => asDoubleOrNull(raw['rnDay']);
  double? get pa => asDoubleOrNull(raw['pa']);
  double? get ps => asDoubleOrNull(raw['ps']);
  bool? get raining => asBoolOrNull(raw['raining']);

  /// wx-credit hasObsValue — at least one value present.
  bool get hasValue =>
      [
        ta,
        td,
        hm,
        ws10,
        wd10,
        wsGust,
        rn15,
        rn60,
        rn12h,
        rnDay,
        pa,
        ps,
      ].any((v) => v != null) ||
      raining != null;
}

/// An AWS/SFC station with its latest observation.
class KmaAwsStation {
  const KmaAwsStation(this.raw);
  final JsonMap raw;
  int get stn => asInt(raw['stn']);
  String get kind => asString(raw['kind']);
  String get name => asString(raw['name']);
  double get lat => asDouble(raw['lat']);
  double get lon => asDouble(raw['lon']);
  double get elev => asDouble(raw['elev']);
  KmaAwsObs? get obs => raw['obs'] is Map ? KmaAwsObs(asMap(raw['obs'])) : null;
}

/// GET /api/kma/aws — latest minute observations of 42 Jeju stations.
class KmaAws {
  const KmaAws(this.raw);
  final JsonMap raw;
  String? get tm => asStringOrNull(raw['tm']);
  List<KmaAwsStation> get stations =>
      asMaps(raw['stations']).map(KmaAwsStation.new).toList();
  String get fetchedAt => asString(raw['fetchedAt']);
  String? get error => asStringOrNull(raw['error']);
  WxAttribution? get attribution => WxAttribution.fromJson(raw['attribution']);
}

class KmaWarning {
  const KmaWarning(this.raw);
  final JsonMap raw;
  List<String> get fields => asStrings(raw['fields']);
  Map<String, String> get byName => asStringMap(raw['byName']);
  String? get warning => asStringOrNull(raw['warning']);
  String? get level => asStringOrNull(raw['level']);
  String? get region => asStringOrNull(raw['region']);
}

/// GET /api/kma/warnings — status 'ok' | 'not_authorized' | 'error' | 'no_key'.
class KmaWarnings {
  const KmaWarnings(this.raw);
  final JsonMap raw;
  String get status => asString(raw['status']);
  String get message => asString(raw['message']);
  List<KmaWarning> get jeju => asMaps(raw['jeju']).map(KmaWarning.new).toList();
  String get checkedAt => asString(raw['checkedAt']);
  WxAttribution? get attribution => WxAttribution.fromJson(raw['attribution']);
}

/// A nearby mountain AWS reading (shared/weather.ts NearAws).
class NearAws {
  const NearAws(this.station, this.ta, this.km, this.dz, this.atElev);
  final KmaAwsStation station;
  final double ta;
  final double km;
  final int dz;

  /// Observation lapse-rate corrected (6.5 ℃/km) to the query elevation.
  final double atElev;
}

const nearAwsKm = 3.0;
const nearAwsDz = 400.0;

double _round1(double v) => jsRound(v * 10) / 10;

/// shared/weather.ts nearMountainAws — the mountain AWS within 3 km and 400 m
/// elevation of [pos]; the lowest `km + |dz|/150` wins.
NearAws? nearMountainAws(
  LatLon pos,
  double? elev,
  List<KmaAwsStation> stations,
  List<int> mountainIds,
) {
  if (elev == null || !elev.isFinite) return null;
  NearAws? best;
  var bestScore = double.infinity;
  for (final s in stations) {
    final ta = s.obs?.ta;
    if (!mountainIds.contains(s.stn) || ta == null) continue;
    final dx =
        (pos.lon - s.lon) *
        111.32 *
        math.cos(((pos.lat + s.lat) / 2) * math.pi / 180);
    final dy = (pos.lat - s.lat) * 111.32;
    final km = math.sqrt(dx * dx + dy * dy);
    final dz = elev - s.elev;
    if (km > nearAwsKm || dz.abs() > nearAwsDz) continue;
    final score = km + dz.abs() / 150;
    if (score < bestScore) {
      bestScore = score;
      best = NearAws(
        s,
        ta,
        _round1(km),
        jsRound(dz),
        _round1(ta - 0.0065 * dz),
      );
    }
  }
  return best;
}
