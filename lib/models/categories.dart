import 'dart:ui' show Color;

import 'course_place.dart';

/// 분류 표 (client/features/course/jeju.ts CATS). `label`/`short` are i18n keys.
/// `color` = border/accent, `tint` = icon/chip background, `ink` = line icon.
class CatDef {
  const CatDef({
    required this.key,
    required this.label,
    required this.short,
    required this.color,
    required this.tint,
    required this.ink,
    required this.icon,
  });
  final CourseCat key;
  final String label;
  final String short;
  final Color color;
  final Color tint;
  final Color ink;
  final String icon;
}

/// Order matters (chips, legends) — copied from jeju.ts.
const List<CatDef> cats = [
  CatDef(
    key: CourseCat.leisure,
    label: '레저·스포츠',
    short: '레저',
    color: Color(0xFF14B8A6),
    tint: Color(0xFFCCFBF1),
    ink: Color(0xFF0F766E),
    icon: '🏄',
  ),
  CatDef(
    key: CourseCat.herit,
    label: '문화·역사',
    short: '문화',
    color: Color(0xFFF59E0B),
    tint: Color(0xFFFEF3C7),
    ink: Color(0xFFB45309),
    icon: '🏛️',
  ),
  CatDef(
    key: CourseCat.art,
    label: '예술·전시',
    short: '전시',
    color: Color(0xFFF43F5E),
    tint: Color(0xFFFFE4E6),
    ink: Color(0xFFBE123C),
    icon: '🎨',
  ),
  CatDef(
    key: CourseCat.heal,
    label: '힐링·생태·체험',
    short: '힐링',
    color: Color(0xFF22C55E),
    tint: Color(0xFFDCFCE7),
    ink: Color(0xFF15803D),
    icon: '🌿',
  ),
  CatDef(
    key: CourseCat.activity,
    label: '테마파크·체험',
    short: '테마',
    color: Color(0xFFA855F7),
    tint: Color(0xFFF3E8FF),
    ink: Color(0xFF7E22CE),
    icon: '🎡',
  ),
  CatDef(
    key: CourseCat.sea,
    label: '해양·자연경관',
    short: '바다',
    color: Color(0xFF0EA5E9),
    tint: Color(0xFFE0F2FE),
    ink: Color(0xFF0369A1),
    icon: '🌊',
  ),
  CatDef(
    key: CourseCat.food,
    label: '맛집·시장',
    short: '맛집',
    color: Color(0xFFF472B6),
    tint: Color(0xFFFCE7F3),
    ink: Color(0xFFBE185D),
    icon: '🍽️',
  ),
  CatDef(
    key: CourseCat.cafe,
    label: '카페·베이커리',
    short: '카페',
    color: Color(0xFFD4A05A),
    tint: Color(0xFFFAF0DF),
    ink: Color(0xFF8A5A1C),
    icon: '☕',
  ),
  CatDef(
    key: CourseCat.stay,
    label: '숙박',
    short: '숙박',
    color: Color(0xFF94A3B8),
    tint: Color(0xFFF1F5F9),
    ink: Color(0xFF475569),
    icon: '🛏️',
  ),
  CatDef(
    key: CourseCat.hike,
    label: '올레·한라산',
    short: '걷기',
    color: Color(0xFFFB923C),
    tint: Color(0xFFFFEDD5),
    ink: Color(0xFFC2410C),
    icon: '⛰️',
  ),
];

/// `CAT[key]`.
final Map<CourseCat, CatDef> catOf = {for (final c in cats) c.key: c};

/// 주유소 (jeju.ts FUEL_CAT) — shown instead of the place's own category.
const fuelCat = CatDef(
  key: CourseCat.activity,
  label: '주유소',
  short: '주유소',
  color: Color(0xFFF97316),
  tint: Color(0xFFFFEDD5),
  ink: Color(0xFF9A3412),
  icon: '⛽',
);

/// Map pin colours for Hub kinds (CourseMap.tsx): fuel / charging / camping.
const hubPinColors = <HubKind, ({Color color, Color tint, Color ink})>{
  HubKind.fuel: (
    color: Color(0xFFF97316),
    tint: Color(0xFFFFEDD5),
    ink: Color(0xFF9A3412),
  ),
  HubKind.charging: (
    color: Color(0xFF0891B2),
    tint: Color(0xFFCFFAFE),
    ink: Color(0xFF155E75),
  ),
  HubKind.camping: (
    color: Color(0xFFD97706),
    tint: Color(0xFFFEF3C7),
    ink: Color(0xFF92400E),
  ),
};

/// jeju.ts placeCategory — fuel stations show as 주유소.
CatDef placeCategory(CoursePlace p) =>
    p.hub?.kind == HubKind.fuel ? fuelCat : catOf[p.cat]!;

/// Pin colours for a place (fuel/charging/camping override the category).
({Color color, Color tint, Color ink}) placePinColors(CoursePlace p) {
  final o = p.hub == null ? null : hubPinColors[p.hub!.kind];
  if (o != null) return o;
  final c = catOf[p.cat]!;
  return (color: c.color, tint: c.tint, ink: c.ink);
}

/// BADGE_LABEL (i18n keys).
const badgeLabel = <CourseBadge, String>{
  CourseBadge.k100: '한국관광 100선',
  CourseBadge.unesco: '유네스코 세계유산',
  CourseBadge.bf: '열린관광지',
  CourseBadge.bfj: '무장애 여행지',
  CourseBadge.drama: '드라마 촬영지',
};

/// Badge tones (components/ui.tsx Tone).
enum BadgeTone { slate, green, amber, red, blue, purple }

/// jeju.ts badgeTone.
BadgeTone badgeTone(CourseBadge b) => switch (b) {
  CourseBadge.k100 => BadgeTone.amber,
  CourseBadge.unesco => BadgeTone.purple,
  CourseBadge.bf => BadgeTone.green,
  CourseBadge.drama => BadgeTone.red,
  CourseBadge.bfj => BadgeTone.blue,
};

/// Server ZONES names (jeju.ts ZONE_NAMES; i18n keys).
const zoneNames = <String, String>{
  'JC': '제주시 원도심',
  'NE': '조천·구좌',
  'E': '성산·우도',
  'SE': '표선·남원',
  'S': '서귀포 시내',
  'SW': '중문',
  'W2': '안덕·대정',
  'W': '한림·애월',
};

/// Zone keys accepted for stored Hub places.
const zoneKeys = ['JC', 'NE', 'E', 'SE', 'S', 'SW', 'W2', 'W'];
