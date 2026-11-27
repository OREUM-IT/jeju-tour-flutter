import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'icon_paths.dart';

export 'icon_paths.dart' show oreumIconPaths;

/// Screen id → icon name (client/components/Icon.tsx NAV_ICON).
const Map<String, String> navIcon = {
  'community': 'chat',
  'home': 'home',
  'theme': 'theme',
  'course': 'course',
  'saved': 'calendar',
  'hike': 'hike',
  'food': 'food',
  'bike': 'bike',
  'plan': 'planner',
  'cert': 'challenge',
  'route': 'route',
  'weather': 'data',
  'data': 'data',
  'rules': 'book',
};

/// Registered stroke icon names (ICON_NAMES).
final List<String> oreumIconNames = List.unmodifiable(oreumIconPaths.keys);

String _hex(Color c) {
  final v = c.toARGB32() & 0xFFFFFF;
  return '#${v.toRadixString(16).padLeft(6, '0')}';
}

/// Builds a full `<svg>` for stroke markup (24×24 viewBox, round caps) — the
/// same attributes Icon.tsx sets. Also used for the category glyphs.
String strokeSvg(
  String inner, {
  required Color color,
  double strokeWidth = 2,
  String? fill,
}) {
  final a = color.a;
  final opacity = a >= 1 ? '' : ' stroke-opacity="${a.toStringAsFixed(3)}"';
  return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" '
      'fill="${fill ?? 'none'}" stroke="${_hex(color)}"$opacity '
      'stroke-width="$strokeWidth" stroke-linecap="round" '
      'stroke-linejoin="round">$inner</svg>';
}

/// 24×24 line icon (client/components/Icon.tsx): currentColor stroke, width 2,
/// round caps/joins, no fill. Unknown names fall back to
/// `assets/images/nav/<name>.png` tinted with the colour (the web's CSS mask).
///
/// ```dart
/// OreumIcon('chevron-right', size: 16, color: tokens.fgSubtle)
/// ```
class OreumIcon extends StatelessWidget {
  const OreumIcon(
    this.name, {
    super.key,
    this.size = 24,
    this.color,
    this.strokeWidth = 2,
    this.semanticLabel,
  });

  final String name;
  final double size;

  /// Defaults to the ambient [IconTheme] colour (CSS currentColor), then the
  /// [DefaultTextStyle] colour.
  final Color? color;
  final double strokeWidth;

  /// Icons are aria-hidden on the web; set this only for icon-only meaning.
  final String? semanticLabel;

  static bool has(String name) => oreumIconPaths.containsKey(name);

  @override
  Widget build(BuildContext context) {
    final c =
        color ??
        IconTheme.of(context).color ??
        DefaultTextStyle.of(context).style.color ??
        const Color(0xFF191F28);
    final inner = oreumIconPaths[name];
    final Widget child;
    if (inner != null) {
      child = SvgPicture.string(
        strokeSvg(inner, color: c, strokeWidth: strokeWidth),
        width: size,
        height: size,
        excludeFromSemantics: true,
      );
    } else {
      child = Image.asset(
        'assets/images/nav/$name.png',
        width: size,
        height: size,
        color: c,
        colorBlendMode: BlendMode.srcIn,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => SizedBox(width: size, height: size),
      );
    }
    final box = SizedBox(width: size, height: size, child: child);
    if (semanticLabel == null) return ExcludeSemantics(child: box);
    return Semantics(label: semanticLabel, image: true, child: box);
  }
}
