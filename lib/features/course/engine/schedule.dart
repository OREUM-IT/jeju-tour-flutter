/// 🧭 코스 빌더 일정 계산 (client/features/course/schedule.ts) — 광역 체인,
/// 현지 구간 시간, 날짜 나누기, 추천 코스, 동선 정리, 날씨 판단.
///
/// Leg times use the straight-line estimate (road ≈ straight × 1.35) until
/// the server's road leg (Kakao / OSRM) arrives.
library;

import 'dart:math' as math;

import '../../../core/kst.dart';
import '../../../data/static/origins.dart';
import '../../../i18n/i18n.dart' show currentLocale, durLabel, tr;
import '../../../models/course_draft.dart';
import '../../../models/course_place.dart';
import '../../../models/transport.dart';
import '../../../models/weather.dart';
import 'course_leg.dart';
import 'rentals.dart';
import 'stable_sort.dart';
import 'transport_selection.dart';

const dayStart = 9 * 60;
const dayEnd = 21 * 60;
const maxDays = 14;
const stayStep = 15, stayMin = 15, stayMax = 600;
const maxAutoStops = 18;

/// schedule.ts minToHM — 'HH:MM' clock for minutes since midnight.
String clockHM(int m) => Kst.hhmm(m);

/// schedule.ts hmToMin.
int hmToMinutes(String s) {
  final p = s.split(':');
  return (int.tryParse(p[0]) ?? 0) * 60 +
      (p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0);
}

String _tt(String k, [Map<String, Object?>? v]) => tr(currentLocale(), k, v);

/// Haversine distance in km.
double straightKm(LatLon a, LatLon b) {
  const r = 6371.0, rad = math.pi / 180;
  final h =
      math.pow(math.sin(((b.lat - a.lat) * rad) / 2), 2) +
      math.cos(a.lat * rad) *
          math.cos(b.lat * rad) *
          math.pow(math.sin(((b.lon - a.lon) * rad) / 2), 2);
  return 2 * r * math.asin(math.sqrt(h));
}

String legKey(LatLon a, LatLon b) =>
    '${a.lat.toStringAsFixed(5)},${a.lon.toStringAsFixed(5)}>'
    '${b.lat.toStringAsFixed(5)},${b.lon.toStringAsFixed(5)}';

/// Request key = leg + departure (KST yyyyMMddHHmm, or now).
String roadKey(LatLon a, LatLon b, [String? depart]) =>
    '${legKey(a, b)}@${depart ?? 'now'}';

/// legDepart — the leg's planned departure for Kakao's future routing
/// (KST yyyyMMddHHmm, 10-minute steps). Null for today, past or within
/// 10 minutes (then "depart now" with current traffic).
String? legDepart(String date, int minute, String today, [DateTime? now]) {
  if (date == today) return null;
  final day = Kst.parseDate(date);
  if (day == null) return null;
  final midnight = day.millisecondsSinceEpoch - 9 * 3600000;
  final at = midnight + (minute / 10).round() * 600000;
  final nowMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
  if (at <= nowMs + 600000) return null;
  final k = DateTime.fromMillisecondsSinceEpoch(at + 9 * 3600000, isUtc: true);
  String p(int n) => n.toString().padLeft(2, '0');
  return '${k.year.toString().padLeft(4, '0')}${p(k.month)}${p(k.day)}'
      '${p(k.hour)}${p(k.minute)}';
}

/// A point with a display name (`LatLon & {name}`).
class NamedPoint extends LatLon {
  const NamedPoint(super.lat, super.lon, this.name);
  final String name;
  factory NamedPoint.of(CoursePlace p) => NamedPoint(p.lat, p.lon, p.name);
}

/// 'driving' | 'transit' | 'own' | 'walk'.
enum LegMode { driving, transit, own, walk }

/// A local leg.
class Leg {
  const Leg({
    required this.km,
    required this.min,
    required this.mode,
    required this.road,
    this.path,
    this.source,
    this.depart,
  });
  final double km;
  final int min;
  final LegMode mode;
  final bool road;
  final List<Pair>? path;
  final CourseLeg? source;

  /// Planned departure of a non-today leg (KST yyyyMMddHHmm).
  final String? depart;

  Leg withDepart(String d) => Leg(
    km: km,
    min: min,
    mode: mode,
    road: road,
    path: path,
    source: source,
    depart: d,
  );
}

double _r1(double x) => (x * 10).round() / 10;

/// localLeg — road leg when known (rent +5 min, transit 15 + 1.6×, own +3),
/// else the straight-line estimate: transit ≤ 3 km max(10, d×11) · else
/// 15 + d×3.6; rent ≤ 30 km 8 + d×2.2 · else 20 + d×1.05; own ≤ 30 km
/// 6 + d×2.1 · else 18 + d×1.05.
Leg localLeg(LatLon a, LatLon b, LocalMode mode, [CourseLeg? road]) {
  final d = straightKm(a, b);
  if (d < 0.05) {
    return const Leg(km: 0, min: 0, mode: LegMode.walk, road: false);
  }
  if (mode == LocalMode.transit && d < 0.6) {
    return Leg(
      km: _r1(d),
      min: math.max(3, ((d / 4.5) * 60).round()),
      mode: LegMode.walk,
      road: false,
    );
  }
  final legMode = switch (mode) {
    LocalMode.driving => LegMode.driving,
    LocalMode.transit => LegMode.transit,
    LocalMode.own => LegMode.own,
  };
  if (road != null) {
    final min = switch (mode) {
      LocalMode.transit => (15 + road.min * 1.6).round(),
      LocalMode.own => (3 + road.min).round(),
      LocalMode.driving => (5 + road.min).round(),
    };
    return Leg(
      km: road.km,
      min: math.max(min, 5),
      mode: legMode,
      road: true,
      path: road.path,
      source: road,
    );
  }
  final km = _r1(d * 1.35);
  final double min = switch (mode) {
    LocalMode.transit => d <= 3 ? math.max(10, d * 11) : 15 + d * 3.6,
    LocalMode.own => d <= 30 ? 6 + d * 2.1 : 18 + d * 1.05,
    LocalMode.driving => d <= 30 ? 8 + d * 2.2 : 20 + d * 1.05,
  };
  return Leg(km: km, min: math.max(8, min.round()), mode: legMode, road: false);
}

// ── 광역 체인 ────────────────────────────────────────────────

/// [at] Korean time (minutes); [localAt] the international origin's local
/// time, shown when present.
class ChainStep {
  ChainStep({
    required this.at,
    this.localAt,
    required this.name,
    required this.note,
  });
  final int at;
  final int? localAt;
  final String name;
  String note;
}

class Chain {
  Chain({
    required this.mode,
    required this.origin,
    required this.hub,
    required this.steps,
    required this.depart,
    required this.arrive,
    required this.ready,
    required this.buffer,
    required this.label,
    required this.carFerry,
    this.transport,
  });
  final WideMode mode;
  final Origin? origin;
  GatewayHub hub;
  final List<ChainStep> steps;
  final int depart;
  final int arrive;

  /// When deplaning / baggage / car pick-up is done.
  final int ready;

  /// Outbound: the margin before departure (return · check-in).
  final int buffer;
  final String label;
  final bool carFerry;
  final AppliedTransport? transport;
}

GatewayHub hubOf(CourseDraft d) => d.wide == WideMode.air ? hubAir : hubPort;
bool isResident(CourseDraft d) => d.wide == WideMode.own && d.resident == true;

/// rentalLeg — 렌터카로 다니고 업체를 골랐으면 그 업체와 관문(공항·항구) 사이
/// 거리. 자가용(카페리) · 대중교통이면 없음.
({RentalChoice rental, double km})? rentalLeg(CourseDraft d, GatewayHub hub) {
  final rental = d.rental;
  if (d.wide == WideMode.own ||
      d.local != LocalMode.driving ||
      rental == null) {
    return null;
  }
  return (rental: rental, km: kmBetween(hub, rental));
}

/// Jeju arrival (KST) → estimated origin departure (local time abroad).
String departureFor(Origin origin, String arriveHm) => clockHM(
  math.max(0, hmToMinutes(arriveHm) - origin.dur - behindKst(origin)),
);

/// 가는 길 — none for residents.
Chain? inboundChain(CourseDraft d, String today) {
  if (isResident(d)) return null;
  final mode = d.wide == WideMode.air ? 'air' : 'ship';
  final origin = originOf(d.origin, mode);
  final hub = mode == 'air' ? hubAir : hubPort;
  final transport = appliedTransport(d, TransportDirection.inbound, today);
  final carFerry = d.wide == WideMode.own;
  final intl = mode == 'air' && origin.isInternational;
  final behind = behindKst(origin);
  final dur = origin.dur + (carFerry ? 30 : 0);
  final air = transport?.mode == 'air';
  final arrive = air
      ? hmToMinutes(transport!.time)
      : hmToMinutes(d.depTime) + behind + dur;
  final depart = air
      ? math.max(0, arrive - dur)
      : hmToMinutes(d.depTime) + behind;
  final prep = mode == 'air' ? (intl ? internationalArrivalPrep : 25) : 20;
  final leg = rentalLeg(d, hub);
  final pickup = carFerry
      ? 15
      : leg != null
      ? pickupMinutes(leg.km)
      : d.local == LocalMode.driving
      ? 35
      : 15;
  final ready = arrive + prep + pickup;
  final arrivalPrep = mode == 'air'
      ? (intl ? _tt(airCopy.arrivalPrep, {'n': prep}) : _tt('하기·수하물 25분'))
      : _tt('하선 20분');
  final pickupNote = carFerry
      ? _tt('차량 하선 15분')
      : leg != null
      ? _tt('렌터카 인수 {n}분 · {name} (사무소까지 약 {km}km)', {
          'n': pickup,
          'name': leg.rental.name,
          'km': leg.km.toStringAsFixed(1),
        })
      : d.local == LocalMode.driving
      ? _tt('렌터카 인수 35분')
      : _tt('버스·택시 이동 준비 15분');
  final localNote = behind != 0
      ? ' · ${_tt(airCopy.localTime, {'hm': clockHM(depart)})}'
      : '';
  final steps = [
    ChainStep(
      at: depart,
      localAt: behind != 0 ? depart - behind : null,
      name: _tt(origin.label),
      note:
          (mode == 'air'
              ? _tt(intl ? airCopy.board : '출발 · 항공 탑승')
              : carFerry
              ? _tt('출발 · 카페리 승선(차량 선적 30분 포함)')
              : _tt('출발 · 여객선 승선')) +
          localNote,
    ),
    ChainStep(
      at: arrive,
      name: _tt(hub.name),
      note:
          '${_tt(mode == 'air' ? '항공 {d} 후 도착' : '여객선 {d} 후 도착', {'d': durLabel(dur)})}'
          ' · $arrivalPrep · $pickupNote',
    ),
  ];
  if (air) {
    steps[0].note = _tt('출발 시각 추정 · 비행 소요시간 기준') + localNote;
    steps[1].note =
        '${transport!.name} · ${_tt(transport.planned ? airCopy.plannedArrival : '공항공사 제주 도착 시각 반영')}'
        ' · $arrivalPrep · $pickupNote';
  }
  return Chain(
    mode: d.wide,
    origin: origin,
    hub: hub,
    steps: steps,
    depart: depart,
    arrive: arrive,
    ready: ready,
    buffer: 0,
    label: '${_tt(origin.label)} → ${_tt(hub.name)}',
    carFerry: carFerry,
    transport: transport,
  );
}

/// 돌아오는 길 — [Chain.buffer] = margin before the trip departure.
Chain? outboundChain(CourseDraft d, String today) {
  if (isResident(d)) return null;
  final mode = d.wide == WideMode.air ? 'air' : 'ship';
  final origin = originOf(d.originEnd ?? d.origin, mode);
  final hub = mode == 'air' ? hubAir : hubPort;
  final depart = hmToMinutes(d.retTime);
  final carFerry = d.wide == WideMode.own;
  final intl = mode == 'air' && origin.isInternational;
  final behind = behindKst(origin);
  final dur = origin.dur + (carFerry ? 30 : 0);
  final driving = d.local == LocalMode.driving;
  // 렌터카 업체를 골랐으면 반납(점검·셔틀 대기·이동)을 그 업체 사무소 거리로,
  // 국내선·여객선 수속 40분은 그대로 더한다. 국제선은 출국 수속 여유가 커서
  // 기존 값을 쓴다.
  final leg = rentalLeg(d, hub);
  final driveBuffer = leg != null ? returnMinutes(leg.km) + 40 : 60;
  final buffer = mode == 'air'
      ? (intl
            ? internationalDepartureBuffer(driving)
            : (driving ? driveBuffer : 40))
      : carFerry
      ? 45
      : driving
      ? driveBuffer
      : 40;
  final steps = [
    ChainStep(
      at: depart,
      name: _tt(hub.name),
      note:
          _tt(
            mode == 'air'
                ? (intl
                      ? airCopy.returnBoard
                      : '여행지 출발 · 항공 탑승 (렌터카 반납·수속 여유 {n}분)')
                : carFerry
                ? '여행지 출발 · 카페리 승선 (차량 선적 여유 {n}분)'
                : '여행지 출발 · 여객선 승선 (반납·승선 여유 {n}분)',
            {'n': buffer},
          ) +
          (leg != null
              ? ' · ${_tt('{name} 반납', {'name': leg.rental.name})}'
              : ''),
    ),
    ChainStep(
      at: depart + dur,
      localAt: behind != 0 ? depart + dur - behind : null,
      name: _tt(origin.label),
      note:
          '${_tt(mode == 'air' ? '항공 {d} 후 도착' : '여객선 {d} 후 도착', {'d': durLabel(dur)})}'
          ' · ${_tt('귀가')}'
          '${behind != 0 ? ' · ${_tt(airCopy.localTime, {'hm': clockHM(depart + dur)})}' : ''}',
    ),
  ];
  return Chain(
    mode: d.wide,
    origin: origin,
    hub: hub,
    steps: steps,
    depart: depart,
    arrive: depart + dur,
    ready: depart,
    buffer: buffer,
    label: '${_tt(hub.name)} → ${_tt(origin.label)}',
    carFerry: carFerry,
    transport: appliedTransport(d, TransportDirection.outbound, today),
  );
}

// ── 날짜 ─────────────────────────────────────────────────────

List<String> tripDates(CourseDraft d, String today) {
  final start = d.startDate ?? today;
  final n = d.endDate != null
      ? math.max(0, math.min(maxDays - 1, Kst.daysBetween(start, d.endDate!)))
      : 0;
  return [for (var i = 0; i <= n; i++) Kst.addDays(start, i)];
}

// ── 일정 ─────────────────────────────────────────────────────

class Stop {
  Stop({
    required this.place,
    required this.day,
    required this.order,
    required this.arrive,
    required this.leave,
    required this.stay,
    required this.wait,
    required this.move,
    required this.from,
    required this.late,
  });
  final CoursePlace place;
  final int day;
  final int order;
  final int arrive;
  final int leave;
  final int stay;
  final int wait;
  final Leg? move;
  final NamedPoint? from;

  /// Stays past closing time.
  final bool late;
}

class DayPlan {
  DayPlan({
    required this.day,
    required this.date,
    required this.start,
    required this.lodging,
  });
  final int day;
  final String date;
  final List<Stop> stops = [];
  final int start;
  final int end = dayEnd;
  final CoursePlace? lodging;
  double km = 0;
  int minutes = 0;
  NamedPoint? lodgingFrom;
  Leg? lodgingMove;

  /// The zone with most stops that day.
  String? zone;
}

class Schedule {
  const Schedule({
    required this.days,
    required this.dropped,
    required this.stays,
    required this.count,
    required this.km,
    required this.minutes,
    required this.inbound,
    required this.outbound,
    required this.dates,
    required this.lastLeg,
    required this.lastPlace,
  });
  final List<DayPlan> days;
  final List<CoursePlace> dropped;
  final List<CoursePlace> stays;
  final int count;
  final double km;
  final int minutes;
  final Chain? inbound;
  final Chain? outbound;
  final List<String> dates;

  /// Last stop / lodging → departure gateway.
  final Leg? lastLeg;
  final NamedPoint? lastPlace;
}

typedef LegLookup = CourseLeg? Function(LatLon a, LatLon b, String? depart);

CourseLeg? noLegs(LatLon a, LatLon b, String? depart) => null;

int stayOf(CourseDraft d, CoursePlace p) => (d.stayOv[p.id] ?? p.stay).round();

Schedule buildSchedule(
  CourseDraft d,
  List<CoursePlace> places,
  LegLookup legOf,
  String today, {
  DateTime? now,
}) {
  final dates = tripDates(d, today);
  final mode = d.wide == WideMode.own ? LocalMode.own : d.local;
  final inbound = inboundChain(d, today), outbound = outboundChain(d, today);
  final hub = hubOf(d);
  final stays = places.where((p) => p.cat == CourseCat.stay).toList();
  final route = places.where((p) => p.cat != CourseCat.stay).toList();
  final days = [
    for (var i = 0; i < dates.length; i++)
      DayPlan(
        day: i + 1,
        date: dates[i],
        start: i == 0 && inbound != null
            ? math.max(dayStart, inbound.ready)
            : dayStart,
        lodging: i < dates.length - 1 && i < stays.length ? stays[i] : null,
      ),
  ];
  final dropped = <CoursePlace>[];
  final at = now ?? DateTime.now();
  Leg leg(LatLon a, LatLon b, String date, int minute) {
    final depart = legDepart(date, minute, today, at);
    final l = localLeg(a, b, mode, legOf(a, b, depart));
    return depart != null && l.mode != LegMode.walk ? l.withDepart(depart) : l;
  }

  final startPoint = inbound != null
      ? NamedPoint(hub.lat, hub.lon, _tt(hub.name))
      : NamedPoint(jejuCenter.lat, jejuCenter.lon, _tt('제주시'));
  final lastDay = days.length - 1;
  final deadline = outbound != null
      ? outbound.depart - outbound.buffer
      : dayEnd;
  var di = 0, t = days[0].start, order = 0;
  NamedPoint? prev = startPoint;
  var i = 0;
  while (i < route.length) {
    final p = route[i];
    final day = days[di];
    final move = prev != null ? leg(prev, p.position, day.date, t) : null;
    final arrive = t + (move?.min ?? 0);
    final wait = p.open != null && arrive < p.open! ? p.open! - arrive : 0;
    final atMin = arrive + wait;
    final stay = stayOf(d, p);
    final leave = atMin + stay;
    final closeOk = p.close == null || atMin + math.min(stay, 30) <= p.close!;
    final endOk = di == lastDay
        ? leave +
                      (outbound != null
                          ? leg(p.position, outbound.hub, day.date, leave).min
                          : 0) <=
                  deadline &&
              leave <= dayEnd
        : leave +
                  (day.lodging != null
                      ? leg(
                          p.position,
                          day.lodging!.position,
                          day.date,
                          leave,
                        ).min
                      : 0) <=
              day.end;
    if (closeOk && endOk) {
      order += 1;
      day.stops.add(
        Stop(
          place: p,
          day: day.day,
          order: order,
          arrive: arrive,
          leave: leave,
          stay: stay,
          wait: wait,
          move: move,
          from: prev,
          late: p.close != null && leave > p.close!,
        ),
      );
      day.km += move?.km ?? 0;
      day.minutes += (move?.min ?? 0) + wait + stay;
      t = leave;
      prev = NamedPoint.of(p);
      i += 1;
      continue;
    }
    // Without lodging the last visited point carries over to the next day.
    if (di < lastDay) {
      final lodging = day.lodging;
      di += 1;
      t = days[di].start;
      order = 0;
      prev = lodging != null ? NamedPoint.of(lodging) : prev;
      continue;
    }
    dropped.addAll(route.sublist(i));
    break;
  }
  NamedPoint? lastPlace = startPoint;
  for (final day in days) {
    if (day.stops.isNotEmpty) lastPlace = NamedPoint.of(day.stops.last.place);
    if (day.lodging != null && lastPlace != null) {
      day.lodgingFrom = lastPlace;
      day.lodgingMove = leg(
        lastPlace,
        day.lodging!.position,
        day.date,
        day.stops.isNotEmpty ? day.stops.last.leave : day.start,
      );
      day.km += day.lodgingMove!.km;
      day.minutes += day.lodgingMove!.min;
      lastPlace = NamedPoint.of(day.lodging!);
    }
    final counts = <String, int>{};
    for (final s in day.stops) {
      counts[s.place.zone] = (counts[s.place.zone] ?? 0) + 1;
    }
    String? best;
    var bestN = 0;
    for (final e in counts.entries) {
      if (e.value > bestN) {
        best = e.key;
        bestN = e.value;
      }
    }
    day.zone = best == null || best.isEmpty ? null : best;
  }
  if (!days.any((x) => x.stops.isNotEmpty) && stays.isEmpty) lastPlace = null;
  final last = days.last;
  final lastLeg = outbound != null && lastPlace != null
      ? leg(
          lastPlace,
          outbound.hub,
          last.date,
          last.stops.isNotEmpty ? last.stops.last.leave : last.start,
        )
      : null;
  if (outbound != null) {
    final h = outbound.hub;
    outbound.hub = GatewayHub(h.key, _tt(h.name), h.lat, h.lon);
  }
  final km = _r1(days.fold<double>(0, (a, x) => a + x.km)) + (lastLeg?.km ?? 0);
  final minutes =
      days.fold<int>(0, (a, x) => a + x.minutes) + (lastLeg?.min ?? 0);
  return Schedule(
    days: days,
    dropped: dropped,
    stays: stays,
    count: route.length - dropped.length,
    km: _r1(km),
    minutes: minutes,
    inbound: inbound,
    outbound: outbound,
    dates: dates,
    lastLeg: lastLeg,
    lastPlace: lastPlace,
  );
}

// ── 도로 구간 요청 목록 ───────────────────────────────────────

/// [from, to, departure?] — departure only for non-today legs.
class RoadPair {
  const RoadPair(this.a, this.b, [this.depart]);
  final LatLon a;
  final LatLon b;
  final String? depart;
  String get key => roadKey(a, b, depart);
}

typedef Settled = bool Function(LatLon a, LatLon b, String? depart);

/// roadPairs — legs used by the schedule (gateway/lodging departures
/// included, with departure times, requesting a day's next predicted leg
/// only after the previous one settled) + consecutive pairs in course order.
/// [poll] = a "depart now" leg is in the schedule (only today's legs poll).
({List<RoadPair> pairs, bool poll}) roadPairs(
  Schedule schedule,
  List<CoursePlace> places,
  Settled settled,
) {
  final pairs = <RoadPair>[];
  final seen = <String>{}, used = <String>{};
  void push(LatLon a, LatLon b, [String? depart]) {
    final k = roadKey(a, b, depart);
    if (seen.add(k)) pairs.add(RoadPair(a, b, depart));
  }

  var poll = false;
  for (var i = 0; i < schedule.days.length; i++) {
    final d = schedule.days[i];
    var wait = false;
    void add(LatLon a, LatLon b, Leg? l) {
      if (l == null || l.mode == LegMode.walk) return;
      used.add(legKey(a, b));
      if (l.depart == null) poll = true;
      if (wait) return;
      push(a, b, l.depart);
      if (l.depart != null && !settled(a, b, l.depart)) wait = true;
    }

    for (final s in d.stops) {
      if (s.from != null) add(s.from!, s.place.position, s.move);
    }
    if (d.lodging != null && d.lodgingFrom != null) {
      add(d.lodgingFrom!, d.lodging!.position, d.lodgingMove);
    }
    if (i == schedule.days.length - 1 &&
        schedule.lastPlace != null &&
        schedule.outbound != null) {
      add(schedule.lastPlace!, schedule.outbound!.hub, schedule.lastLeg);
    }
  }
  void pre(LatLon a, LatLon b) {
    if (!used.contains(legKey(a, b))) push(a, b);
  }

  final route = places.where((p) => p.cat != CourseCat.stay).toList();
  final hub = schedule.inbound?.hub ?? schedule.outbound?.hub;
  for (var i = 1; i < route.length; i++) {
    pre(route[i - 1].position, route[i].position);
  }
  if (hub != null && route.isNotEmpty) {
    pre(hub, route.first.position);
    pre(route.last.position, hub);
  }
  return (pairs: pairs, poll: poll);
}

// ── 추천 코스 · 동선 정리 ─────────────────────────────────────

const _islandCenter = LatLon(33.37, 126.55);
double _bearing(LatLon p) =>
    (math.atan2(
          (p.lon - _islandCenter.lon) *
              math.cos((_islandCenter.lat * math.pi) / 180),
          p.lat - _islandCenter.lat,
        ) *
        180) /
    math.pi;

/// JS `%` keeps the dividend's sign; ((x % 360) + 360) % 360 is positive.
double _turn(LatLon p, LatLon from) {
  final x = (_bearing(p) - _bearing(from)).remainder(360);
  return (x + 360).remainder(360);
}

double _popScore(CoursePlace p) =>
    (p.popRank != null && p.popRank != 0 ? p.popRank! : 80) +
    (p.badges.isNotEmpty ? -5 : 0);

const _noAuto = {
  CourseCat.stay,
  CourseCat.food,
  CourseCat.cafe,
  CourseCat.hike,
};

/// recommend — day trip: 4 popular sights chained from the gateway; longer
/// trips: clockwise round of the island by bearing, 3–6 a day; then only
/// what fits the schedule window (trimmed from the end).
List<String> recommend(CourseDraft d, List<CoursePlace> all, String today) {
  final dates = tripDates(d, today);
  final pool = all.where((p) => p.auto && !_noAuto.contains(p.cat)).toList();
  final LatLon start = isResident(d) ? jejuCenter : hubOf(d);
  final picked = <CoursePlace>[];
  if (dates.length <= 1) {
    final near =
        pool
            .where(
              (p) =>
                  (p.popRank != null && p.popRank! > 0 && p.popRank! <= 40) ||
                  p.badges.isNotEmpty,
            )
            .toList()
          ..sortStable((a, b) => _popScore(a).compareTo(_popScore(b)));
    var cur = start;
    while (picked.length < 4 && near.isNotEmpty) {
      CoursePlace? best;
      double bestCost = 0;
      for (final p in near) {
        if (picked.contains(p)) continue;
        final cost =
            localLeg(cur, p.position, LocalMode.driving).min +
            _popScore(p) * 0.8;
        if (best == null || cost < bestCost) {
          best = p;
          bestCost = cost;
        }
      }
      if (best == null) break;
      picked.add(best);
      cur = best.position;
    }
  } else {
    final days = math.min(dates.length, 7);
    final perDay = days <= 3
        ? 6
        : days == 4
        ? 4
        : 3;
    final sorted = [...pool]
      ..sortStable(
        (a, b) => _turn(a.position, start).compareTo(_turn(b.position, start)),
      );
    final chunk = (sorted.length / days).ceil();
    for (var i = 0; i < days && picked.length < maxAutoStops; i++) {
      final from = math.min(i * chunk, sorted.length);
      final to = math.min((i + 1) * chunk, sorted.length);
      final part = sorted.sublist(from, to)
        ..sortStable((a, b) => _popScore(a).compareTo(_popScore(b)));
      final n = i == days - 1 ? math.max(2, perDay - 1) : perDay;
      final top = part.take(n).toList()
        ..sortStable(
          (a, b) =>
              _turn(a.position, start).compareTo(_turn(b.position, start)),
        );
      picked.addAll(top);
    }
  }
  final byId = {for (final p in all) p.id: p};
  var ids = picked.map((p) => p.id).toList();
  final stayIds = d.placeIds
      .where((id) => byId[id]?.cat == CourseCat.stay)
      .toList();
  for (var n = ids.length; n > 0; n--) {
    final cand = ids.sublist(0, n);
    final all2 = [...cand, ...stayIds];
    final sched = buildSchedule(
      d.copyWith(placeIds: all2, stayOv: const {}),
      [for (final id in all2) ?byId[id]],
      noLegs,
      today,
    );
    if (sched.dropped.isEmpty) {
      ids = cand;
      break;
    }
    if (n == 1) ids = [];
  }
  return [...ids, ...stayIds];
}

/// 동선 정리 — nearest-neighbour order from the first stop; stays keep
/// their order at the end.
List<String> tidy(CourseDraft d, List<CoursePlace> all) {
  final byId = {for (final p in all) p.id: p};
  final places = [for (final id in d.placeIds) ?byId[id]];
  final stays = places.where((p) => p.cat == CourseCat.stay).toList();
  final rest = places.where((p) => p.cat != CourseCat.stay).toList();
  if (rest.length < 3) return d.placeIds;
  final out = [rest.first];
  final left = rest.sublist(1);
  while (left.isNotEmpty) {
    final cur = out.last;
    var bi = 0;
    var bd = double.infinity;
    for (var i = 0; i < left.length; i++) {
      final dd = straightKm(cur.position, left[i].position);
      if (dd < bd) {
        bd = dd;
        bi = i;
      }
    }
    out.add(left.removeAt(bi));
  }
  return [...out, ...stays].map((p) => p.id).toList();
}

// ── 날씨 ─────────────────────────────────────────────────────

const _rainCodes = {
  51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 71, 73, 75, 77, 80, 81, 82, 85, //
  86, 95, 96, 99,
};

String wxLabel(int? code) {
  if (code == null) return '예보';
  if (code == 0) return '맑음';
  if (code <= 2) return '구름 조금';
  if (code == 3) return '흐림';
  if (code <= 48) return '안개';
  if (code <= 57) return '이슬비';
  if (code <= 67) return '비';
  if (code <= 77) return '눈';
  if (code <= 82) return '소나기';
  if (code <= 86) return '소낙눈';
  return '뇌우';
}

bool isRainy(DayWx w) =>
    (w.rain ?? 0) >= 5 ||
    (w.prob ?? 0) >= 60 ||
    (w.code != null && _rainCodes.contains(w.code));
bool isHot(DayWx w) => (w.tmax ?? 0) >= 33;
bool isWindy(DayWx w) => (w.wind ?? 0) >= 12 || (w.gust ?? 0) >= 18;

// ── 숙소 후보 ─────────────────────────────────────────────────

/// Stays within 25 km of [from], nearest first (then popular).
List<CoursePlace> nearbyStays(LatLon from, List<CoursePlace> all, [int n = 3]) {
  final list =
      all
          .where(
            (p) =>
                p.cat == CourseCat.stay &&
                p.located &&
                straightKm(from, p.position) <= 25,
          )
          .toList()
        ..sortStable((a, b) {
          final c = straightKm(
            from,
            a.position,
          ).compareTo(straightKm(from, b.position));
          return c != 0 ? c : (b.pop ?? 0).compareTo(a.pop ?? 0);
        });
  return list.take(n).toList();
}

/// Indoor places to swap in on a rainy day (nearest first).
List<CoursePlace> indoorAlternatives(
  CoursePlace from,
  List<CoursePlace> all,
  Set<String> exclude, [
  int n = 3,
]) {
  final list =
      all
          .where(
            (p) =>
                p.indoor &&
                p.located &&
                !exclude.contains(p.id) &&
                !_noAuto.contains(p.cat) &&
                p.id != from.id,
          )
          .toList()
        ..sortStable(
          (a, b) => straightKm(
            from.position,
            a.position,
          ).compareTo(straightKm(from.position, b.position)),
        );
  return list.take(n).toList();
}
