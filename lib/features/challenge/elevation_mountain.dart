/// 0 to 1947 챌린지 5단계 — 한라산 단면에 5개 지점이 계단처럼 올라가는 그림
/// (challenge/ElevationMountain.tsx). Token colours; achieved stages get a
/// green check.
library;

import 'package:flutter/material.dart';
import 'package:path_drawing/path_drawing.dart';

import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import 'peaks.dart';

const _pts = [
  Offset(56, 196),
  Offset(160, 160),
  Offset(262, 122),
  Offset(364, 82),
  Offset(460, 38),
];

const _shore =
    'M0,214 C56,204 108,224 168,216 S268,200 328,212 S428,228 486,210 S524,204 540,214';
const _mtn =
    'M0,214 L36,200 C90,192 118,170 160,160 S230,134 262,122 S334,98 364,82 S430,52 460,38 L484,46 C520,84 532,148 540,214 C524,204 486,210 428,228 S268,200 168,216 C108,224 56,204 0,214 Z';
const _wave =
    'M0,226 C80,218 150,236 230,228 S390,216 470,232 S520,234 540,226';

class ElevationMountain extends StatelessWidget {
  const ElevationMountain({super.key, this.achieved = const {}});

  /// Stage ids already achieved.
  final Set<String> achieved;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final w = MediaQuery.sizeOf(context).width;
    // 좁게 그려질 때(모바일 · md 두 열) 단계 + 고도만 크게.
    final narrow = w < 640 || (w >= 768 && w < 1024);
    final places = [for (final p in peaks) context.t(p.place)];
    return Semantics(
      image: true,
      label: context.t(
        'Zero-Peak · 올레길 (0m)에서 1947-Peak · 백록담 (1,947m)까지 다섯 단계가 계단처럼 올라가는 한라산 단면',
      ),
      child: AspectRatio(
        aspectRatio: 540 / 258,
        child: CustomPaint(
          painter: _MountainPainter(
            k: k,
            achieved: achieved,
            narrow: narrow,
            places: places,
          ),
        ),
      ),
    );
  }
}

class _MountainPainter extends CustomPainter {
  _MountainPainter({
    required this.k,
    required this.achieved,
    required this.narrow,
    required this.places,
  });
  final OreumTokens k;
  final Set<String> achieved;
  final bool narrow;
  final List<String> places;

  static final _mtnPath = parseSvgPathData(_mtn);
  static final _shorePath = parseSvgPathData(_shore);
  static final _wavePath = parseSvgPathData(_wave);

  void _text(
    Canvas c,
    String s,
    Offset at,
    double size,
    Color color, {
    bool bold = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: OreumType.w(
          TextStyle(
            fontFamily: OreumType.family,
            fontFamilyFallback: OreumType.fallback,
            fontSize: size,
            height: 1,
            color: color,
          ),
          bold ? FontWeight.w700 : FontWeight.w400,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    // SVG text y is the baseline.
    final base = tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    tp.paint(c, Offset(at.dx - tp.width / 2, at.dy - base));
    tp.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 540;
    canvas.save();
    canvas.scale(s);
    canvas.translate(0, 8); // viewBox y starts at -8
    canvas.drawPath(_mtnPath, Paint()..color = k.primary.withValues(alpha: .1));
    canvas.drawPath(
      _mtnPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeJoin = StrokeJoin.round
        ..color = k.primary.withValues(alpha: .4),
    );
    final sea = Path.from(_shorePath)
      ..lineTo(540, 250)
      ..lineTo(0, 250)
      ..close();
    canvas.drawPath(
      sea,
      Paint()..color = k.primaryBright.withValues(alpha: .05),
    );
    canvas.drawPath(
      _wavePath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = k.primaryBright.withValues(alpha: .25),
    );
    canvas.drawPath(
      _shorePath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..strokeCap = StrokeCap.round
        ..color = k.primaryBright.withValues(alpha: .5),
    );
    final steps = Path()..moveTo(_pts[0].dx, _pts[0].dy);
    for (var i = 1; i < _pts.length; i++) {
      steps
        ..lineTo(_pts[i].dx, _pts[i - 1].dy)
        ..lineTo(_pts[i].dx, _pts[i].dy);
    }
    canvas.drawPath(
      dashPath(steps, dashArray: CircularIntervalList([4.0, 4.0])),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = k.fgSubtle.withValues(alpha: .6),
    );
    for (var i = 0; i < peaks.length; i++) {
      final pk = peaks[i];
      final p = _pts[i];
      final got = achieved.contains(pk.id);
      final r = got ? 11.0 : 8.0;
      canvas.drawCircle(p, r, Paint()..color = got ? k.success : k.primary);
      canvas.drawCircle(
        p,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = k.surface,
      );
      if (got) _text(canvas, '✓', p.translate(0, 4), 12, k.surface, bold: true);
      if (narrow) {
        _text(canvas, pk.peak, p.translate(0, -30), 19, k.fg, bold: true);
        _text(canvas, pk.elev, p.translate(0, -13), 16, k.fgMuted);
      } else {
        final place = places[i];
        _text(canvas, pk.peak, p.translate(0, -28), 13, k.fg, bold: true);
        _text(
          canvas,
          '$place (${pk.elev})',
          p.translate(0, -14),
          place.length > 6 ? 10 : 11.5,
          k.fgMuted,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MountainPainter old) =>
      old.k != k ||
      old.narrow != narrow ||
      old.achieved.length != achieved.length ||
      !old.achieved.containsAll(achieved) ||
      old.places.join() != places.join();
}
