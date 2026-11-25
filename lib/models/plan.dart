/// 등반 플래너 일정 (POST /api/plan) — src/shared/types.ts Plan and friends.
///
/// Plans are large, nested and saved verbatim (POST /api/products), so each
/// model wraps the server map ([raw]) with typed getters instead of copying
/// fields. `toJson()` returns the original map, so nothing is lost.
library;

import 'json.dart';
import 'weather.dart';

/// 'rent' | 'bus'.
enum PlanTransport { rent, bus }

/// GET/POST travel leg between steps (Travel).
class Travel {
  const Travel(this.raw);
  final JsonMap raw;
  double get km => asDouble(raw['km']);
  double get min => asDouble(raw['min']);

  /// 'walk' | 'bus' | 'car'.
  String? get mode => asStringOrNull(raw['mode']);
  bool get road => asBool(raw['road']);

  /// 'kakao' | 'osrm'.
  String? get src => asStringOrNull(raw['src']);
  bool get predicted => asBool(raw['predicted']);
}

/// Opening-hours badge on a plan place.
class HoursBadge {
  const HoursBadge(this.raw);
  final JsonMap raw;

  /// 'closed' | 'confirmed' | 'nature' | 'unknown'.
  String get status => asString(raw['status'], 'unknown');
  String get today => asString(raw['today']);
  String? get weekly => asStringOrNull(raw['weekly']);
  String? get url => asStringOrNull(raw['url']);
}

/// A place inside a plan step (Place).
class PlanPlace {
  const PlanPlace(this.raw);
  final JsonMap raw;
  String? get id => asStringOrNull(raw['id']);
  String get name => asString(raw['name']);
  double get lat => asDouble(raw['lat'], double.nan);
  double get lon => asDouble(raw['lon'], double.nan);
  String? get kind => asStringOrNull(raw['kind']);
  double? get distKm => asDoubleOrNull(raw['dist_km']);
  String? get phone => asStringOrNull(raw['phone']);
  String? get web => asStringOrNull(raw['web']);
  HoursBadge? get hours =>
      raw['hours'] is Map ? HoursBadge(asMap(raw['hours'])) : null;
  double? get popularity => asDoubleOrNull(raw['popularity']);

  /// string | number | null on the wire.
  Object? get rating => raw['rating'];
  String? get kid => asStringOrNull(raw['kid']);
  String? get nid => asStringOrNull(raw['nid']);
  JsonMap? get price => asMapOrNull(raw['price']);
  int? get reviews => asIntOrNull(raw['reviews']);
}

/// Hike block of a plan step (HikeInfo).
class HikeInfo {
  const HikeInfo(this.raw);
  final JsonMap raw;
  String get start => asString(raw['start']);
  String? get summit => asStringOrNull(raw['summit']);
  String get end => asString(raw['end']);
  String? get goal => asStringOrNull(raw['goal']);

  /// {name, km, time} or null.
  JsonMap? get checkpoint => asMapOrNull(raw['checkpoint']);

  /// [{key,label,upMin,downMin,total,km,latestStart,notes}].
  List<JsonMap> get combos => asMaps(raw['combos']);
  String? get selected => asStringOrNull(raw['selected']);

  /// HikeTrail[] — the five main trails compared.
  List<JsonMap> get trails => asMaps(raw['trails']);
  List<JsonMap> get slope => asMaps(raw['slope']);
  SummitAssess? get weather => SummitAssess.fromJson(raw['weather']);
  DayWx? get weatherRaw => DayWx.fromJson(raw['weatherRaw']);
  HikeFieldInfo? get field =>
      raw['field'] is Map ? HikeFieldInfo(asMap(raw['field'])) : null;
}

/// On-site data for a hike (HikeFieldInfo): reservation, live trail status,
/// parking, bus, elevation profile, sections.
class HikeFieldInfo {
  const HikeFieldInfo(this.raw);
  final JsonMap raw;

  /// {trail,date,state,remain,capacity,checkedAt,other}; state is open | full |
  /// closed | today | past | notopen.
  JsonMap? get reservation => asMapOrNull(raw['reservation']);
  JsonMap? get reservationError => asMapOrNull(raw['reservationError']);

  /// {date, checkedAt, trails:[{trail,status,open}]}.
  JsonMap? get status => asMapOrNull(raw['status']);
  JsonMap? get parking => asMapOrNull(raw['parking']);

  /// {go, back:[], source, generated}.
  JsonMap? get bus => asMapOrNull(raw['bus']);

  /// HikeProfile & {down?} — pts are [km, elev] pairs.
  JsonMap? get profile => asMapOrNull(raw['profile']);

  /// HikeSection[] {name, km, elev, time, dir}.
  List<JsonMap> get sections => asMaps(raw['sections']);
}

/// One timetable step (Step).
class PlanStep {
  const PlanStep(this.raw);
  final JsonMap raw;
  String get type => asString(raw['type']);
  String get icon => asString(raw['icon']);
  String get title => asString(raw['title']);
  String? get desc => asStringOrNull(raw['desc']);
  List<String> get tips => asStrings(raw['tips']);
  List<PlanPlace> get alts => asMaps(raw['alts']).map(PlanPlace.new).toList();
  String? get olleId => asStringOrNull(raw['olleId']);
  HikeInfo? get hike =>
      raw['hike'] is Map ? HikeInfo(asMap(raw['hike'])) : null;

  /// StepChallenge (5-Peak stage) or null.
  JsonMap? get challenge => asMapOrNull(raw['challenge']);

  /// Booking search hints or null.
  JsonMap? get booking => asMapOrNull(raw['booking']);
  String? get wish => asStringOrNull(raw['wish']);
  String get time => asString(raw['time']);
  String get end => asString(raw['end']);
  double get dur => asDouble(raw['dur']);
  Travel get travel => Travel(asMap(raw['travel']));
  PlanPlace? get place =>
      raw['place'] is Map ? PlanPlace(asMap(raw['place'])) : null;

  /// {min, basis}.
  JsonMap? get wait => asMapOrNull(raw['wait']);

  /// {v, level, peakHour, quietHour, src}.
  JsonMap? get crowd => asMapOrNull(raw['crowd']);
}

/// Map line of a plan day (Line): coords is Pair[] or Pair[][].
class PlanLine {
  const PlanLine(this.raw);
  final JsonMap raw;

  /// 'olle' | 'trail'.
  String get kind => asString(raw['kind']);
  String get label => asString(raw['label']);

  /// Flattened into one or more polylines.
  List<List<({double lat, double lon})>> get polylines {
    final c = asList(raw['coords']);
    if (c.isNotEmpty &&
        c.first is List &&
        (c.first as List).isNotEmpty &&
        (c.first as List).first is List) {
      return c.map(asPairs).where((l) => l.isNotEmpty).toList();
    }
    final one = asPairs(c);
    return one.isEmpty ? const [] : [one];
  }
}

/// One plan day (PlanDay).
class PlanDay {
  const PlanDay(this.raw);
  final JsonMap raw;
  int get day => asInt(raw['day']);
  String get date => asString(raw['date']);
  String get title => asString(raw['title']);
  List<String> get zones => asStrings(raw['zones']);
  bool get isHike => asBool(raw['isHike']);
  JsonMap get weatherRaw => asMap(raw['weather']);
  SummitAssess? get summit => SummitAssess.fromJson(weatherRaw['summit']);
  DayWx? get summitRaw => DayWx.fromJson(weatherRaw['summitRaw']);
  CoastAssess? get coast => CoastAssess.fromJson(weatherRaw['coast']);
  DayWx? get coastRaw => DayWx.fromJson(weatherRaw['coastRaw']);
  String get weatherDesc => asString(weatherRaw['desc']);
  List<PlanStep> get steps => asMaps(raw['steps']).map(PlanStep.new).toList();
  List<({double lat, double lon})> get route => asPairs(raw['route']);
  List<PlanLine> get lines => asMaps(raw['lines']).map(PlanLine.new).toList();
  double get km => asDouble(raw['km']);

  /// DayStage[] {stage, courseId?, courseName, substitute}.
  List<JsonMap> get stages => asMaps(raw['stages']);
  List<({double lat, double lon})> get roadLine => asPairs(raw['roadLine']);
  String? get roadSource => asStringOrNull(raw['roadSource']);
}

/// Plan.request — the normalised request echoed by the server.
class PlanRequestEcho {
  const PlanRequestEcho(this.raw);
  final JsonMap raw;
  String get hub => asString(raw['hub']);
  String get startDate => asString(raw['startDate']);
  String get arrivalTime => asString(raw['arrivalTime']);
  String get departTime => asString(raw['departTime']);
  String get pace => asString(raw['pace']);
  String get weatherMode => asString(raw['weatherMode']);
  String get trailPref => asString(raw['trailPref']);
  String get hoursMode => asString(raw['hoursMode']);
  PlanTransport get transport =>
      enumByName(PlanTransport.values, raw['transport']) ?? PlanTransport.rent;
  List<String> get foods => asStrings(raw['foods']);
  List<String> get places => asStrings(raw['places']);
  int get guests => asInt(raw['guests'], 2);
  List<String> get stays => asStrings(raw['stays']);
  List<String> get stages => asStrings(raw['stages']);
}

/// POST /api/plan response (Plan).
class Plan {
  const Plan(this.raw);
  final JsonMap raw;

  /// {nights, label, days}.
  JsonMap get product => asMap(raw['product']);
  int get nights => asInt(product['nights']);
  int get dayCount => asInt(product['days']);
  String get productLabel => asString(product['label']);
  PlanRequestEcho get request => PlanRequestEcho(asMap(raw['request']));

  /// PlanChallenge or null.
  JsonMap? get challenge => asMapOrNull(raw['challenge']);

  /// Preference[] — how wishes were matched.
  List<JsonMap> get preferences => asMaps(raw['preferences']);

  /// {lat, lon, name}.
  JsonMap get hub => asMap(raw['hub']);
  JsonMap get summary => asMap(raw['summary']);
  String get title => asString(summary['title']);
  WxAttribution? get weatherAttribution =>
      WxAttribution.fromJson(summary['weatherAttribution']);

  /// {time, late, sleepH?}.
  JsonMap get arrival => asMap(raw['arrival']);
  List<PlanDay> get days => asMaps(raw['days']).map(PlanDay.new).toList();
  List<String> get warnings => asStrings(raw['warnings']);
  String? get planId => asStringOrNull(raw['planId']);

  static Plan? fromJson(Object? json) => json is Map ? Plan(asMap(json)) : null;
  JsonMap toJson() => raw;
}

/// POST /api/products saved product (SavedProduct).
class SavedProduct {
  const SavedProduct(this.raw);
  final JsonMap raw;
  int get id => asInt(raw['id']);
  String get title => asString(raw['title']);
  String get createdAt => asString(raw['createdAt']);
  JsonMap get product => asMap(raw['product']);
  PlanRequestEcho get request => PlanRequestEcho(asMap(raw['request']));
  JsonMap get summary => asMap(raw['summary']);
  Plan? get plan => Plan.fromJson(raw['plan']);
  static List<SavedProduct> listFrom(Object? json) =>
      asMaps(json).map(SavedProduct.new).toList();
  JsonMap toJson() => raw;
}
