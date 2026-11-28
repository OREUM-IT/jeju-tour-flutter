/// Pure home rules (client/features/home/HomePage.tsx · nearest-order.ts ·
/// course/schedule.ts straightKm · course/jeju.ts CITY_TOURS/matchStops).
library;

import 'dart:math' as math;

import '../../models/course_place.dart';

/// HomePage score — popRank (200 when missing) minus 20 per badge.
num placeScore(CoursePlace p) => (p.popRank ?? 200) - p.badges.length * 20;

/// schedule.ts straightKm — great-circle distance in km.
double straightKm(LatLon a, LatLon b) {
  const r = 6371.0, rad = math.pi / 180;
  final h =
      math.pow(math.sin(((b.lat - a.lat) * rad) / 2), 2) +
      math.cos(a.lat * rad) *
          math.cos(b.lat * rad) *
          math.pow(math.sin(((b.lon - a.lon) * rad) / 2), 2);
  return 2 * r * math.asin(math.sqrt(h));
}

/// nearest-order.ts — the first stop stays fixed; the rest follow by nearest
/// neighbour. Lists shorter than 3 are returned unchanged.
List<CoursePlace> nearestOrder(List<CoursePlace> list) {
  if (list.length < 3) return list;
  final rest = [...list];
  final out = [rest.removeAt(0)];
  while (rest.isNotEmpty) {
    final cur = out.last.position;
    var bi = 0;
    for (var i = 1; i < rest.length; i++) {
      if (straightKm(cur, rest[i].position) <
          straightKm(cur, rest[bi].position)) {
        bi = i;
      }
    }
    out.add(rest.removeAt(bi));
  }
  return out;
}

/// 지금 인기 관광지 — places with a popRank in [zone] ('all' for every
/// zone), by rank, at most [limit].
List<CoursePlace> popularPlaces(
  List<CoursePlace> places,
  String zone, {
  int limit = 10,
}) {
  final xs =
      places
          .where((p) => p.popRank != null && (zone == 'all' || p.zone == zone))
          .toList()
        ..sort((a, b) => a.popRank!.compareTo(b.popRank!));
  return xs.take(limit).toList();
}

/// 권역 칩 옆 숫자 — popular places per zone ('all' = every one).
Map<String, int> popularZoneCounts(List<CoursePlace> places) {
  final m = <String, int>{'all': 0};
  for (final p in places) {
    if (p.popRank == null) continue;
    m['all'] = m['all']! + 1;
    m[p.zone] = (m[p.zone] ?? 0) + 1;
  }
  return m;
}

/// A ZONE_COURSES entry.
class ZoneCourseDef {
  const ZoneCourseDef(this.key, this.title, this.zones, this.tags, this.n);
  final String key;
  final String title;
  final List<String> zones;
  final List<String> tags;
  final int n;
}

const zoneCourses = <ZoneCourseDef>[
  ZoneCourseDef('east', '동부 해안 하루', ['NE', 'E'], ['바다', '일출'], 5),
  ZoneCourseDef('south', '서귀포·중문 하루', ['S', 'SW', 'SE'], ['폭포', '해안'], 5),
  ZoneCourseDef('west', '서부 노을 하루', ['W', 'W2'], ['카페', '노을'], 5),
  ZoneCourseDef('city', '제주시 원도심 반나절', ['JC'], ['시장', '역사'], 4),
];

class ZoneCourse {
  const ZoneCourse(this.def, this.stops);
  final ZoneCourseDef def;
  final List<CoursePlace> stops;
}

/// The best [z.n] auto places of a zone course by score, before
/// nearestOrder (Array.prototype.sort is stable: ties keep input order).
List<CoursePlace> zoneCoursePicks(List<CoursePlace> places, ZoneCourseDef z) {
  final pool =
      <(int, CoursePlace)>[
        for (var i = 0; i < places.length; i++)
          if (places[i].auto &&
              places[i].cat != CourseCat.stay &&
              places[i].cat != CourseCat.food &&
              places[i].cat != CourseCat.cafe &&
              z.zones.contains(places[i].zone))
            (i, places[i]),
      ]..sort((a, b) {
        final c = placeScore(a.$2).compareTo(placeScore(b.$2));
        return c != 0 ? c : a.$1.compareTo(b.$1);
      });
  return pool.take(z.n).map((e) => e.$2).toList();
}

/// 추천 코스 — zone courses with nearestOrder; fewer than 3 stops drop out.
List<ZoneCourse> buildZoneCourses(List<CoursePlace> places) => [
  for (final z in zoneCourses)
    if (nearestOrder(zoneCoursePicks(places, z)) case final stops
        when stops.length >= 3)
      ZoneCourse(z, stops),
];

// ── 제주 시티투어 (전국시티투어정보표준데이터 · 2026-07-31 기준) ──

class CityTour {
  const CityTour({
    required this.name,
    required this.kind,
    required this.board,
    required this.time,
    required this.fare,
    required this.tel,
    required this.url,
    required this.date,
    required this.route,
    required this.tags,
    required this.stops,
  });
  final String name, kind, board, time, fare, tel, url, date, route;
  final List<String> tags, stops;
}

const cityTours = <CityTour>[
  CityTour(
    name: '야간코스 (7월말~8월말 운영)',
    kind: '코스형',
    board: '제주국제공항 3번 버스정류장',
    time: '19:00–21:00',
    fare: '1일 이용권 성인 12,000원 · 소인·청소년 10,000원 · 장애인·국가유공자 10,000원',
    tel: '064-741-8784',
    url: 'http://www.jejucitybus.com/',
    date: '2026-07-31',
    route:
        '① 제주공항 → ② 이호목마등대(포토존) → ③ 도두봉·오래물광장(해녀공연) → ④ 동문시장·산지천(야시장·분수쇼) → ⑤ 관덕정(야간개장) → 제주공항',
    tags: ['야경', '바다'],
    stops: ['이호테우해변', '도두봉', '오래물광장', '동문재래시장', '산지천', '제주목 관아'],
  ),
  CityTour(
    name: '순환형코스',
    kind: '순환형',
    board: '제주항국제여객터미널',
    time: '09:00–19:30',
    fare:
        '1일 이용권 성인 12,000원 · 소인·청소년 8,000원 · 장애인·국가유공자 6,000원 / 1회 이용권 5,000원',
    tel: '064-741-8784',
    url: 'http://www.jejucitybus.com/',
    date: '2026-07-31',
    route:
        '제주항국제여객터미널 → 제주항연안여객터미널 → 김만덕기념관 → 동문시장 → 관덕정(제주목관아) → 용연구름다리(용두암) → 제주국제공항 → 용담레포츠공원 → 어영공원 → 도두봉(무지개해안도로) → 이호목마등대(이호테우해수욕장) → 제주시민속오일시장 → 연동 한일시티파크 → 월랑마을 → 한라수목원 → 노형오거리 → 메종글래드호텔 → 삼무공원 → 제주시버스터미널 → 제주민속자연사박물관 → 사라봉',
    tags: ['역사', '자연'],
    stops: [
      '김만덕기념관',
      '동문재래시장',
      '제주목 관아',
      '용두암',
      '도두봉',
      '이호테우해변',
      '제주시 민속오일시장',
      '한라수목원',
      '제주민속자연사박물관',
      '사라봉',
    ],
  ),
];

final _normStrip = RegExp(r'[\s()·.,\-_]');

/// jeju.ts normName — NFC, strip spaces/brackets/dots/dashes, lower case.
/// (Dart strings from JSON are already NFC for Hangul syllables.)
String normName(String s) => s.replaceAll(_normStrip, '').toLowerCase();

/// jeju.ts matchStops — tour stop names → app places (equal normalised
/// Korean name, or containing either way with ≥ 3 letters, never a stay).
List<CoursePlace> matchStops(List<String> stops, List<CoursePlace> places) {
  final out = <CoursePlace>[];
  String ko(CoursePlace p) => normName(p.koName);
  for (final s in stops) {
    final n = normName(s);
    CoursePlace? hit;
    for (final p in places) {
      if (ko(p) == n) {
        hit = p;
        break;
      }
    }
    if (hit == null) {
      for (final p in places) {
        final k = ko(p);
        if (p.cat != CourseCat.stay &&
            (k.contains(n) || n.contains(k)) &&
            k.length >= 3) {
          hit = p;
          break;
        }
      }
    }
    if (hit != null && !out.contains(hit)) out.add(hit);
  }
  return out;
}
