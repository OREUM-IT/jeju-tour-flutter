/// 제주 날씨 board geometry (client/features/home/home-weather-regions.ts):
/// the 13 travel regions, the island projection shared with jeju-relief.json,
/// pin placement per layout and the leader lines. Pure Dart.
library;

import 'dart:math' as math;
import 'dart:ui' show Size;

import '../../data/kma_client.dart';
import '../../models/course_place.dart' show LatLon;

/// small (map < 320 px wide) · narrow (< 400) · wide · desktop (map ≥ 600 px
/// tall, i.e. viewports ≥ 640 px).
enum WeatherLabelLayout { small, narrow, wide, desktop }

typedef Offset2 = (double, double);

/// Home labels represent travel areas; [stn] always refers to an actual KMA
/// station. [label] is the offset (px) from the station dot to the centre of
/// a typical pin box, per layout.
class HomeWeatherRegion {
  const HomeWeatherRegion({
    required this.stn,
    required this.forecastKey,
    required this.forecastName,
    required this.name,
    required this.label,
    this.forecastPoint,
  });
  final int stn;
  final String forecastKey;
  final String forecastName;
  final String name;
  final Map<WeatherLabelLayout, Offset2> label;

  /// Short-term forecasts use this point instead of the station (함덕).
  final LatLon? forecastPoint;
}

Map<WeatherLabelLayout, Offset2> _l(
  Offset2 small,
  Offset2 narrow,
  Offset2 wide,
  Offset2 desktop,
) => {
  WeatherLabelLayout.small: small,
  WeatherLabelLayout.narrow: narrow,
  WeatherLabelLayout.wide: wide,
  WeatherLabelLayout.desktop: desktop,
};

final List<HomeWeatherRegion> homeWeatherRegions = List.unmodifiable([
  HomeWeatherRegion(
    stn: 725,
    forecastKey: 'E',
    forecastName: '성산·우도',
    name: '우도',
    label: _l((7, -36), (7, -36), (0, -44), (0, -50)),
  ),
  HomeWeatherRegion(
    stn: 793,
    forecastKey: 'W2',
    forecastName: '안덕·대정',
    name: '모슬포',
    label: _l((22, 36), (0, 36), (-12, 44), (-28, 50)),
  ),
  HomeWeatherRegion(
    stn: 781,
    forecastKey: 'NE',
    forecastName: '조천·구좌',
    name: '구좌',
    label: _l((22, 36), (-26, -36), (18, 44), (26, 50)),
  ),
  HomeWeatherRegion(
    stn: 792,
    forecastKey: 'SE',
    forecastName: '표선·남원',
    name: '표선',
    label: _l((65, 77), (25, 0), (18, 48), (-44, -44)),
  ),
  HomeWeatherRegion(
    stn: 779,
    forecastKey: 'W',
    forecastName: '한림·애월',
    name: '한림',
    label: _l((-22, -36), (25, 20), (36, 20), (-49, -41)),
  ),
  HomeWeatherRegion(
    stn: 893,
    forecastKey: 'W',
    forecastName: '한림·애월',
    name: '애월',
    label: _l((-13, -96), (-22, -66), (0, -44), (28, -50)),
  ),
  HomeWeatherRegion(
    stn: 184,
    forecastKey: 'JC',
    forecastName: '제주시 원도심',
    name: '제주',
    label: _l((-13, -40), (-22, -36), (-12, -44), (28, -50)),
  ),
  HomeWeatherRegion(
    stn: 189,
    forecastKey: 'S',
    forecastName: '서귀포 시내',
    name: '서귀포',
    label: _l((0, 122), (0, 36), (-12, 44), (28, 50)),
  ),
  HomeWeatherRegion(
    stn: 328,
    forecastKey: 'SW',
    forecastName: '중문',
    name: '중문',
    label: _l((7, -36), (0, 40), (-12, 44), (0, 50)),
  ),
  HomeWeatherRegion(
    stn: 871,
    forecastKey: 'summit',
    forecastName: '한라산 정상',
    name: '한라산',
    label: _l((27, -10), (25, -10), (36, 0), (26, -44)),
  ),
  HomeWeatherRegion(
    stn: 185,
    forecastKey: 'W2',
    forecastName: '안덕·대정',
    name: '고산',
    label: _l((7, 156), (-7, -36), (-12, -44), (47, -22)),
  ),
  HomeWeatherRegion(
    stn: 780,
    forecastKey: 'SE',
    forecastName: '표선·남원',
    name: '남원',
    label: _l((0, 40), (13, 36), (0, 44), (60, 0)),
  ),
  // Current readings use nearby Daeheul AWS; short-term forecasts use Hamdeok beach.
  HomeWeatherRegion(
    stn: 330,
    forecastKey: 'NE',
    forecastName: '조천·구좌',
    name: '함덕',
    label: _l((13, -40), (-7, -36), (12, -50), (54, -46)),
    forecastPoint: LatLon(33.5433, 126.66969),
  ),
]);

HomeWeatherRegion? regionOf(int? stn) {
  for (final r in homeWeatherRegions) {
    if (r.stn == stn) return r;
  }
  return null;
}

String weatherPointPath(LatLon s) => KmaClient.nowPath(s.lat, s.lon);

String weatherRegionPointPath(LatLon s, [HomeWeatherRegion? region]) =>
    weatherPointPath(region?.forecastPoint ?? s);

/// Geographic positions share the 800×500 frame of the island drawing.
Offset2 projectWeatherPoint(double lon, double lat) =>
    ((lon - 126.1) / .93 * 100, (33.65 - lat) / .5 * 100);

/// Station dot in map pixels — the same transform as the island drawing
/// (xMidYMid meet).
Offset2 weatherStationPoint(Size map, LatLon s) {
  final (x, y) = projectWeatherPoint(s.lon, s.lat);
  final scale = math.min(map.width / 800, map.height / 500);
  return (
    (map.width - 800 * scale) / 2 + x * 8 * scale,
    (map.height - 500 * scale) / 2 + y * 5 * scale,
  );
}

WeatherLabelLayout weatherLabelLayout(Size map) => map.height >= 600
    ? WeatherLabelLayout.desktop
    : map.width < 320
    ? WeatherLabelLayout.small
    : map.width < 400
    ? WeatherLabelLayout.narrow
    : WeatherLabelLayout.wide;

/// Typical (Korean) pin box — the label offsets point at its centre.
Offset2 weatherPinTypical(Size map) =>
    weatherLabelLayout(map) == WeatherLabelLayout.desktop ? (88, 72) : (44, 67);

/// Largest pin box, used before a pin has been measured.
Offset2 weatherPinBox(Size map, HomeWeatherRegion region) {
  final desktop = weatherLabelLayout(map) == WeatherLabelLayout.desktop;
  final nearby = region.stn == 330, reading = region.stn == 185;
  return desktop
      ? (112, 90.0 + (nearby ? 12 : 0) + (reading ? 22 : 0))
      : (
          math.min(map.width * .22, 54),
          82.0 + (nearby ? 26 : 0) + (reading ? 15 : 0),
        );
}

/// -1 left/top · 0 straddling · 1 right/bottom.
typedef Side = int;

/// [at] is the attach point; [anchor] says on which side of the dot the pin
/// sits on each axis, so pins grow away from their dot.
class WeatherPinPlace {
  const WeatherPinPlace(this.at, this.anchor);
  final Offset2 at;
  final (Side, Side) anchor;
  @override
  String toString() => 'WeatherPinPlace($at, $anchor)';
}

WeatherPinPlace weatherLabelPlace(
  Size map,
  LatLon s,
  HomeWeatherRegion region, [
  Offset2? size,
]) {
  final (x, y) = weatherStationPoint(map, s);
  final (dx, dy) = region.label[weatherLabelLayout(map)]!;
  final (tw, th) = weatherPinTypical(map);
  final (w, h) = size ?? weatherPinBox(map, region);
  Side side(double d, double half) => d >= half
      ? 1
      : d <= -half
      ? -1
      : 0;
  (Side, double) fit(Side a, double at, double size, double len) =>
      at - size * (1 - a) / 2 < 1
      ? (1, 1)
      : at + size * (1 + a) / 2 > len - 1
      ? (-1, len - 1)
      : (a, at);
  final sx = side(dx, tw / 2), sy = side(dy, th / 2);
  final (ax, xx) = fit(sx, x + dx - sx * tw / 2, w, map.width);
  final (ay, yy) = fit(sy, y + dy - sy * th / 2, h, map.height);
  return WeatherPinPlace((xx, yy), (ax, ay));
}

/// The CSS translate of the web pin, as fractions of the pin box.
Offset2 weatherPinTranslate((Side, Side) anchor) =>
    ((anchor.$1 - 1) / 2, (anchor.$2 - 1) / 2);

/// CSS transform text (tests).
String weatherPinTransform((Side, Side) anchor) =>
    'translate(${(anchor.$1 - 1) * 50}%, ${(anchor.$2 - 1) * 50}%)';

/// Actual pin box [left, top, right, bottom].
(double, double, double, double) weatherPinRect(
  WeatherPinPlace place,
  Offset2 size,
) {
  final (w, h) = size;
  final x0 = place.at.$1 - w * (1 - place.anchor.$1) / 2;
  final y0 = place.at.$2 - h * (1 - place.anchor.$2) / 2;
  return (x0, y0, x0 + w, y0 + h);
}

/// Leader end — from the dot towards the box centre, stopping at the box
/// edge; null when the dot touches (< 8 px) or sits inside the box.
Offset2? weatherLeaderEnd(Offset2 dot, (double, double, double, double) r) {
  final (x0, y0, x1, y1) = r;
  final dx = (x0 + x1) / 2 - dot.$1, dy = (y0 + y1) / 2 - dot.$2;
  final w = x1 - x0, h = y1 - y0;
  final edge = math.max(
    dx != 0 ? 1 - w / 2 / dx.abs() : double.negativeInfinity,
    dy != 0 ? 1 - h / 2 / dy.abs() : double.negativeInfinity,
  );
  final len = edge * math.sqrt(dx * dx + dy * dy);
  return len < 8 ? null : (dot.$1 + edge * dx, dot.$2 + edge * dy);
}

/// 高山（コサン）→ ['高山', '（コサン）'] — fold only before the bracket.
(String, String) weatherNameParts(String name) {
  final i = name.indexOf(RegExp('[（(]'));
  return i > 0 ? (name.substring(0, i), name.substring(i)) : (name, '');
}

enum WeatherPeriod {
  now('현재', 0),
  today('오늘', 0),
  tomorrow('내일', 1),
  later('모레', 2);

  const WeatherPeriod(this.label, this.offset);
  final String label;
  final int offset;
}
