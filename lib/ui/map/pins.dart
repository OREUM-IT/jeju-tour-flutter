import 'package:flutter/material.dart';

import '../../models/categories.dart';
import '../../models/course_place.dart';
import '../../theme/typography.dart';
import '../icons/cat_icons.dart';
import '../pressable.dart';
import 'oreum_map.dart';

const _pinShadow = [
  BoxShadow(color: Color(0x33000000), blurRadius: 2, offset: Offset(0, 1)),
];

/// 분류 핀 (CourseMap pinEl, design B) — pastel circle + category border +
/// line glyph (28 px). Selected: filled with the category colour, white
/// glyph, 3 px white border + 2 px outer ring (36 px). Barrier-free places
/// get a 15 px blue ♿ badge at the top right.
class PlacePin extends StatelessWidget {
  const PlacePin({super.key, required this.place, this.selected = false});
  final CoursePlace place;
  final bool selected;

  static const size = 28.0, selectedSize = 36.0;

  /// The marker box (room for the badge).
  static double boxFor(bool selected) => (selected ? selectedSize : size) + 8;

  @override
  Widget build(BuildContext context) {
    final c = placePinColors(place);
    final s = selected ? selectedSize : size;
    final bf =
        place.badges.contains(CourseBadge.bfj) ||
        place.badges.contains(CourseBadge.bf);
    return SizedBox(
      width: s + 8,
      height: s + 8,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Container(
            width: s,
            height: s,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? c.color : c.tint,
              border: Border.all(
                color: selected ? Colors.white : c.color,
                width: selected ? 3 : 2,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(color: c.color, spreadRadius: 2),
                      const BoxShadow(
                        color: Color(0x4D000000),
                        blurRadius: 3,
                        offset: Offset(0, 1),
                      ),
                    ]
                  : _pinShadow,
            ),
            child: StrokeGlyph(
              placeGlyph(place),
              size: selected ? 19 : 15,
              color: selected ? Colors.white : c.ink,
              strokeWidth: selected ? 2.2 : 2,
            ),
          ),
          if (bf)
            Positioned(
              // top −5 / right −6 from the circle, which sits 4 px inside.
              top: -1,
              right: -2,
              child: Container(
                width: 15,
                height: 15,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF2563EB),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: const StrokeGlyph(
                  wheelchairSvg,
                  size: 10,
                  color: Colors.white,
                  strokeWidth: 2.4,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 묶음 배지 (cluster) — 42 px sky circle, 3 px #38BDF8 border, 13 px 800.
class ClusterBadge extends StatelessWidget {
  const ClusterBadge({super.key, required this.count});
  final int count;
  static const size = 42.0;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: const Color(0xFFE0F2FE),
      border: Border.all(color: const Color(0xFF38BDF8), width: 3),
      boxShadow: const [
        BoxShadow(
          color: Color(0x22000000),
          blurRadius: 5,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: Text(
      '$count',
      style: OreumType.w(
        const TextStyle(
          fontFamily: OreumType.family,
          fontSize: 13,
          height: 1,
          color: Color(0xFF075985),
        ),
        FontWeight.w800,
      ),
    ),
  );
}

/// 번호 핀 (.num-pin) — day-coloured circle, white 2 px border, white bold
/// number; also the 🛏 lodging pin (slate #475569).
class NumberPin extends StatelessWidget {
  const NumberPin({
    super.key,
    required this.label,
    required this.color,
    this.size = 30,
    this.fontSize = 12,
  });

  /// 🛏 lodging pin.
  const NumberPin.lodging({super.key, this.size = 30})
    : label = '🛏',
      color = const Color(0xFF475569),
      fontSize = 14;

  final String label;
  final Color color;
  final double size;
  final double fontSize;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: color,
      border: Border.all(color: Colors.white, width: 2),
      boxShadow: const [
        BoxShadow(
          color: Color(0x59000000),
          blurRadius: 4,
          offset: Offset(0, 1),
        ),
      ],
    ),
    child: Text(
      label,
      style: OreumType.w(
        TextStyle(
          fontFamily: OreumType.family,
          fontSize: fontSize,
          height: 1,
          color: Colors.white,
        ),
        FontWeight.w700,
      ),
    ),
  );
}

/// 지도 글자 (.map-label) — white 92% chip, 11 px bold slate-900, lifted
/// 14 px above the point.
class MapLabel extends StatelessWidget {
  const MapLabel(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Transform.translate(
    offset: const Offset(0, -14),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .92),
        borderRadius: BorderRadius.circular(6),
        boxShadow: const [
          BoxShadow(
            color: Color(0x4D000000),
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Text(
        text,
        maxLines: 1,
        softWrap: false,
        style: OreumType.w(
          const TextStyle(
            fontFamily: OreumType.family,
            fontSize: 11,
            height: 1.3,
            color: Color(0xFF0F172A),
          ),
          FontWeight.w700,
        ),
      ),
    ),
  );
}

/// Marker helpers with the web's z-order: selected 900, popular
/// 500 − popRank, others 100, clusters 200.
abstract final class PinMarkers {
  static ZMarker place(
    CoursePlace p, {
    bool selected = false,
    VoidCallback? onTap,
  }) {
    final box = PlacePin.boxFor(selected);
    return ZMarker(
      Marker(
        key: ValueKey('pin-${p.id}'),
        point: LatLng(p.lat, p.lon),
        width: box,
        height: box,
        child: Pressable(
          onTap: onTap,
          semanticLabel: p.name,
          tooltip: p.name,
          disabledOpacity: 1,
          borderRadius: BorderRadius.circular(box),
          builder: (_, _) => PlacePin(place: p, selected: selected),
        ),
      ),
      selected ? 900 : (p.popRank != null ? 500 - p.popRank! : 100),
    );
  }

  static ZMarker cluster(
    LatLng at,
    int count, {
    required String label,
    VoidCallback? onTap,
  }) => ZMarker(
    Marker(
      point: at,
      width: ClusterBadge.size,
      height: ClusterBadge.size,
      child: Pressable(
        onTap: onTap,
        semanticLabel: label,
        tooltip: label,
        disabledOpacity: 1,
        borderRadius: BorderRadius.circular(ClusterBadge.size),
        builder: (_, _) => ClusterBadge(count: count),
      ),
    ),
    200,
  );

  static ZMarker number(
    LatLng at,
    String label,
    Color color, {
    required int z,
    String? title,
    VoidCallback? onTap,
  }) => ZMarker(
    Marker(
      point: at,
      width: 30,
      height: 30,
      child: Pressable(
        onTap: onTap,
        semanticLabel: title,
        tooltip: title,
        disabledOpacity: 1,
        borderRadius: BorderRadius.circular(30),
        builder: (_, _) => NumberPin(label: label, color: color),
      ),
    ),
    z,
  );
}
