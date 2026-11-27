import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../models/categories.dart';
import '../../models/course_place.dart';
import '../../theme/tokens.dart';
import 'oreum_icons.dart';

/// Category line glyphs (client/features/course/catIcons.ts CAT_SVG) — 24×24,
/// stroke 2. Used by map pin design B and the category icons.
const Map<CourseCat, String> catSvg = {
  CourseCat.leisure:
      '<circle cx="16" cy="4" r="2"/><path d="m14 8-4 4 4 3-3 6M10 12l-4 1-3 5M14 8l3 4h4M9 8l4-2"/><path d="M3 22h17"/>',
  CourseCat.art:
      '<rect x="3" y="3" width="18" height="18" rx="2"/><circle cx="8" cy="8" r="1.5"/><path d="m3 17 5-5 4 4 3-6 6 7"/>',
  CourseCat.herit:
      '<path d="M2.5 10.5 12 4l9.5 6.5"/><path d="M5 10v10M19 10v10M3 20.5h18"/><path d="M9.5 20.5V15h5v5.5"/>',
  CourseCat.heal:
      '<path d="M4.5 19.5C4.5 11 10 5.5 19.5 4.5c-.5 9.5-6 15-15 15z"/><path d="M4.5 19.5 13 11"/>',
  CourseCat.activity:
      '<circle cx="12" cy="10" r="6.5"/><path d="M12 3.5v13M5.5 10h13M7.4 5.4l9.2 9.2M16.6 5.4l-9.2 9.2"/><path d="M8 21l4-4.5 4 4.5"/>',
  CourseCat.sea:
      '<path d="M3 7.5c3-2 6-2 9 0s6 2 9 0M3 12.5c3-2 6-2 9 0s6 2 9 0M3 17.5c3-2 6-2 9 0s6 2 9 0"/>',
  CourseCat.food:
      '<path d="M7 3v18M4 3v5a3 3 0 0 0 6 0V3"/><path d="M17.5 21V3C15 4.5 14 7 14 11h3.5"/>',
  CourseCat.cafe:
      '<path d="M4 9h12v5a5 5 0 0 1-5 5H9a5 5 0 0 1-5-5z"/><path d="M16 11h1.5a2.5 2.5 0 0 1 0 5H16"/><path d="M8 3c-.8.9-.8 2.1 0 3M12 3c-.8.9-.8 2.1 0 3"/>',
  CourseCat.stay:
      '<path d="M3 6v13M3 15h18v4M21 15v-3a3 3 0 0 0-3-3h-7v6"/><circle cx="7" cy="11.5" r="2"/>',
  CourseCat.hike:
      '<path d="M2.5 20 10 6.5l4.2 7.4 2-3.2 5.3 9.3z"/><path d="M8 11l2 1.8 1.8-1.6"/>',
};

/// 휠체어 — 무장애 여행지 라벨 (WHEELCHAIR_SVG).
const wheelchairSvg =
    '<circle cx="11" cy="4" r="1.6"/><path d="M11 7.5v6h5l2.5 5.5"/><path d="M11 10.5h4.5"/><path d="M8 9.5a6 6 0 1 0 7.6 8.8"/>';

/// 주유소 (FUEL_SVG).
const fuelSvg =
    '<path d="M4 21V4a1 1 0 0 1 1-1h7a1 1 0 0 1 1 1v17M3 21h11M4 10h9M13 12h2a2 2 0 0 1 2 2v3a2 2 0 0 0 4 0V8l-4-4M18 5v4h3"/>';

/// 전기차 충전소 (CourseMap pinEl).
const chargingSvg = '<path d="m13 2-8 11h6l-1 9 9-13h-6l1-7Z"/>';

/// 캠핑장 (CourseMap pinEl).
const campingSvg = '<path d="M3 20 12 4l9 16H3Z M9 20l3-6 3 6 M10 2l4 3"/>';

/// The glyph markup for a place: hub kinds first, then the category.
String placeGlyph(CoursePlace p) => switch (p.hub?.kind) {
  HubKind.fuel => fuelSvg,
  HubKind.charging => chargingSvg,
  HubKind.camping => campingSvg,
  _ => catSvg[p.cat]!,
};

/// Raw stroke glyph at [size] in [color] (svgIcon).
class StrokeGlyph extends StatelessWidget {
  const StrokeGlyph(
    this.markup, {
    super.key,
    required this.size,
    required this.color,
    this.strokeWidth = 2,
  });
  final String markup;
  final double size;
  final Color color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SvgPicture.string(
      strokeSvg(markup, color: color, strokeWidth: strokeWidth),
      width: size,
      height: size,
    ),
  );
}

/// 분류색 선 아이콘만 (CatGlyph) — light/orange use the deep `ink`, dark the
/// bright category colour so it reads on every surface.
class CatGlyph extends StatelessWidget {
  const CatGlyph(this.cat, {super.key, this.fuel = false, this.size = 16});
  final CourseCat cat;
  final bool fuel;
  final double size;

  @override
  Widget build(BuildContext context) {
    final def = fuel ? fuelCat : catOf[cat]!;
    final dark = context.tokens.isDark;
    return StrokeGlyph(
      fuel ? fuelSvg : catSvg[cat]!,
      size: size,
      color: dark ? def.color : def.ink,
    );
  }
}

enum CatIconSize {
  xs(24, 14),
  sm(28, 16),
  md(36, 18),
  lg(40, 20);

  const CatIconSize(this.box, this.glyph);
  final double box;
  final double glyph;
}

/// 회색 원 + 분류 선 아이콘 (CatIcon).
class CatIcon extends StatelessWidget {
  const CatIcon(
    this.cat, {
    super.key,
    this.fuel = false,
    this.size = CatIconSize.md,
  });
  final CourseCat cat;
  final bool fuel;
  final CatIconSize size;

  @override
  Widget build(BuildContext context) => Container(
    width: size.box,
    height: size.box,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: context.tokens.fill,
      shape: BoxShape.circle,
    ),
    child: CatGlyph(cat, fuel: fuel, size: size.glyph),
  );
}

/// 분류색 작은 점 (CatDot) — 8 px.
class CatDot extends StatelessWidget {
  const CatDot(this.cat, {super.key, this.size = 8});
  final CourseCat cat;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: catOf[cat]!.color, shape: BoxShape.circle),
  );
}
