/// 제주 버스 시간표 계산 — a port of src/shared/bus-timetable.ts (the parts
/// the 시간표 view uses): cell values are minutes (≥ 1440 after midnight),
/// -1 = passes without a time (estimated from the neighbours), null = does
/// not stop. Plus the server-clock ticking (ttClock · clockMin · ttRollover)
/// and the pick kept across the midnight refetch (firstPick · keepPick).
library;

import 'dart:math' as math;

import '../../models/json.dart';

class TtTrip {
  const TtTrip({
    this.no,
    required this.t,
    this.note,
    this.flags,
    this.start,
    this.end,
    this.approx,
  });
  final String? no;
  final List<int?> t;
  final String? note;
  final List<String>? flags;
  final (int, String)? start;
  final (int, String)? end;
  final List<int>? approx;

  factory TtTrip.fromJson(Object? json) {
    final m = asMap(json);
    (int, String)? pair(Object? v) {
      final l = asList(v);
      return l.length >= 2 && l[0] is num && l[1] is String
          ? ((l[0] as num).round(), l[1] as String)
          : null;
    }

    return TtTrip(
      no: asStringOrNull(m['no']),
      t: asList(m['t']).map((v) => v is num ? v.round() : null).toList(),
      note: asStringOrNull(m['note']),
      flags: m['flags'] is List ? asStrings(m['flags']) : null,
      start: pair(m['start']),
      end: pair(m['end']),
      approx: m['approx'] is List
          ? asList(m['approx']).whereType<num>().map((n) => n.round()).toList()
          : null,
    );
  }
}

class TtRule {
  const TtRule(this.stop, this.days, this.text);
  final int stop;
  final List<int> days;
  final String text;
}

class TtDirection {
  TtDirection({
    required this.nums,
    required this.title,
    required this.info,
    this.effective,
    this.winter,
    this.rules,
    required this.stops,
    required this.trips,
  });
  final List<String> nums;
  final String title;
  final String info;
  final String? effective;

  /// [[month, day], [month, day]].
  final ((int, int), (int, int))? winter;
  final List<TtRule>? rules;
  final List<String> stops;
  final List<TtTrip> trips;
  final Map<String, int> _terminus = {};

  factory TtDirection.fromJson(Object? json) {
    final m = asMap(json);
    ((int, int), (int, int))? winter;
    final w = asList(m['winter']);
    if (w.length == 2) {
      final a = asList(w[0]), b = asList(w[1]);
      if (a.length == 2 && b.length == 2) {
        winter = ((asInt(a[0]), asInt(a[1])), (asInt(b[0]), asInt(b[1])));
      }
    }
    return TtDirection(
      nums: asStrings(m['nums']),
      title: asString(m['title']),
      info: asString(m['info']),
      effective: asStringOrNull(m['effective']),
      winter: winter,
      rules: m['rules'] is List
          ? [
              for (final r in asMaps(m['rules']))
                TtRule(
                  asInt(r['stop']),
                  asList(
                    r['days'],
                  ).whereType<num>().map((n) => n.round()).toList(),
                  asString(r['text']),
                ),
            ]
          : null,
      stops: asStrings(m['stops']),
      trips: asList(m['trips']).map(TtTrip.fromJson).toList(),
    );
  }
}

/// 오늘 — the server decides the Jeju date, day type and minute.
class TtToday {
  const TtToday({
    required this.date,
    required this.dayType,
    required this.nowMin,
    this.ms,
  });
  final String date;

  /// '평일' | '토·공휴일'.
  final String dayType;
  final int nowMin;
  final int? ms;

  TtToday withNow(int m) =>
      TtToday(date: date, dayType: dayType, nowMin: m, ms: ms);

  factory TtToday.fromJson(Object? json) {
    final m = asMap(json);
    return TtToday(
      date: asString(m['date']),
      dayType: asString(m['dayType'], '평일'),
      nowMin: asInt(m['nowMin']),
      ms: m['ms'] is num ? (m['ms'] as num).round() : null,
    );
  }
}

/// GET /api/bus/timetable.
class TtView {
  const TtView({
    required this.num,
    required this.kind,
    required this.label,
    required this.nums,
    required this.empty,
    required this.generated,
    required this.url,
    required this.today,
    required this.dirIndex,
    required this.dirMatched,
    required this.stopIndex,
    required this.directions,
  });
  final String num, kind, label;
  final List<String> nums;
  final bool empty;
  final String generated, url;
  final TtToday today;
  final int dirIndex;
  final bool dirMatched;
  final int stopIndex;
  final List<TtDirection> directions;

  factory TtView.fromJson(Object? json) {
    final m = asMap(json);
    return TtView(
      num: asString(m['num']),
      kind: asString(m['kind']),
      label: asString(m['label']),
      nums: asStrings(m['nums']),
      empty: asBool(m['empty']),
      generated: asString(m['generated']),
      url: asString(m['url']),
      today: TtToday.fromJson(m['today']),
      dirIndex: asInt(m['dirIndex'], -1),
      dirMatched: asBool(m['dirMatched']),
      stopIndex: asInt(m['stopIndex']),
      directions: asList(m['directions']).map(TtDirection.fromJson).toList(),
    );
  }
}

class TtDeparture {
  const TtDeparture({
    required this.min,
    required this.approx,
    this.no,
    this.note,
    this.flags,
    required this.trip,
    this.to,
  });
  final int min;
  final bool approx;
  final String? no;
  final String? note;
  final List<String>? flags;
  final int trip;
  final String? to;
}

String hhmm(num m) {
  final x = ((m.round() % 1440) + 1440) % 1440;
  return '${(x ~/ 60).toString().padLeft(2, '0')}:${(x % 60).toString().padLeft(2, '0')}';
}

bool _timed(int? v) => v != null && v >= 0;

List<TtTrip> tripsFor(TtDirection d, String? num) => num == null
    ? d.trips
    : d.trips.where((t) => t.no == null || t.no == num).toList();

/// officialFor — this number's part of the 「[251번] 첫차 …」 info line.
String officialFor(String info, String? num) {
  final re = RegExp(r'\[(\d{2,4}(?:-\d)?)번\]');
  final parts = <String>[];
  var last = 0;
  for (final m in re.allMatches(info)) {
    parts
      ..add(info.substring(last, m.start))
      ..add(m.group(1)!);
    last = m.end;
  }
  parts.add(info.substring(last));
  if (parts.length < 3) return info.trim();
  if (num != null) {
    for (var i = 1; i < parts.length; i += 2) {
      if (parts[i] == num) return parts[i + 1].trim();
    }
  }
  final segs = <String>[if (parts[0].trim().isNotEmpty) parts[0].trim()];
  for (var i = 1; i < parts.length; i += 2) {
    segs.add('${parts[i]}번 ${parts[i + 1].trim()}');
  }
  return segs.join(' · ');
}

bool inWinter(((int, int), (int, int))? w, String date) {
  if (w == null) return false;
  final md =
      int.parse(date.substring(5, 7)) * 100 + int.parse(date.substring(8, 10));
  final from = w.$1.$1 * 100 + w.$1.$2, to = w.$2.$1 * 100 + w.$2.$2;
  return from <= to ? md >= from && md <= to : md >= from || md <= to;
}

/// runsToday — 토·공휴일 운휴 · 동절기 미운행.
bool runsToday(TtDirection d, TtTrip t, String date, String dayType) =>
    !(dayType != '평일' && (t.flags?.contains('weekday') ?? false)) &&
    !((t.flags?.contains('winter') ?? false) && inWinter(d.winter, date));

int _weekday(String date) {
  final p = date.split('-').map(int.parse).toList();
  return DateTime.utc(p[0], p[1], p[2]).weekday % 7;
}

int lastServed(TtTrip t) {
  for (var k = t.t.length - 1; k >= 0; k--) {
    if (t.t[k] != null) return k;
  }
  return -1;
}

bool _ruleServes(TtDirection d, TtTrip t, int col, String? date) =>
    date != null &&
    col < t.t.length &&
    t.t[col] == null &&
    (d.rules?.any((r) => r.stop == col && r.days.contains(_weekday(date))) ??
        false) &&
    t.t.take(col).any((v) => v != null) &&
    t.t.skip(col + 1).any((v) => v != null);

/// timeAt — a cell's time; passing cells (-1) and weekday-rule cells are
/// interpolated between the neighbouring timed cells.
({int min, bool approx})? timeAt(
  TtTrip t,
  int col, [
  TtDirection? d,
  String? date,
]) {
  final v = col < t.t.length ? t.t[col] : null;
  if (_timed(v)) return (min: v!, approx: t.approx?.contains(col) ?? false);
  if (v != -1 && !(d != null && _ruleServes(d, t, col, date))) return null;
  var p = col - 1, n = col + 1;
  while (p >= 0 && !_timed(t.t[p])) {
    p--;
  }
  while (n < t.t.length && !_timed(t.t[n])) {
    n++;
  }
  if (p < 0 || n >= t.t.length) return null;
  final a = t.t[p]!, b = t.t[n]!;
  return (min: (a + (b - a) * (col - p) / (n - p)).round(), approx: true);
}

int terminusOf(TtDirection d, String? no) => d._terminus.putIfAbsent(
  no ?? '',
  () => [
    -1,
    ...d.trips
        .where((t) => no == null || t.no == null || t.no == no)
        .map(lastServed),
  ].reduce(math.max),
);

String? endOf(TtDirection d, TtTrip t) {
  final k = lastServed(t);
  if (k < 0 || k >= terminusOf(d, t.no)) return null;
  return t.end?.$2 ?? d.stops[k];
}

/// departuresAt — times leaving a stop cell (fastest first).
List<TtDeparture> departuresAt(
  TtDirection d,
  String? num,
  int col, {
  TtToday? today,
  int? alightCol,
  bool arrivals = false,
  String? date,
}) {
  final out = <TtDeparture>[];
  final day = today?.date ?? date;
  for (var i = 0; i < d.trips.length; i++) {
    final t = d.trips[i];
    if (num != null && t.no != null && t.no != num) continue;
    if (today != null && !runsToday(d, t, today.date, today.dayType)) continue;
    if (!arrivals && col >= lastServed(t)) continue;
    if (alightCol != null &&
        alightCol > col &&
        !((alightCol < t.t.length && t.t[alightCol] != null) ||
            _ruleServes(d, t, alightCol, day))) {
      continue;
    }
    final x = timeAt(t, col, d, day);
    if (x != null) {
      out.add(
        TtDeparture(
          min: x.min,
          approx: x.approx,
          no: t.no,
          note: t.note,
          flags: t.flags,
          trip: i,
          to: endOf(d, t),
        ),
      );
    }
  }
  _stableSort(out, (a, b) => a.min.compareTo(b.min));
  return out;
}

void _stableSort<T>(List<T> xs, int Function(T a, T b) cmp) {
  final indexed = [for (var i = 0; i < xs.length; i++) (i, xs[i])];
  indexed.sort((a, b) {
    final c = cmp(a.$2, b.$2);
    return c != 0 ? c : a.$1.compareTo(b.$1);
  });
  for (var i = 0; i < xs.length; i++) {
    xs[i] = indexed[i].$2;
  }
}

/// effMin — before 03:00 last night's after-midnight trips (≥ 1440) count
/// one day earlier.
int effMin(int min, int nowMin) =>
    nowMin < 180 && min >= 1440 ? min - 1440 : min;

bool isPast(int min, int nowMin) =>
    effMin(min, nowMin) < nowMin || (nowMin < 180 && min >= 1200 && min < 1440);

List<TtDeparture> nextDepartures(
  TtDirection d,
  String? num,
  int col,
  TtToday today, [
  int limit = 3,
  int? alightCol,
]) {
  final now = today.nowMin;
  final xs = departuresAt(
    d,
    num,
    col,
    today: today,
    alightCol: alightCol,
  ).where((x) => !isPast(x.min, now)).toList();
  _stableSort(xs, (a, b) => effMin(a.min, now).compareTo(effMin(b.min, now)));
  return xs.take(limit).toList();
}

/// The server-aligned clock taken when a response arrives.
class TtClock {
  const TtClock(this.nowMin, this.start, this.offset);
  final int nowMin;
  final int start;
  final int offset;
}

TtClock ttClock(TtToday today, int receivedAt) {
  final ms = today.ms;
  if (ms == null) return TtClock(today.nowMin, receivedAt, 0);
  return TtClock(
    today.nowMin,
    ms - ((ms % 60000) + 60000) % 60000,
    ms - receivedAt,
  );
}

/// clockMin — never below the minute the server gave.
int clockMin(TtClock c, int now) =>
    c.nowMin + (math.max(0, now + c.offset - c.start) / 60000).floor();

const ttRetryMs = 30000;

/// ttRollover — refetch once the counted minute reaches 1440 (not while
/// busy; 30 s after a failure, or at once if the device clock went back).
bool ttRollover(
  int min, {
  required bool busy,
  required int? failedAt,
  required int now,
}) =>
    min >= 1440 &&
    !busy &&
    (failedAt == null || now - failedAt >= ttRetryMs || now < failedAt);

/// 방향(-1 = 아직 모름) · 정류장 칸 · 번호(null = 모두) · 펼친 차편.
class TtPick {
  const TtPick({required this.dir, required this.col, this.num, this.sel});
  final int dir;
  final int col;
  final String? num;
  final int? sel;
  TtPick copyWith({
    int? dir,
    int? col,
    Object? num = _keep,
    Object? sel = _keep,
  }) => TtPick(
    dir: dir ?? this.dir,
    col: col ?? this.col,
    num: identical(num, _keep) ? this.num : num as String?,
    sel: identical(sel, _keep) ? this.sel : sel as int?,
  );
  @override
  bool operator ==(Object other) =>
      other is TtPick &&
      other.dir == dir &&
      other.col == col &&
      other.num == num &&
      other.sel == sel;
  @override
  int get hashCode => Object.hash(dir, col, num, sel);
  @override
  String toString() => 'TtPick($dir, $col, $num, $sel)';
}

const _keep = Object();

TtPick firstPick(TtView v) {
  final known = v.dirMatched || v.directions.length <= 1;
  return TtPick(
    dir: v.empty ? -1 : (known ? math.max(0, v.dirIndex) : -1),
    col: math.max(0, v.stopIndex),
    num: v.nums.length > 1 ? v.num : null,
  );
}

TtPick keepPick(TtView prev, TtView next, TtPick p) {
  final first = firstPick(next);
  final od = p.dir >= 0 && !prev.empty && p.dir < prev.directions.length
      ? prev.directions[p.dir]
      : null;
  if (od == null || next.empty) return first;
  final dir =
      p.dir < next.directions.length && next.directions[p.dir].title == od.title
      ? p.dir
      : next.directions.indexWhere((x) => x.title == od.title);
  if (dir < 0) return first;
  final nd = next.directions[dir];
  final name = p.col < od.stops.length ? od.stops[p.col] : null;
  final found = name == null
      ? -1
      : (p.col < nd.stops.length && nd.stops[p.col] == name
            ? p.col
            : nd.stops.indexOf(name));
  final num = p.num == null || next.nums.contains(p.num) ? p.num : first.num;
  final ot = p.sel != null && found >= 0 && p.sel! < od.trips.length
      ? od.trips[p.sel!]
      : null;
  final nt = p.sel != null && p.sel! < nd.trips.length
      ? nd.trips[p.sel!]
      : null;
  final sel =
      ot != null &&
          nt != null &&
          ot.no == nt.no &&
          ot.t.join(',') == nt.t.join(',')
      ? p.sel
      : null;
  return TtPick(
    dir: dir,
    col: found >= 0 ? found : (dir == first.dir ? first.col : 0),
    num: num,
    sel: sel,
  );
}

/// normStop — '제주시청(광양방면)' → '제주시청' etc.
String normStop(Object? s) {
  var x = (s is String
      ? s
      : s == null
      ? ''
      : '$s');
  if (x.length > 80) x = x.substring(0, 80);
  return x
      .replaceAll(RegExp(r'\([^)]*\)|\[[^\]]*\]|（[^）]*）'), '')
      .replaceAll(RegExp('제주국제공항|국제공항'), '공항')
      .replaceAll(RegExp(r'버스\s*터미널'), '터미널')
      .replaceAll('고등학교', '고')
      .replaceAll('중학교', '중')
      .replaceAll('초등학교', '초')
      .replaceAll('대학교', '대')
      .replaceAll(RegExp('환승정류장|정류장|정류소|종점|하차전용|출발지'), '')
      .replaceAll(RegExp(r'앞$'), '')
      .replaceAll(RegExp(r'[\s·.,\-→>~]'), '')
      .replaceAll(RegExp(r'\d+$'), '');
}

List<String> _bigrams(String s) => [
  for (var i = 0; i < s.length - 1; i++) s.substring(i, i + 2),
];

double nameScore(String a, String b) {
  final x = normStop(a), y = normStop(b);
  if (x.isEmpty || y.isEmpty) return 0;
  if (x == y) return 1;
  final aa = _bigrams(x), bb = _bigrams(y);
  if (aa.isEmpty || bb.isEmpty) return 0;
  final inter = aa.where(bb.contains).length;
  return 2 * inter / (aa.length + bb.length);
}

List<int> matchStops(TtDirection d, Object? name) {
  if (name == null || (name is String && name.isEmpty)) return const [];
  final sc = [
    for (var k = 0; k < d.stops.length; k++)
      (k, nameScore(d.stops[k], '$name')),
  ];
  final best = sc.fold<double>(0, (m, x) => math.max(m, x.$2));
  return best >= 0.9
      ? [
          for (final x in sc)
            if (x.$2 == best) x.$1,
        ]
      : const [];
}

int matchStop(TtDirection d, Object? name) {
  final m = matchStops(d, name);
  return m.isEmpty ? -1 : m.first;
}
