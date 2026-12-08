/// Labels and small helpers of WeatherLivePage.tsx / WeatherMap.tsx. Korean
/// strings are i18n keys, translated where drawn.
library;

import 'dart:math' as math;
import 'dart:ui' show Color;

import '../../i18n/locales.dart';
import '../../i18n/msg.dart';
import '../../models/categories.dart' show BadgeTone;
import '../../models/course_place.dart' show LatLon;
import '../../models/json.dart' show jsRound;

/// 강수 형태 (PTY).
const Map<int, String> ptyLabel = {
  0: '강수 없음',
  1: '비',
  2: '비/눈',
  3: '눈',
  5: '빗방울',
  6: '빗방울/눈날림',
  7: '눈날림',
};

/// 하늘 상태 (SKY).
const Map<int, String> skyCodeLabel = {1: '맑음', 3: '구름많음', 4: '흐림'};

const windDirs = [
  '북',
  '북북동',
  '북동',
  '동북동',
  '동',
  '동남동',
  '남동',
  '남남동',
  '남',
  '남남서',
  '남서',
  '서남서',
  '서',
  '서북서',
  '북서',
  '북북서',
];

/// Wind direction key for [deg] (null → null).
String? windDirKey(num? deg) =>
    deg == null ? null : windDirs[jsRound(deg / 22.5) % 16];

String windName(num? deg, Translate t) {
  final k = windDirKey(deg);
  return k == null ? '–' : t(k);
}

typedef WeatherPreset = ({String name, double lat, double lon});

const List<WeatherPreset> weatherPresets = [
  (name: '백록담', lat: 33.3617, lon: 126.5292),
  (name: '윗세오름', lat: 33.3623, lon: 126.5181),
  (name: '성판악', lat: 33.3851, lon: 126.6194),
  (name: '어리목', lat: 33.393, lon: 126.4959),
  (name: '제주시', lat: 33.5141, lon: 126.5297),
  (name: '서귀포', lat: 33.2462, lon: 126.5653),
];

/// The server's JEJU_BOX for /api/kma/now (server.ts) — checked on the
/// client so taps on the sea never call the API.
abstract final class JejuBox {
  static const latMin = 33.0, latMax = 33.75, lonMin = 125.9, lonMax = 127.1;
  static bool contains(double lat, double lon) =>
      lat >= latMin && lat <= latMax && lon >= lonMin && lon <= lonMax;

  /// The server's 400 message, shown as the hint.
  static const message = '제주 범위(위도 33.0–33.75, 경도 125.9–127.1) 밖입니다';
}

/// 'yyyyMMddHHmm' → 'MM/DD HH:MM' (kstLabel); '–' when short.
String kstLabel(String? s) => s != null && s.length >= 12
    ? '${s.substring(4, 6)}/${s.substring(6, 8)} ${s.substring(8, 10)}:${s.substring(10, 12)}'
    : '–';

/// JS `v.toFixed(d) + unit`; '–' when missing.
String fmt(num? v, [int d = 1, String unit = '']) =>
    v == null || v.isNaN ? '–' : '${v.toDouble().toStringAsFixed(d)}$unit';

/// '{h}시' for a forecast time 'yyyyMMddHHmm'.
String hourLabel(String time, Translate t) =>
    t('{h}시', {'h': time.length >= 10 ? time.substring(8, 10) : ''});

/// Equirectangular distance in km (WeatherLivePage distKm).
double distKm(LatLon a, LatLon b) {
  final dx =
      (a.lon - b.lon) *
      111.32 *
      math.cos(((a.lat + b.lat) / 2) * math.pi / 180);
  final dy = (a.lat - b.lat) * 111.32;
  return math.sqrt(dx * dx + dy * dy);
}

BadgeTone rainTone(num? mm) => mm == null || mm < 0.1
    ? BadgeTone.slate
    : mm < 3
    ? BadgeTone.green
    : mm < 15
    ? BadgeTone.amber
    : BadgeTone.red;

String rainLabel(num? mm) => mm == null
    ? '–'
    : mm < 0.1
    ? '강수 없음'
    : mm < 3
    ? '약한 비'
    : mm < 15
    ? '보통 비'
    : '강한 비';

/// 기온 → 색 (Halla-GeoData temp ramp).
Color tempColor(num? t) {
  if (t == null) return const Color(0xFF9CA3AF);
  const ramp = <(num, int)>[
    (-5, 0xFF2C4EA3),
    (5, 0xFF6FA3E0),
    (12, 0xFFCFE3F5),
    (20, 0xFFF7D58C),
    (27, 0xFFF09A3E),
    (99, 0xFFC0392B),
  ];
  for (final (lim, c) in ramp) {
    if (t < lim) return Color(c);
  }
  return Color(ramp.last.$2);
}

/// `toLocaleTimeString(LOCALE_TAG, {hour:'2-digit', minute:'2-digit',
/// timeZone:'Asia/Seoul'})` for an ISO instant (Node 24 output per locale).
String kstTimeLabel(String iso, AppLocale locale) {
  final d = DateTime.tryParse(iso);
  if (d == null) return '';
  final k = d.toUtc().add(const Duration(hours: 9));
  final h = k.hour, m = k.minute.toString().padLeft(2, '0');
  final h12 = (h % 12 == 0 ? 12 : h % 12).toString().padLeft(2, '0');
  final h24 = h.toString().padLeft(2, '0');
  final pm = h >= 12;
  return switch (locale) {
    AppLocale.ko => '${pm ? '오후' : '오전'} $h12:$m',
    AppLocale.en => '$h12:$m ${pm ? 'PM' : 'AM'}',
    AppLocale.zhTW || AppLocale.yue => '${pm ? '下午' : '上午'}$h12:$m',
    AppLocale.ms => '$h12:$m ${pm ? 'PTG' : 'PG'}',
    AppLocale.id => '$h24.$m',
    AppLocale.ja || AppLocale.zh || AppLocale.th => '$h24:$m',
    AppLocale.ru || AppLocale.es || AppLocale.vi => '$h24:$m',
  };
}

/// `toLocaleString('ko-KR', {month, day, hour, minute: '2-digit',
/// hour12: false, timeZone: 'Asia/Seoul'})` + ' KST' (warning check time).
String kstKoStamp(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return '';
  final k = d.toUtc().add(const Duration(hours: 9));
  String p(int v) => v.toString().padLeft(2, '0');
  return '${p(k.month)}. ${p(k.day)}. ${p(k.hour)}:${p(k.minute)} KST';
}
