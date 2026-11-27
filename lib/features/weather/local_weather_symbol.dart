import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../i18n/i18n.dart';
import 'local_weather.dart';

/// LocalWeatherSymbol.tsx — sun · cloudy · cloud · rain · snow · unknown,
/// the web's 40×40 drawing. [color] is `currentColor` (the unknown ring).
class LocalWeatherSymbol extends StatelessWidget {
  const LocalWeatherSymbol({
    super.key,
    required this.kind,
    this.size = 36,
    this.color = const Color(0xFF16394B),
  });
  final SkyKind kind;
  final double size;
  final Color color;

  static String svg(SkyKind kind, Color current) {
    final cur =
        '#${(current.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final b = StringBuffer(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 40 40">',
    );
    final sun = kind == SkyKind.sun || kind == SkyKind.cloudy;
    if (sun) {
      b.write(
        '<g ${kind == SkyKind.cloudy ? 'transform="translate(-4 -4) scale(.85)" ' : ''}'
        'stroke="#e5a22e" stroke-width="2" stroke-linecap="round" fill="none">'
        '<path d="M20 3v3m0 28v3M3 20h3m28 0h3M8 8l2 2m20 20 2 2M8 32l2-2m20-20 2-2"/>'
        '<circle cx="20" cy="20" r="9" fill="#ffd568"/></g>',
      );
    }
    if (const [
      SkyKind.cloud,
      SkyKind.cloudy,
      SkyKind.rain,
      SkyKind.snow,
    ].contains(kind)) {
      b.write(
        '<path d="M30 29H12a7 7 0 1 1 1.6-13.8A8.5 8.5 0 0 1 30 18a5.5 5.5 0 0 1 0 11Z" '
        'fill="${kind == SkyKind.cloudy ? '#f8fafb' : '#d5e2eb'}" stroke="#819cad" stroke-width="1.5"/>',
      );
    }
    if (kind == SkyKind.rain) {
      b.write(
        '<path d="m14 33-2 4m10-4-2 4m10-4-2 4" stroke="#4393c5" stroke-width="2.5" stroke-linecap="round" fill="none"/>',
      );
    }
    if (kind == SkyKind.snow) {
      b.write(
        '<g fill="#73a9ca"><circle cx="13" cy="35" r="1.8"/><circle cx="22" cy="35" r="1.8"/><circle cx="31" cy="35" r="1.8"/></g>',
      );
    }
    if (kind == SkyKind.unknown) {
      b.write(
        '<circle cx="20" cy="20" r="12" fill="none" stroke="$cur" stroke-width="1.5" stroke-dasharray="2 4"/>'
        '<path d="M16 20h8" stroke="$cur" stroke-width="2" stroke-linecap="round"/>',
      );
    }
    b.write('</svg>');
    return b.toString();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.t(skyLabel[kind]!),
    image: true,
    child: SizedBox(
      key: ValueKey('sky-${kind.name}'),
      width: size,
      height: size,
      child: SvgPicture.string(svg(kind, color), width: size, height: size),
    ),
  );
}
