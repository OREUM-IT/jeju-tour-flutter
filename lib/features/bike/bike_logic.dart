/// 🚲 제주환상자전거길 화면 도우미 (bike/bike.ts) — DTOs, 일정 나누기
/// (splitDays), 예상 시간, 가까운 인증센터, 스탬프 상태 and the device
/// stamp mirror `bike-stamps`. Pure Dart.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

import '../../models/json.dart';
import '../../ui/containers.dart' show BadgeTone;
import '../challenge/checkin.dart' show havM;
import '../challenge/models.dart' show CertPoint, CertStatus, Check, Pair;

/// 예상 시간 기준 — 짐 실은 여행 자전거 시속 15km.
const rideKmh = 15;
int rideMin(num km) => (km / rideKmh * 60).round();

enum FacKind { toilet, water, pump }

const fac = {
  FacKind.toilet: ('화장실', '🚻'),
  FacKind.water: ('급수대', '🚰'),
  FacKind.pump: ('공기주입기', '💨'),
};

/// 지도 켜고 끄는 층.
enum BikeLayer { toilet, water, pump, rental, storage, links }

const layerIcon = {
  BikeLayer.toilet: '🚻',
  BikeLayer.water: '🚰',
  BikeLayer.pump: '💨',
  BikeLayer.rental: '🚲',
  BikeLayer.storage: '🅿️',
  BikeLayer.links: '',
};
const layerLabel = {
  BikeLayer.toilet: '화장실',
  BikeLayer.water: '급수대',
  BikeLayer.pump: '공기주입기',
  BikeLayer.rental: '공공 대여소',
  BikeLayer.storage: '보관소',
  BikeLayer.links: '연계 자전거길',
};

Map<FacKind, int> _facCounts(Object? v) {
  final m = asMap(v);
  return {for (final k in FacKind.values) k: asInt(m[k.name])};
}

class BikeCenter {
  const BikeCenter(this.raw);
  final JsonMap raw;
  String get id => asString(raw['id']);
  String get name => asString(raw['name']);
  double get lat => asDouble(raw['lat']);
  double get lon => asDouble(raw['lon']);
  num get officialKm => raw['officialKm'] is num ? raw['officialKm'] as num : 0;
  int get order => asInt(raw['order']);
}

class BikeSection {
  const BikeSection(this.raw);
  final JsonMap raw;
  String get id => asString(raw['id']);
  String get from => asString(raw['from']);
  String get to => asString(raw['to']);
  String get fromId => asString(raw['fromId']);
  String get toId => asString(raw['toId']);
  num get km => raw['km'] is num ? raw['km'] as num : 0;
  num get officialKm => raw['officialKm'] is num ? raw['officialKm'] as num : 0;
  int get upM => asInt(raw['upM']);
  int get downM => asInt(raw['downM']);
  int get topM => asInt(raw['topM']);
  List<Pair> get line => asPairs(raw['line']);
  Map<FacKind, int> get facilities => _facCounts(raw['facilities']);
}

class BikeFacility {
  const BikeFacility(this.raw);
  final JsonMap raw;
  FacKind? get kind => enumByName(FacKind.values, raw['kind']);
  double get lat => asDouble(raw['lat']);
  double get lon => asDouble(raw['lon']);
}

class BikeLink {
  const BikeLink(this.raw);
  final JsonMap raw;
  int get code => asInt(raw['code']);
  String get name => asString(raw['name']);
  num get km => raw['km'] is num ? raw['km'] as num : 0;
  List<Pair> get line => asPairs(raw['line']);
}

class BikeSpot {
  const BikeSpot(this.raw);
  final JsonMap raw;
  String get id => asString(raw['id']);
  String get kind => asString(raw['kind']);
  String get name => asString(raw['name']);
  String get addr => asString(raw['addr']);
  double get lat => asDouble(raw['lat']);
  double get lon => asDouble(raw['lon']);
  num get offM => raw['offM'] is num ? raw['offM'] as num : 0;
  String get center => asString(raw['center']);
  num get centerM => raw['centerM'] is num ? raw['centerM'] as num : 0;
  bool get air => asBool(raw['air']);
  bool get repair => asBool(raw['repair']);
  String? get phone => asText(raw['phone']);
  String? get org => asText(raw['org']);
  String? get asOf => asText(raw['asOf']);
  int? get count => asIntOrNull(raw['count']);
  String? get hours => asText(raw['hours']);
  String? get closed => asText(raw['closed']);
  String? get fee => asText(raw['fee']);
}

/// GET /api/bike.
class BikeMeta {
  BikeMeta(this.raw)
    : centers = asMaps(raw['centers']).map(BikeCenter.new).toList(),
      sections = asMaps(raw['sections']).map(BikeSection.new).toList(),
      facilities = asMaps(raw['facilities']).map(BikeFacility.new).toList(),
      links = asMaps(raw['links']).map(BikeLink.new).toList(),
      rentals = asMaps(raw['rentals']).map(BikeSpot.new).toList(),
      storage = asMaps(raw['storage']).map(BikeSpot.new).toList();
  final JsonMap raw;
  final List<BikeCenter> centers;
  final List<BikeSection> sections;
  final List<BikeFacility> facilities;
  final List<BikeLink> links;
  final List<BikeSpot> rentals, storage;
  num get officialKm => raw['officialKm'] is num ? raw['officialKm'] as num : 0;
  num get lineKm => raw['lineKm'] is num ? raw['lineKm'] as num : 0;
  JsonMap get rules => asMap(raw['rules']);
  int get total => asInt(rules['total']);
  int get radius => asInt(rules['radius'], 100);
  int get reviewRadius => asInt(rules['reviewRadius'], 250);
  JsonMap get source => asMap(raw['_source']);
  JsonMap? get spotsSource => asMapOrNull(raw['_spotsSource']);
}

/// 인증센터 차례대로 (용두암 1 → 함덕서우봉해변 10, 반시계).
List<BikeCenter> centersInOrder(BikeMeta d) =>
    [...d.centers]..sort((a, b) => a.order - b.order);

/// 구간 차례대로 — 출발 센터 순서를 따른다.
List<BikeSection> sectionsInOrder(BikeMeta d) {
  final ord = {for (final c in d.centers) c.id: c.order};
  return [...d.sections]
    ..sort((a, b) => (ord[a.fromId] ?? 0) - (ord[b.fromId] ?? 0));
}

/// 코스 빌더 장소 id — 서버가 만드는 bike-bk01 꼴.
String placeId(String centerId) => 'bike-$centerId';

/// 앱 디지털 스탬프 인증 지점 — 서버 bikeCenterPoint 와 같은 반경.
CertPoint centerPoint(BikeCenter c, BikeMeta d, String name) => CertPoint({
  'id': c.id,
  'name': name,
  'lat': c.lat,
  'lon': c.lon,
  'radius': d.radius,
  'reviewRadius': d.reviewRadius,
  'elev': 0,
  'summit': false,
});

({BikeCenter center, int m})? nearestCenter(
  List<BikeCenter> centers,
  double lat,
  double lon,
) {
  ({BikeCenter center, int m})? best;
  for (final c in centers) {
    final m = havM(lat, lon, c.lat, c.lon);
    if (best == null || m < best.m) best = (center: c, m: m);
  }
  return best;
}

/// 인증센터 둘레(기본 500m) 안 편의시설 수.
Map<FacKind, int> facilitiesNear(
  List<BikeFacility> fs,
  BikeCenter c, [
  int within = 500,
]) {
  final out = {for (final k in FacKind.values) k: 0};
  for (final f in fs) {
    final k = f.kind;
    if (k != null && havM(f.lat, f.lon, c.lat, c.lon) <= within) {
      out[k] = out[k]! + 1;
    }
  }
  return out;
}

/* ── 일정 나누기 ── */
enum PlanKey { day, n1, n2, n3 }

const plans = [
  (PlanKey.day, '당일 구간', 1),
  (PlanKey.n1, '1박2일', 2),
  (PlanKey.n2, '2박3일', 3),
  (PlanKey.n3, '3박4일', 4),
];

class DayLeg {
  const DayLeg({
    required this.day,
    required this.from,
    required this.to,
    required this.km,
    required this.upM,
    required this.downM,
    required this.sections,
    required this.centerIds,
    required this.facilities,
  });
  final int day;
  final BikeCenter from, to;
  final num km;
  final int upM, downM;
  final List<BikeSection> sections;
  final List<String> centerIds;
  final Map<FacKind, int> facilities;
}

/// splitDays — 가장 긴 날이 가장 짧게(같으면 고르게) 되는 인증센터 끊는
/// 자리를 모두 따져 고른다.
List<DayLeg> splitDays(BikeMeta d, int days) {
  final cs = centersInOrder(d);
  final ss = sectionsInOrder(d);
  final n = cs.length;
  if (n == 0 || days < 2) return const [];
  final sum = ss.fold<num>(0, (s, x) => s + x.officialKm);
  final total = sum == 0 ? d.officialKm : sum;
  final target = total / days;
  var best = <int>[];
  var score = (double.infinity, double.infinity);
  void visit(int start, int left, List<int> cuts) {
    if (left == 0) {
      final marks = <num>[0, ...cuts.map((i) => cs[i].officialKm), total];
      final legs = [
        for (var i = 1; i < marks.length; i++) marks[i] - marks[i - 1],
      ];
      final mx = legs.reduce(math.max).toDouble();
      final dev = legs.fold<double>(0, (s, x) => s + math.pow(x - target, 2));
      if (mx < score.$1 || (mx == score.$1 && dev < score.$2)) {
        score = (mx, dev);
        best = cuts;
      }
      return;
    }
    for (var i = start; i <= n - left; i++) {
      visit(i + 1, left - 1, [...cuts, i]);
    }
  }

  visit(1, days - 1, const []);
  final idx = [0, ...best, n];
  return [
    for (var k = 1; k < idx.length; k++)
      () {
        final start = idx[k - 1], end = idx[k];
        final secs = ss.sublist(
          math.min(start, ss.length),
          math.min(end, ss.length),
        );
        final facilities = {for (final f in FacKind.values) f: 0};
        for (final s in secs) {
          s.facilities.forEach((f, v) => facilities[f] = facilities[f]! + v);
        }
        return DayLeg(
          day: k,
          from: cs[start],
          to: cs[end % n],
          sections: secs,
          facilities: facilities,
          km: secs.fold<num>(0, (s, x) => s + x.officialKm),
          upM: secs.fold<int>(0, (s, x) => s + x.upM),
          downM: secs.fold<int>(0, (s, x) => s + x.downM),
          centerIds: [
            for (final c in cs.sublist(start, end)) c.id,
            cs[end % n].id,
          ],
        );
      }(),
  ];
}

/* ── 스탬프 상태 ── */
const stampStatus = {
  CertStatus.verified: (BadgeTone.green, '인증됨'),
  CertStatus.review: (BadgeTone.amber, '검토 중'),
  CertStatus.rejected: (BadgeTone.red, '불가'),
  CertStatus.demo: (BadgeTone.purple, '체험'),
};
const _rank = {
  CertStatus.verified: 4,
  CertStatus.demo: 3,
  CertStatus.review: 2,
  CertStatus.rejected: 1,
};

/// 모은 칸으로 치는 상태 (명예의 전당과 같게 verified · demo).
bool collected(CertStatus s) =>
    s == CertStatus.verified || s == CertStatus.demo;

/// LocalStamp — the mirrored stamp (photoUrl only on server rows).
class LocalStamp {
  const LocalStamp({
    required this.id,
    required this.certNo,
    required this.nickname,
    required this.centerId,
    required this.centerName,
    required this.submittedAt,
    required this.status,
    required this.demo,
    this.photoUrl,
    this.distanceM,
    this.checks = const [],
  });
  final int id;
  final String certNo, nickname, centerId, centerName, submittedAt;
  final CertStatus status;
  final bool demo;
  final String? photoUrl;
  final num? distanceM;
  final List<Check> checks;

  static LocalStamp? fromJson(Object? v) {
    if (v is! Map) return null;
    final m = asMap(v);
    if (m['centerId'] is! String || m['nickname'] is! String) return null;
    return LocalStamp(
      id: asInt(m['id']),
      certNo: asString(m['certNo']),
      nickname: m['nickname'] as String,
      centerId: m['centerId'] as String,
      centerName: asString(m['centerName']),
      submittedAt: asString(m['submittedAt']),
      status: enumByName(CertStatus.values, m['status']) ?? CertStatus.review,
      demo: asBool(m['demo']),
      photoUrl: asText(m['photoUrl']),
      distanceM: m['distance_m'] is num ? m['distance_m'] as num : null,
      checks: Check.list(m['checks']),
    );
  }

  /// slim — what the mirror stores (no photoUrl).
  Map<String, Object?> toJson() => {
    'id': id,
    'certNo': certNo,
    'nickname': nickname,
    'centerId': centerId,
    'centerName': centerName,
    'submittedAt': submittedAt,
    'status': status.name,
    'demo': demo,
  };

  LocalStamp slim() => LocalStamp(
    id: id,
    certNo: certNo,
    nickname: nickname,
    centerId: centerId,
    centerName: centerName,
    submittedAt: submittedAt,
    status: status,
    demo: demo,
  );

  String get key => '$nickname|$centerId|$submittedAt|$id';
}

int _newestFirst(LocalStamp a, LocalStamp b) {
  final c = b.submittedAt.compareTo(a.submittedAt);
  return c != 0 ? c : b.id - a.id;
}

const stampsKey = 'bike-stamps';
const maxMirror = 300;

List<LocalStamp> loadLocalStamps(SharedPreferences prefs) {
  try {
    final v = jsonDecode(prefs.getString(stampsKey) ?? '[]');
    return v is List
        ? v
              .map(LocalStamp.fromJson)
              .whereType<LocalStamp>()
              .map((s) => s.slim())
              .toList()
        : const [];
  } catch (_) {
    return const [];
  }
}

/// mirrorStamps — adds (same stamp → status refreshed), drops rejected,
/// newest first, ≤ 300, and writes `bike-stamps`. Returns [prev] unchanged
/// when nothing changed.
List<LocalStamp> mirrorStamps(
  List<LocalStamp> prev,
  List<LocalStamp> add, [
  SharedPreferences? prefs,
]) {
  final m = {for (final s in prev) s.key: s};
  var changed = false;
  for (final s in add) {
    if (s.status == CertStatus.rejected) continue;
    final old = m[s.key];
    if (old != null && old.status == s.status && old.certNo == s.certNo) {
      continue;
    }
    m[s.key] = s.slim();
    changed = true;
  }
  if (!changed) return prev;
  final next = (m.values.toList()..sort(_newestFirst)).take(maxMirror).toList();
  try {
    prefs?.setString(stampsKey, jsonEncode([for (final s in next) s.toJson()]));
  } catch (_) {}
  return next;
}

/// mergeStamps — server and mirror for [nickname], server wins on the same
/// stamp, newest first.
List<LocalStamp> mergeStamps(
  List<LocalStamp> server,
  List<LocalStamp> local,
  String nickname,
) {
  final m = <String, LocalStamp>{};
  for (final s in local) {
    if (s.nickname == nickname) m[s.key] = s;
  }
  for (final s in server) {
    if (s.nickname == nickname) m[s.key] = s;
  }
  return m.values.toList()..sort(_newestFirst);
}

/// 센터마다 가장 좋은 스탬프 (같은 상태면 먼저 찍은 것).
Map<String, LocalStamp> bestByCenter(List<LocalStamp> xs) {
  final m = <String, LocalStamp>{};
  for (final s in xs) {
    final old = m[s.centerId];
    if (old == null ||
        _rank[s.status]! > _rank[old.status]! ||
        (_rank[s.status] == _rank[old.status] &&
            s.submittedAt.compareTo(old.submittedAt) < 0)) {
      m[s.centerId] = s;
    }
  }
  return m;
}

/// 'YYYY-MM-DD…' 두 날짜 사이 날 수 (같은 날 = 1).
int daysBetween(String a, String b) {
  DateTime? p(String s) => s.length >= 10
      ? DateTime.tryParse('${s.substring(0, 10)}T00:00:00Z')
      : null;
  final x = p(a), y = p(b);
  return x != null && y != null ? (y.difference(x).inDays.abs()) + 1 : 1;
}

/// GET /bike/hall row.
class BikeHallEntry {
  const BikeHallEntry(this.raw);
  final JsonMap raw;
  String get nickname => asString(raw['nickname']);
  int get count => asInt(raw['count']);
  int get total => asInt(raw['total'], 10);
  bool get completed => asBool(raw['completed']);
  String get firstAt => asString(raw['firstAt']);
  String get lastAt => asString(raw['lastAt']);
  int get days => asInt(raw['days'], 1);
  String? get completionNo => asText(raw['completionNo']);
  bool get demo => asBool(raw['demo']);
  static List<BikeHallEntry> list(Object? v) =>
      asMaps(v).map(BikeHallEntry.new).toList();
}
