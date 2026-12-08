/// 챌린지 · 단독 인증 DTOs (src/shared/types.ts — 완봉 인증 · 5-Peak 챌린지).
/// Tolerant wrappers over the JSON map like lib/models.
library;

import 'package:latlong2/latlong.dart';

import '../../models/json.dart';

typedef Pair = ({double lat, double lon});

LatLng ll(Pair p) => LatLng(p.lat, p.lon);

/// CheckResult.
enum CheckResult { pass, review, fail, info }

/// Check — one verification row.
class Check {
  const Check(this.raw);
  final JsonMap raw;
  String get key => asString(raw['key']);
  String get label => asString(raw['label']);
  CheckResult get result =>
      enumByName(CheckResult.values, raw['result']) ?? CheckResult.info;
  String get detail => asString(raw['detail']);
  static List<Check> list(Object? v) => asMaps(v).map(Check.new).toList();
}

/// CertStatus.
enum CertStatus { verified, review, rejected, demo }

/// CertPoint — 인증 지점 (반경 안 통과, 검토 반경 안 검토).
class CertPoint {
  const CertPoint(this.raw);
  final JsonMap raw;
  String? get id => asStringOrNull(raw['id']);
  String get name => asString(raw['name']);
  double get lat => asDouble(raw['lat']);
  double get lon => asDouble(raw['lon']);
  double get radius => asDouble(raw['radius']);
  double get reviewRadius => asDouble(raw['reviewRadius']);
  double get elev => asDouble(raw['elev']);
  bool get summit => asBool(raw['summit']);
  bool get approx => asBool(raw['approx']);
  LatLng get latLng => LatLng(lat, lon);

  CertPoint copyWith({double? lat, double? lon, double? elev, String? name}) =>
      CertPoint({
        ...raw,
        'lat': ?lat,
        'lon': ?lon,
        'elev': ?elev,
        'name': ?name,
      });
}

/// ChallengeCourse.
class ChallengeCourse {
  const ChallengeCourse(this.raw);
  final JsonMap raw;
  String get id => asString(raw['id']);

  /// StageId or null (기타 탐방로).
  String? get stage => asStringOrNull(raw['stage']);
  String get group => asString(raw['group']);
  String get name => asString(raw['name']);
  CertPoint get start => CertPoint(asMap(raw['start']));
  CertPoint get end => CertPoint(asMap(raw['end']));
  num get km => raw['km'] is num ? raw['km'] as num : 0;
  int get stdMin => asInt(raw['stdMin']);
  int get minMin => asInt(raw['minMin']);
  int get limitMin => asInt(raw['limitMin']);
  bool get approxLine => asBool(raw['approxLine']);
  String? get note => asText(raw['note']);
  static ChallengeCourse? of(Object? v) =>
      v is Map ? ChallengeCourse(asMap(v)) : null;
}

/// OlleNotice.
class OlleNotice {
  const OlleNotice(this.raw);
  final JsonMap raw;
  String get id => '${raw['id']}';
  String get title => asString(raw['title']);
  String get date => asString(raw['date']);
  String get url => asString(raw['url']);
}

/// GET /challenge/courses/:id — course + lines (+ notices for 올레).
class CourseDetail {
  const CourseDetail(this.raw);
  final JsonMap raw;
  String get id => asString(raw['id']);
  List<List<Pair>> get lines => asList(raw['lines']).map(asPairs).toList();
  List<OlleNotice> get notices =>
      asMaps(raw['notices']).map(OlleNotice.new).toList();
}

/// Tier of ChallengeMeta.tiers.
class TierInfo {
  const TierInfo(this.id, this.raw);
  final String id;
  final JsonMap raw;
  String get label => asString(raw['label']);
  String get icon => asString(raw['icon']);
  double? get f => asDoubleOrNull(raw['f']);
}

/// GET /challenge/meta.
class ChallengeMeta {
  const ChallengeMeta(this.raw);
  final JsonMap raw;
  List<TierInfo> get tiers => [
    for (final e in asMap(raw['tiers']).entries)
      if (e.value is Map) TierInfo(e.key, asMap(e.value)),
  ];
  List<String> get weatherReasons => asStrings(raw['weatherReasons']);
  List<ChallengeCourse> get courses =>
      asMaps(raw['courses']).map(ChallengeCourse.new).toList();
}

/// ChLeg (+ photoUrl).
class ChLeg {
  const ChLeg(this.raw);
  final JsonMap raw;
  String get at => asString(raw['at']);
  String get kst => asString(raw['kst']);
  List<Check> get checks => Check.list(raw['checks']);
  String? get photoUrl => asText(raw['photoUrl']);
  static ChLeg? of(Object? v) => v is Map ? ChLeg(asMap(v)) : null;
}

/// WeatherObs.
class WeatherObs {
  const WeatherObs(this.raw);
  final JsonMap raw;
  String? get time => asStringOrNull(raw['time']);
  num? get temp => raw['temp'] is num ? raw['temp'] as num : null;
  num get precip => raw['precip'] is num ? raw['precip'] as num : 0;
  num get wind => raw['wind'] is num ? raw['wind'] as num : 0;
  bool get simulated => asBool(raw['simulated']);
  String? get source => asText(raw['source']);
}

/// WeatherEntry (+ photoUrl).
class WeatherEntry {
  const WeatherEntry(this.raw);
  final JsonMap raw;
  String get kst => asString(raw['kst']);
  String get reason => asString(raw['reason']);
  String get note => asString(raw['note']);
  bool get hasPosition => asBool(raw['hasPosition']);
  num? get elev => raw['elev'] is num ? raw['elev'] as num : null;
  WeatherObs? get observed =>
      raw['observed'] is Map ? WeatherObs(asMap(raw['observed'])) : null;
  List<String> get autoReasons => asStrings(asMap(raw['auto'])['reasons']);
  String? get summitLabel => asText(asMapOrNull(raw['summitToday'])?['label']);
  bool get abort => asBool(raw['abort']);
  JsonMap get progress => asMap(raw['progress']);
  bool get offCourse => asBool(progress['offCourse']);
  Object? get remainKm => progress['remainKm'];

  /// confirmed | review | rejected.
  String get status => asString(raw['status'], 'review');
  String? get photoUrl => asText(raw['photoUrl']);
}

/// Badge.
class ChBadge {
  const ChBadge(this.raw);
  final JsonMap raw;
  String get tier => asString(raw['tier']);
  String get label => asString(raw['label']);
}

/// ChSessionPublic.
class ChSession {
  const ChSession(this.raw);
  final JsonMap raw;
  int get id => asInt(raw['id']);
  String get nickname => asString(raw['nickname']);
  String get courseId => asString(raw['courseId']);
  String? get stage => asStringOrNull(raw['stage']);
  String get courseName => asString(raw['courseName']);
  bool get demo => asBool(raw['demo']);

  /// ChStatus.
  String get status => asString(raw['status']);
  String get statusLabel => asString(raw['statusLabel']);
  ChallengeCourse? get course => ChallengeCourse.of(raw['course']);
  int? get elapsedNow => asIntOrNull(raw['elapsedNow']);
  int? get elapsedMin => asIntOrNull(raw['elapsedMin']);
  bool get attachedToActive => asBool(raw['attachedToActive']);
  ChLeg? get start => ChLeg.of(raw['start']);
  ChLeg? get end => ChLeg.of(raw['end']);
  ChBadge? get badge =>
      raw['badge'] is Map ? ChBadge(asMap(raw['badge'])) : null;
  bool get limitWaived => asBool(raw['limitWaived']);

  /// `legacy?: true` — a session from before authors were stored (owner
  /// null on the server): nobody's, so anyone may still finish it on the
  /// Jeju day it started (record_access.dart canContinue).
  bool get legacy => raw['legacy'] == true;
  List<WeatherEntry> get weather =>
      asMaps(raw['weather']).map(WeatherEntry.new).toList();
  static ChSession? of(Object? v) => v is Map ? ChSession(asMap(v)) : null;
  static List<ChSession> list(Object? v) =>
      asMaps(v).map(ChSession.new).toList();
}

/// The record lists of [RecordAccess] (`Exclude<keyof RecordAccess, 'admin'>`
/// — client/lib/record-access.ts RecordKind).
enum RecordKind { certs, sessions, routes }

/// RecordAccess — GET /records/access: what differs per viewer. The ids are
/// the records this viewer left (this device's owner cookie or the signed-in
/// account), within the recent records the lists show. [admin],
/// [RecordKind.certs] and [RecordKind.routes] mirror the web's type and are
/// read, but no screen uses them yet (no review or delete-my-record screens,
/// routes stay on the device).
class RecordAccess {
  const RecordAccess(this.raw);
  final JsonMap raw;
  bool get admin => asBool(raw['admin']);
  Set<int> ids(RecordKind kind) => {
    for (final v in asList(raw[kind.name]))
      if (v is num && v.isFinite) v.round(),
  };
  static RecordAccess? of(Object? v) =>
      v is Map ? RecordAccess(asMap(v)) : null;
}

/// HallRec.
class HallRec {
  const HallRec(this.raw);
  final JsonMap raw;
  String get tier => asString(raw['tier']);
  String get icon => asString(raw['icon']);
  String get courseName => asString(raw['courseName']);
  int? get elapsedMin => asIntOrNull(raw['elapsedMin']);
}

/// HallEntry.
class HallEntry {
  const HallEntry(this.raw);
  final JsonMap raw;
  String get nickname => asString(raw['nickname']);
  Map<String, HallRec> get stages => {
    for (final e in asMap(raw['stages']).entries)
      if (e.value is Map) e.key: HallRec(asMap(e.value)),
  };
  Map<String, HallRec> get trails => {
    for (final e in asMap(raw['trails']).entries)
      if (e.value is Map) e.key: HallRec(asMap(e.value)),
  };
  int get safety => asInt(raw['safety']);
  int get maxElev => asInt(raw['maxElev']);
  int get stageCount => asInt(raw['stageCount']);
  bool get completed => asBool(raw['completed']);
  static List<HallEntry> list(Object? v) =>
      asMaps(v).map(HallEntry.new).toList();
}

/// CertTarget.
class CertTarget {
  const CertTarget(this.raw);
  final JsonMap raw;
  String get id => asString(raw['id']);
  String get name => asString(raw['name']);
  double get lat => asDouble(raw['lat']);
  double get lon => asDouble(raw['lon']);
  double get elev => asDouble(raw['elev']);
  double get radius => asDouble(raw['radius']);
  double get reviewRadius => asDouble(raw['reviewRadius']);
  List<String> get routes => asStrings(raw['routes']);
  static List<CertTarget> list(Object? v) =>
      asMaps(v).map(CertTarget.new).toList();
}

/// CertPublic.
class CertPublic {
  const CertPublic(this.raw);
  final JsonMap raw;
  int get id => asInt(raw['id']);
  String get certNo => asString(raw['certNo']);
  String get nickname => asString(raw['nickname']);
  String get targetName => asString(raw['targetName']);
  String? get route => asText(raw['route']);
  String get submittedAt => asString(raw['submittedAt']);
  CertStatus get status =>
      enumByName(CertStatus.values, raw['status']) ?? CertStatus.review;
  num get distanceM => raw['distance_m'] is num ? raw['distance_m'] as num : 0;
  List<Check> get checks => Check.list(raw['checks']);
  String? get photoUrl => asText(raw['photoUrl']);
  static CertPublic? of(Object? v) => v is Map ? CertPublic(asMap(v)) : null;
  static List<CertPublic> list(Object? v) =>
      asMaps(v).map(CertPublic.new).toList();
}

/// A GPS fix (cert/CertMap.tsx GeoPos). [time] is epoch ms.
class GeoPos {
  const GeoPos({
    required this.lat,
    required this.lon,
    this.accuracy,
    this.altitude,
    required this.time,
    this.demo = false,
  });
  final double lat, lon;
  final double? accuracy, altitude;
  final int time;
  final bool demo;
  LatLng get latLng => LatLng(lat, lon);
  GeoPos withoutAltitude() =>
      GeoPos(lat: lat, lon: lon, accuracy: accuracy, time: time, demo: demo);
}
