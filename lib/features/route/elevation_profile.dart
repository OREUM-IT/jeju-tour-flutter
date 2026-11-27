/// 고도 프로파일 (route/ElevationProfile.tsx) — 고도/경사 보기; the pointer
/// (mouse hover or finger drag) position is synced to the map.
library;

import 'package:flutter/material.dart';

import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import 'route_logic.dart';

enum ProfileView { ele, grade }

const _w = 1000.0, _h = 170.0, _pl = 40.0, _pb = 22.0, _pt = 10.0;

class ElevationProfile extends StatefulWidget {
  const ElevationProfile({
    super.key,
    required this.profile,
    required this.stats,
    required this.view,
    required this.onHover,
    this.highlight,
  });
  final List<ProfilePt>? profile;
  final RouteStats? stats;
  final ProfileView view;
  final ValueChanged<int?> onHover;
  final Segment? highlight;
  @override
  State<ElevationProfile> createState() => _ElevationProfileState();
}

class _ElevationProfileState extends State<ElevationProfile> {
  int? hi;

  void _at(Offset local, Size size) {
    final profile = widget.profile!;
    final maxD = profile.last.dist == 0 ? 1.0 : profile.last.dist;
    final x = local.dx / size.width * _w;
    final d = (x - _pl) / (_w - _pl - 6) * maxD;
    final i = profileIndexAt(profile, d);
    if (i != hi) {
      setState(() => hi = i);
      widget.onHover(i);
    }
  }

  void _leave() {
    if (hi != null) {
      setState(() => hi = null);
      widget.onHover(null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final profile = widget.profile;
    if (profile == null || profile.isEmpty) {
      return Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: k.fillWeak,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          context.t('경로를 만들면 고도 프로파일이 표시됩니다'),
          textAlign: TextAlign.center,
          style: OreumType.caption.copyWith(color: k.fgSubtle),
        ),
      );
    }
    final p = hi != null && hi! < profile.length ? profile[hi!] : null;
    final st = widget.stats;
    return LayoutBuilder(
      builder: (context, c) {
        final size = Size(c.maxWidth, c.maxHeight);
        final maxD = profile.last.dist == 0 ? 1.0 : profile.last.dist;
        double xOf(double d) => (_pl + d / maxD * (_w - _pl - 6)) / _w;
        return Semantics(
          label: context.t('고도 프로파일: 최저 {min}m, 최고 {max}m', {
            'min': st?.minEle ?? '–',
            'max': st?.maxEle ?? '–',
          }),
          child: MouseRegion(
            onHover: (e) => _at(e.localPosition, size),
            onExit: (_) => _leave(),
            child: GestureDetector(
              onHorizontalDragStart: (e) => _at(e.localPosition, size),
              onHorizontalDragUpdate: (e) => _at(e.localPosition, size),
              onHorizontalDragEnd: (_) => _leave(),
              onTapDown: (e) => _at(e.localPosition, size),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _ProfilePainter(
                        profile: profile,
                        view: widget.view,
                        highlight: widget.highlight,
                        hover: hi,
                        k: k,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 4,
                    top: 0,
                    child: Text(
                      'm',
                      style: TextStyle(fontSize: 10, color: k.fgSubtle),
                    ),
                  ),
                  Positioned(
                    right: 4,
                    bottom: 0,
                    child: Text(
                      'km',
                      style: TextStyle(fontSize: 10, color: k.fgSubtle),
                    ),
                  ),
                  if (p != null)
                    Positioned(
                      top: 4,
                      left: (xOf(p.dist).clamp(0, .8)) * size.width,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: k.surface.withValues(alpha: .95),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: k.line),
                          ),
                          child: Text(
                            context.t('{km}km · 해발 {ele}m · 경사 {grade}%', {
                              'km': (p.dist / 1000).toStringAsFixed(1),
                              'ele': _n(p.ele),
                              'grade':
                                  '${p.grade > 0 ? '+' : ''}${_n(p.grade)}',
                            }),
                            style: OreumType.micro
                                .weight(FontWeight.w500)
                                .copyWith(
                                  color: k.fg,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

String _n(double v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';

class _ProfilePainter extends CustomPainter {
  _ProfilePainter({
    required this.profile,
    required this.view,
    required this.highlight,
    required this.hover,
    required this.k,
  });
  final List<ProfilePt> profile;
  final ProfileView view;
  final Segment? highlight;
  final int? hover;
  final OreumTokens k;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / _w, sy = size.height / _h;
    final maxD = profile.last.dist == 0 ? 1.0 : profile.last.dist;
    final b = profileBounds(profile);
    final lo = b.lo, hiE = b.hi;
    double x(double d) => (_pl + d / maxD * (_w - _pl - 6)) * sx;
    double y(double e) =>
        (_pt +
            (1 - (e - lo) / (hiE - lo < 1 ? 1 : hiE - lo)) * (_h - _pt - _pb)) *
        sy;

    void label(String s, Offset at, TextAlign align) {
      final tp = TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(fontSize: 11, color: k.fgSubtle),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final dx = align == TextAlign.right
          ? at.dx - tp.width
          : align == TextAlign.center
          ? at.dx - tp.width / 2
          : at.dx;
      tp.paint(canvas, Offset(dx, at.dy - tp.height + 3));
      tp.dispose();
    }

    final line = Paint()
      ..color = k.line
      ..strokeWidth = 1;
    for (final tick in [lo, ((lo + hiE) / 2).roundToDouble(), hiE]) {
      canvas.drawLine(
        Offset(_pl * sx, y(tick)),
        Offset(size.width, y(tick)),
        line,
      );
      label(
        '${tick.round()}',
        Offset((_pl - 4) * sx, y(tick) + 4),
        TextAlign.right,
      );
    }
    for (final km in profileTicksKm(maxD)) {
      label(
        _n(km),
        Offset(x(km * 1000), size.height - 6 * sy),
        TextAlign.center,
      );
    }
    if (view == ProfileView.grade) {
      for (var i = 1; i < profile.length; i++) {
        final a = profile[i - 1], q = profile[i];
        final path = Path()
          ..moveTo(x(a.dist), y(lo))
          ..lineTo(x(a.dist), y(a.ele))
          ..lineTo(x(q.dist), y(q.ele))
          ..lineTo(x(q.dist), y(lo))
          ..close();
        canvas.drawPath(path, Paint()..color = gradeColor(q.grade));
      }
    } else {
      final area = Path()..moveTo(x(0), y(lo));
      for (final p in profile) {
        area.lineTo(x(p.dist), y(p.ele));
      }
      area
        ..lineTo(x(maxD), y(lo))
        ..close();
      canvas.drawPath(
        area,
        Paint()..color = k.primaryBright.withValues(alpha: .2),
      );
      canvas.drawPath(
        area,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = k.primaryBright,
      );
    }
    final h = highlight;
    if (h != null && h.startIdx < profile.length && h.endIdx < profile.length) {
      final x0 = x(profile[h.startIdx].dist);
      final x1 = x(profile[h.endIdx].dist);
      canvas.drawRect(
        Rect.fromLTWH(
          x0,
          _pt * sy,
          (x1 - x0).clamp(2, double.infinity),
          (_h - _pt - _pb) * sy,
        ),
        Paint()
          ..color =
              (h.dir > 0 ? const Color(0xFFF59E0B) : const Color(0xFF2563EB))
                  .withValues(alpha: .18),
      );
    }
    final i = hover;
    if (i != null && i < profile.length) {
      final px = x(profile[i].dist);
      final paint = Paint()
        ..color = k.fg
        ..strokeWidth = 1;
      for (var yy = _pt * sy; yy < (_h - _pb) * sy; yy += 6) {
        canvas.drawLine(Offset(px, yy), Offset(px, yy + 3), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_ProfilePainter old) =>
      old.profile != profile ||
      old.view != view ||
      old.highlight != highlight ||
      old.hover != hover ||
      old.k != k;
}
