/// Pure rules of the place sheet (PlaceSheet.tsx openState · feeShort,
/// schedule.ts wxLabel · isRainy, jeju.ts kakaoToUrl · placePageUrl).
library;

import '../../models/course_place.dart';
import '../../models/weather.dart';

/// 영업 중 · 열기 전 · 끝남.
enum OpenKind { open, before, after }

/// openState(open, close) at [nowMin] (KST minutes since midnight) — the
/// representative hours, overnight hours (close ≤ open) included. null when
/// either time is missing.
({OpenKind k, int at})? openState(int? open, int? close, int nowMin) {
  if (open == null || close == null) return null;
  final overnight = close <= open;
  final end = overnight ? close + 24 * 60 : close;
  final cur = overnight && nowMin < open ? nowMin + 24 * 60 : nowMin;
  if (cur < open) return (k: OpenKind.before, at: open);
  if (cur >= end) return (k: OpenKind.after, at: close);
  return (k: OpenKind.open, at: close);
}

final _free = RegExp('무료|free', caseSensitive: false);
final _wonAmount = RegExp(r'\d[\d,]*\s?원');
final _firstWon = RegExp(r'\d{1,3}(?:,\d{3})+\s?원|\d+\s?원');

/// The 요약 칸 fee: '무료' (Korean key) when the text says free without an
/// amount, otherwise the first amount ('2,000원'), or null.
String? feeShortOf(String value) {
  if (_free.hasMatch(value) && !_wonAmount.hasMatch(value)) return '무료';
  return _firstWon.firstMatch(value)?.group(0);
}

/// schedule.ts wxLabel (Korean keys).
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

const _rainCodes = {
  51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 71, 73, 75, 77, 80, 81, 82, 85, //
  86, 95, 96, 99,
};

/// schedule.ts isRainy.
bool isRainy(DayWx w) =>
    (w.rain ?? 0) >= 5 ||
    (w.prob ?? 0) >= 60 ||
    (w.code != null && _rainCodes.contains(w.code));

/// jeju.ts kakaoToUrl — Google directions for a Google-geocoded place.
String kakaoToUrl(String name, CoursePlace p) => p.isGoogle
    ? 'https://www.google.com/maps/dir/?api=1&destination=${p.lat},${p.lon}'
    : 'https://map.kakao.com/link/to/${Uri.encodeComponent(name)},${p.lat},${p.lon}';

/// jeju.ts placePageUrl.
String? placePageUrl(CoursePlace p) => p.kid != null
    ? 'https://place.map.kakao.com/${p.kid}'
    : p.nid != null
    ? 'https://map.naver.com/p/entry/place/${p.nid}'
    : null;

/// Food/cafe catalogue places do not show hours (Hub places do).
bool showsHours(CoursePlace p) =>
    p.cat != CourseCat.stay &&
    (!(p.cat == CourseCat.food || p.cat == CourseCat.cafe) ||
        p.id.startsWith('hub-'));

/// JS Number.toFixed(5) for the 좌표 line.
String fixed5(double v) => v.isFinite ? v.toStringAsFixed(5) : 'NaN';

/// '1,234' (toLocaleString for the visitor count).
String groupInt(num n) {
  final s = n.round().abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}
