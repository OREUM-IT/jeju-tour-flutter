/// 코스 그리기 — constants (route/constants.ts), DTOs (types.ts 루트 플래너),
/// control-point history, GPX (lib/gpx.ts) and plan-day import. Pure Dart.
library;

import 'dart:math' as math;
import 'dart:ui' show Color;

import '../../models/json.dart';
import '../../models/plan.dart';

typedef Pair = ({double lat, double lon});

/// RpMode.
enum RpMode {
  bike('🚴 자전거', '자전거 도로 따라가기'),
  foot('🚶 도보', '보행로·탐방로 따라가기'),
  car('🚗 자동차', '차도 따라가기'),
  line('✏️ 직선', '길이 없는 곳은 직선으로');

  const RpMode(this.label, this.desc);
  final String label, desc;

  static RpMode? parse(Object? v) => enumByName(RpMode.values, v);
}

const rpColors = [
  Color(0xFFDC2626),
  Color(0xFFEA580C),
  Color(0xFF16A34A),
  Color(0xFF0284C7),
  Color(0xFF7C3AED),
  Color(0xFF0F172A),
];

String colorHex(Color c) =>
    '#${(c.toARGB32() & 0xffffff).toRadixString(16).padLeft(6, '0')}';

Color? parseHex(String? s) {
  if (s == null || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(s)) return null;
  return Color(0xFF000000 | int.parse(s.substring(1), radix: 16));
}

/// 경사 색상 (−10%~+15%).
Color gradeColor(num g) => g <= -6
    ? const Color(0xFF1E3A8A)
    : g <= -2
    ? const Color(0xFF3B82F6)
    : g < 2
    ? const Color(0xFF22C55E)
    : g < 5
    ? const Color(0xFFEAB308)
    : g < 8
    ? const Color(0xFFF97316)
    : g < 12
    ? const Color(0xFFDC2626)
    : const Color(0xFF7F1D1D);

const gradeLegend = <(String, Color)>[
  ('≤−6%', Color(0xFF1E3A8A)),
  ('−2%', Color(0xFF3B82F6)),
  ('평지', Color(0xFF22C55E)),
  ('2~5%', Color(0xFFEAB308)),
  ('5~8%', Color(0xFFF97316)),
  ('8~12%', Color(0xFFDC2626)),
  ('12%+', Color(0xFF7F1D1D)),
];

/// The server caps control points at 60 (`[...points, p].slice(0, 60)`).
const maxControlPoints = 60;

/// GPX files are thinned to at most this many points before upload.
const maxGpxPoints = 5000;

/// Undo history depth.
const maxHistory = 50;

/// Cue.
class Cue {
  const Cue(this.raw);
  final JsonMap raw;
  num get km => raw['km'] is num ? raw['km'] as num : 0;
  String get text => asString(raw['text']);
  double? get lat => asDoubleOrNull(raw['lat']);
  double? get lon => asDoubleOrNull(raw['lon']);
  int? get nextM => asIntOrNull(raw['nextM']);
}

/// Segment (climb / descent).
class Segment {
  const Segment(this.raw);
  final JsonMap raw;
  num get fromKm => raw['fromKm'] is num ? raw['fromKm'] as num : 0;
  num get toKm => raw['toKm'] is num ? raw['toKm'] as num : 0;
  num get lengthKm => raw['lengthKm'] is num ? raw['lengthKm'] as num : 0;
  num get elevM => raw['elevM'] is num ? raw['elevM'] as num : 0;
  num get avgGrade => raw['avgGrade'] is num ? raw['avgGrade'] as num : 0;
  int get startIdx => asInt(raw['startIdx']);
  int get endIdx => asInt(raw['endIdx']);
  int get dir => asInt(raw['dir']);
}

/// One profile row [lat, lon, ele m, cumulative m, grade %].
typedef ProfilePt = ({
  double lat,
  double lon,
  double ele,
  double dist,
  double grade,
});

/// TrackAnalysis.stats.
class RouteStats {
  const RouteStats(this.raw);
  final JsonMap raw;
  num _n(String k) => raw[k] is num ? raw[k] as num : 0;
  num get distanceKm => _n('distanceKm');
  num get gainM => _n('gainM');
  num get lossM => _n('lossM');
  num get maxGrade => _n('maxGrade');
  num get minGrade => _n('minGrade');
  num get maxEle => _n('maxEle');
  num get minEle => _n('minEle');
  int get estMin => asInt(raw['estMin']);
}

/// POST /route/plan · /route/analyze.
class RouteResult {
  RouteResult(this.raw)
    : profile = [
        for (final p in asList(raw['profile']))
          if (p is List && p.length >= 5)
            (
              lat: asDouble(p[0]),
              lon: asDouble(p[1]),
              ele: asDouble(p[2]),
              dist: asDouble(p[3]),
              grade: asDouble(p[4]),
            ),
      ],
      line = asPairs(raw['line']),
      cues = asMaps(raw['cues']).map(Cue.new).toList(),
      climbs = asMaps(raw['climbs']).map(Segment.new).toList(),
      descents = asMaps(raw['descents']).map(Segment.new).toList();
  final JsonMap raw;
  final List<ProfilePt> profile;
  final List<Pair> line;
  final List<Cue> cues;
  final List<Segment> climbs, descents;
  RouteStats get stats => RouteStats(asMap(raw['stats']));
}

/// PresetListItem.
class PresetItem {
  const PresetItem(this.raw);
  final JsonMap raw;
  String get id => asString(raw['id']);
  String get group => asString(raw['group']);
  String get name => asString(raw['name']);
}

/// Groups presets in first-seen order (the web's reduce).
Map<String, List<PresetItem>> groupPresets(List<PresetItem> list) {
  final out = <String, List<PresetItem>>{};
  for (final p in list) {
    (out[p.group] ??= []).add(p);
  }
  return out;
}

/// Undo/redo of control points (past ≤ 50).
class History {
  const History({
    this.past = const [],
    this.now = const [],
    this.future = const [],
  });
  final List<List<Pair>> past;
  final List<Pair> now;
  final List<List<Pair>> future;

  static const empty = History();

  History commit(List<Pair> next) {
    final p = [...past, now];
    return History(
      past: p.length > maxHistory ? p.sublist(p.length - maxHistory) : p,
      now: next,
    );
  }

  History undo() => past.isEmpty
      ? this
      : History(
          past: past.sublist(0, past.length - 1),
          now: past.last,
          future: [now, ...future],
        );

  History redo() => future.isEmpty
      ? this
      : History(
          past: [...past, now],
          now: future.first,
          future: future.sublist(1),
        );

  bool get canUndo => past.isNotEmpty;
  bool get canRedo => future.isNotEmpty;
}

/// Adds a tapped point unless the cap is reached (null = blocked).
List<Pair>? addPoint(List<Pair> points, Pair p) =>
    points.length >= maxControlPoints ? null : [...points, p];

/// ⇄ 뒤집기.
List<T> reversed<T>(List<T> xs) => xs.reversed.toList();

/// ↔ 왕복(Out & Back): there and back without repeating the far end.
List<T> outAndBack<T>(List<T> xs) =>
    xs.length < 2 ? xs : [...xs, ...xs.reversed.skip(1)];

/// 일정 Day n 동선 — the day's place coordinates (consecutive duplicates
/// within ~50 m dropped), at most 60.
List<Pair> planDayPoints(PlanDay d) {
  final pts = <Pair>[];
  for (final s in d.steps) {
    final p = s.place;
    if (p == null || !p.lat.isFinite || !p.lon.isFinite) continue;
    final last = pts.isEmpty ? null : pts.last;
    if (last == null ||
        (last.lat - p.lat).abs() + (last.lon - p.lon).abs() > 0.0005) {
      pts.add((lat: p.lat, lon: p.lon));
    }
  }
  return pts.length > maxControlPoints ? pts.sublist(0, maxControlPoints) : pts;
}

/// parseGpx — trkpt, else rtept, else wpt; ≤ [maxGpxPoints] (every k-th
/// point plus the last). Throws [FormatException] with a Korean key.
({List<Pair> coords, String? name}) parseGpx(String text) {
  if (!RegExp(r'<gpx[\s>]', caseSensitive: false).hasMatch(text)) {
    throw const FormatException('GPX 파일을 읽지 못했습니다');
  }
  List<Pair> pointsOf(String tag) {
    final re = RegExp('<$tag\\b([^>]*)>', caseSensitive: false);
    final out = <Pair>[];
    for (final m in re.allMatches(text)) {
      final attrs = m.group(1)!;
      double? attr(String n) {
        final a = RegExp('\\b$n\\s*=\\s*["\']([^"\']*)["\']').firstMatch(attrs);
        return a == null ? null : double.tryParse(a.group(1)!.trim());
      }

      final lat = attr('lat'), lon = attr('lon');
      if (lat != null && lon != null && lat.isFinite && lon.isFinite) {
        out.add((lat: lat, lon: lon));
      }
    }
    return out;
  }

  var coords = pointsOf('trkpt');
  if (coords.isEmpty) coords = pointsOf('rtept');
  if (coords.isEmpty) coords = pointsOf('wpt');
  if (coords.length < 2) throw const FormatException('GPX에 경로 좌표가 없습니다');
  final name = _gpxName(text);
  // 너무 촘촘하면 서버 전송용으로 줄임 (lib/gpx.ts: every k-th + the last).
  // The web can end at 5,001 (k-th points + the last); the sample just before
  // the last is dropped so the server never gets more than 5,000.
  final k = (coords.length / maxGpxPoints).ceil();
  if (k > 1) {
    coords = [
      for (var i = 0; i < coords.length; i++)
        if (i % k == 0 || i == coords.length - 1) coords[i],
    ];
    if (coords.length > maxGpxPoints) coords.removeAt(coords.length - 2);
  }
  return (coords: coords, name: name);
}

/// `doc.querySelector('trk > name, rte > name, metadata > name')` — the
/// first `<name>` in document order whose parent is trk, rte or metadata
/// (other children may come before it; author > name etc. do not count).
String? _gpxName(String text) {
  final tag = RegExp(r'<(/?)([A-Za-z_][\w:.-]*)[^>]*?(/?)>');
  final stack = <String>[];
  String local(String n) {
    final i = n.indexOf(':');
    return (i >= 0 ? n.substring(i + 1) : n).toLowerCase();
  }

  for (final m in tag.allMatches(text)) {
    final n = local(m.group(2)!);
    if (m.group(1) == '/') {
      final i = stack.lastIndexOf(n);
      if (i >= 0) stack.removeRange(i, stack.length);
      continue;
    }
    if (m.group(3) == '/') continue; // self-closing
    if (n == 'name' &&
        stack.isNotEmpty &&
        const {'trk', 'rte', 'metadata'}.contains(stack.last)) {
      final end = text.indexOf(
        RegExp(r'</([A-Za-z_][\w.-]*:)?name\s*>', caseSensitive: false),
        m.end,
      );
      if (end < 0) return null;
      final raw = text
          .substring(m.end, end)
          .replaceAllMapped(
            RegExp(r'<!\[CDATA\[([\s\S]*?)\]\]>'),
            (c) => c.group(1)!,
          )
          .replaceAll(RegExp(r'<[^>]*>'), '');
      final v = _unescape(raw).trim();
      return v.isEmpty ? null : v;
    }
    stack.add(n);
  }
  return null;
}

String _unescape(String s) => s
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'")
    .replaceAll('&amp;', '&');

String _esc(Object? s) => '$s'.replaceAllMapped(
  RegExp('[<>&"]'),
  (m) => const {'<': '&lt;', '>': '&gt;', '&': '&amp;', '"': '&quot;'}[m[0]]!,
);

String _num(double v) {
  if (v == v.roundToDouble() && v.abs() < 1e15) return v.toInt().toString();
  return v.toString();
}

/// buildGpx — track with `<ele>` + one `<wpt>` per cue.
String buildGpx(String name, List<ProfilePt> profile, List<Cue> cues) {
  final wpts = cues
      .where((c) => c.lat != null && c.lon != null)
      .map(
        (c) =>
            '  <wpt lat="${_num(c.lat!)}" lon="${_num(c.lon!)}"><name>${_esc(c.text)}</name></wpt>',
      )
      .join('\n');
  final trk = profile
      .map(
        (p) =>
            '      <trkpt lat="${_num(p.lat)}" lon="${_num(p.lon)}"><ele>${_num(p.ele)}</ele></trkpt>',
      )
      .join('\n');
  return '<?xml version="1.0" encoding="UTF-8"?>\n'
      '<gpx version="1.1" creator="한라산 완봉 제주 투어 플래너" xmlns="http://www.topografix.com/GPX/1/1">\n'
      '  <metadata><name>${_esc(name)}</name></metadata>\n'
      '$wpts\n'
      '  <trk><name>${_esc(name)}</name><trkseg>\n'
      '$trk\n'
      '    </trkseg></trk>\n'
      '</gpx>\n';
}

/// GPX file name (`name.replace(/[\\/:*?"<>|]/g, '_')`).
String gpxFileName(String name) =>
    '${name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')}.gpx';

/// The cue-sheet as plain text for sharing (web: a printed table).
String cueSheetText({
  required String name,
  required String summary,
  required List<Cue> cues,
  required String Function(String) t,
}) {
  final b = StringBuffer()
    ..writeln(name)
    ..writeln(summary)
    ..writeln()
    ..writeln('# · ${t('누적')} · ${t('안내')} · ${t('다음까지')}');
  for (var i = 0; i < cues.length; i++) {
    final c = cues[i];
    b.writeln(
      '${i + 1} · ${c.km} km · ${c.text}${c.nextM != null ? ' · ${c.nextM} m' : ''}',
    );
  }
  return b.toString();
}

/// Profile index under a horizontal fraction (0..1 of the plot width).
int? profileIndexAt(List<ProfilePt> profile, double distM) {
  if (profile.isEmpty) return null;
  final maxD = profile.last.dist;
  if (distM < 0 || distM > (maxD == 0 ? 1 : maxD)) return null;
  var i = 0;
  while (i < profile.length - 1 && profile[i].dist < distM) {
    i++;
  }
  return i;
}

/// Y axis bounds of the profile chart (lo/hi rounded to 50 m).
({double lo, double hi}) profileBounds(List<ProfilePt> profile) {
  final minE = profile.map((p) => p.ele).reduce(math.min);
  final maxE = profile.map((p) => p.ele).reduce(math.max);
  return (
    lo: math.max(0, ((minE - 20) / 50).floor() * 50).toDouble(),
    hi: (((maxE + 20) / 50).ceil() * 50).toDouble(),
  );
}

/// X ticks (km) of the profile chart.
List<double> profileTicksKm(double maxD) {
  final step = maxD > 50000
      ? 10.0
      : maxD > 20000
      ? 5.0
      : maxD > 8000
      ? 2.0
      : maxD > 3000
      ? 1.0
      : 0.5;
  return [for (var k = 0.0; k <= maxD / 1000; k += step) k];
}
