import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../theme/typography.dart';

/// Boarding-pass pieces shared by the intro splash and the AI wait card.

/// A 2 px dashed line (border-dashed): 6 px dash, 4 px gap.
void paintDashedLine(
  Canvas canvas,
  Offset a,
  Offset b,
  Color color,
  double width, {
  double dash = 6,
  double gap = 4,
}) {
  final p = Paint()
    ..color = color
    ..strokeWidth = width;
  final total = (b - a).distance;
  if (total <= 0) return;
  final dir = (b - a) / total;
  for (double d = 0; d < total; d += dash + gap) {
    final e = (d + dash).clamp(0, total).toDouble();
    canvas.drawLine(a + dir * d, a + dir * e, p);
  }
}

/// Full-width dashed tear line (line colour, 2 px) with [inset] sides.
class DashedRule extends StatelessWidget {
  const DashedRule({super.key, this.inset = 0, this.color});
  final double inset;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final c = color ?? context.tokens.line;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: inset),
      child: SizedBox(
        height: 2,
        width: double.infinity,
        child: CustomPaint(painter: _DashPainter(c)),
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) => paintDashedLine(
    canvas,
    Offset(0, size.height / 2),
    Offset(size.width, size.height / 2),
    color,
    size.height,
  );
  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/// 'GMP' + 김포 — extrabold code over a micro fg-subtle name.
class AirportCode extends StatelessWidget {
  const AirportCode({
    super.key,
    required this.code,
    required this.name,
    this.size = 24,
    this.end = false,
  });
  final String code;
  final String name;
  final double size;
  final bool end;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: end
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          code,
          style: OreumType.w(
            TextStyle(
              fontFamily: OreumType.family,
              fontSize: size,
              height: 1.25,
              letterSpacing: 0.025 * size,
              color: k.fg,
            ),
            FontWeight.w800,
          ),
        ),
        Text(name, style: OreumType.micro.copyWith(color: k.fgSubtle)),
      ],
    );
  }
}
