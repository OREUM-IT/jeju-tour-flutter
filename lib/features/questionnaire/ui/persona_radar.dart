import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../i18n/locale_controller.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/containers.dart';
import '../logic/theme_assignment.dart';
import 'parts.dart';

const _shortLabels = <String, List<String>>{
  'P01': ['해안', '휴식'],
  'P02': ['숲', '산책'],
  'P03': ['미식', '카페'],
  'P04': ['문화', '예술'],
  'P05': ['활동', '도전'],
  'P06': ['체험', '배움'],
  'P07': ['동네', '탐색'],
  'P08': ['실내', '여유'],
};
const _grid = [25, 50, 75, 100];
const _center = 160.0;
const _radius = 92.0;

String _score(double s) => s.toStringAsFixed(1);

/// PersonaRadar.tsx — only display geometry is calculated here; scores come
/// unchanged from assignTheme. Each type keeps its axis as answers change.
class PersonaRadar extends StatelessWidget {
  const PersonaRadar({super.key, required this.assignment});
  final ThemeAssignment assignment;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final axes = [...assignment.ranked]
      ..sort((a, b) => _numericCompare(a.id, b.id));
    final hasScores =
        assignment.coverage > 0 &&
        axes.isNotEmpty &&
        axes.every((a) => a.score.isFinite);
    final leading = hasScores ? assignment.ranked[0] : null;
    final provisional = assignment.status == AssignmentStatus.insufficient;
    List<String> labelLines(ThemeMatch m) {
      final known = _shortLabels[m.id];
      if (known != null) return [for (final l in known) t(l)];
      final label = t(m.label).characters.toList();
      if (label.length <= 4) return [label.join()];
      return [
        label.take(4).join(),
        label.length <= 8
            ? label.skip(4).join()
            : '${label.skip(4).take(3).join()}…',
      ];
    }

    return Container(
      key: const ValueKey('persona-radar-section'),
      margin: const EdgeInsets.only(top: 24),
      child: OreumCard.compact(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Kicker(t('유형별 적합도')),
            const SizedBox(height: 4),
            Semantics(
              header: true,
              child: Text(
                t('내 여행 성향'),
                style: OreumType.bodyLg
                    .weight(FontWeight.w700)
                    .copyWith(color: k.fg),
              ),
            ),
            if (!hasScores)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  t('관심 테마와 여행 선호에 답하면 내 여행 성향을 볼 수 있어요.'),
                  style: QText2.label(k, c: k.fgMuted),
                ),
              )
            else ...[
              Container(
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: k.line)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t('현재 가장 가까운 유형'), style: QText2.caption(k)),
                          const SizedBox(height: 4),
                          Text(
                            t(leading!.label),
                            style: QText2.label(
                              k,
                              w: FontWeight.w700,
                              c: k.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      t('{score}점', {'score': _score(leading.score)}),
                      style: OreumType.bodyLg
                          .weight(FontWeight.w700)
                          .copyWith(
                            color: k.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                  ],
                ),
              ),
              if (provisional)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    t('응답이 부족해 참고용 성향을 보여드려요.'),
                    style: QText2.caption(k),
                  ),
                ),
              const SizedBox(height: 8),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: Semantics(
                    label:
                        '${t('유형별 적합도 방사형 차트')}. ${t('각 축은 여행 유형이고 중심에서 멀수록 내 응답과 가까워요. 점수는 확률이 아니며 전체 점수는 아래 표에서도 볼 수 있어요.')}',
                    image: true,
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: CustomPaint(
                        key: const ValueKey('persona-radar'),
                        painter: RadarPainter(
                          scores: [for (final a in axes) a.score],
                          labels: [for (final a in axes) labelLines(a)],
                          scoreLabels: [
                            for (final a in axes)
                              t('{score}점', {'score': _score(a.score)}),
                          ],
                          top: axes.indexWhere((a) => a.id == leading.id),
                          tokens: k,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                runSpacing: 4,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: k.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(t('내 응답 적합도'), style: QText2.caption(k)),
                    ],
                  ),
                  Text(t('0~100점 · 확률이 아니에요'), style: QText2.caption(k)),
                ],
              ),
              Container(
                margin: const EdgeInsets.only(top: 16),
                padding: const EdgeInsets.only(top: 12),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: k.line)),
                ),
                child: Disclosure(
                  boxed: false,
                  summary: t('유형별 점수와 계산 기준'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 12),
                      _row(k, t('유형'), t('적합도'), header: true),
                      for (final a in axes)
                        _row(
                          k,
                          t(a.label),
                          t('{score}점', {'score': _score(a.score)}),
                          top: a.id == leading.id,
                          last: a == axes.last,
                        ),
                      const SizedBox(height: 12),
                      Text(
                        t(
                          '미리 설계한 여행 유형과 선택한 답변을 비교한 참고 점수예요. 답하지 않은 항목은 계산에서 제외해요.',
                        ),
                        style: QText2.caption(k),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _row(
    OreumTokens k,
    String a,
    String b, {
    bool header = false,
    bool top = false,
    bool last = false,
  }) {
    final c = header
        ? k.fgMuted
        : top
        ? k.textPrimary
        : k.fg;
    final style = QText2.caption(k, c: c, w: FontWeight.w500);
    return Container(
      padding: EdgeInsets.symmetric(
        vertical: header ? 0 : 8,
      ).copyWith(bottom: 8),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: k.line)),
      ),
      child: Row(
        children: [
          Expanded(child: Text(a, style: style)),
          const SizedBox(width: 12),
          Text(
            b,
            style: style.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// localeCompare(…, 'en', {numeric: true}) for P01…P08 style ids.
int _numericCompare(String a, String b) {
  final ra = RegExp(r'(\D*)(\d*)').firstMatch(a)!;
  final rb = RegExp(r'(\D*)(\d*)').firstMatch(b)!;
  final p = ra[1]!.compareTo(rb[1]!);
  if (p != 0) return p;
  final na = int.tryParse(ra[2]!) ?? 0, nb = int.tryParse(rb[2]!) ?? 0;
  return na != nb ? na.compareTo(nb) : a.compareTo(b);
}

/// The 320×320 SVG of the web, scaled to the box.
class RadarPainter extends CustomPainter {
  RadarPainter({
    required this.scores,
    required this.labels,
    required this.scoreLabels,
    required this.top,
    required this.tokens,
  });
  final List<double> scores;
  final List<List<String>> labels;
  final List<String> scoreLabels;
  final int top;
  final OreumTokens tokens;

  Offset _point(int i, int n, double r) {
    final a = -math.pi / 2 + i * 2 * math.pi / n;
    return Offset(_center + math.cos(a) * r, _center + math.sin(a) * r);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 320;
    canvas.save();
    canvas.scale(s);
    final n = scores.length;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = tokens.line;
    for (final level in _grid) {
      final path = Path();
      for (var i = 0; i < n; i++) {
        final p = _point(i, n, _radius * level / 100);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      path.close();
      canvas.drawPath(path, line..strokeWidth = level == 100 ? 1.5 : 1);
    }
    for (var i = 0; i < n; i++) {
      canvas.drawLine(
        const Offset(_center, _center),
        _point(i, n, _radius),
        line..strokeWidth = 1,
      );
    }
    double r(int i) => _radius * scores[i].clamp(0, 100) / 100;
    final area = Path();
    for (var i = 0; i < n; i++) {
      final p = _point(i, n, r(i));
      i == 0 ? area.moveTo(p.dx, p.dy) : area.lineTo(p.dx, p.dy);
    }
    area.close();
    canvas.drawPath(
      area,
      Paint()..color = tokens.primary.withValues(alpha: .15),
    );
    canvas.drawPath(
      area,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..color = tokens.primary,
    );
    for (var i = 0; i < n; i++) {
      final p = _point(i, n, r(i));
      final big = i == top;
      canvas.drawCircle(p, big ? 4.5 : 3, Paint()..color = tokens.primary);
      canvas.drawCircle(
        p,
        big ? 4.5 : 3,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = tokens.surface,
      );
      final lp = _point(i, n, 128);
      final lines = labels[i];
      var y = lp.dy - (lines.length > 1 ? 10 : 3) - 11;
      for (final (j, l) in lines.indexed) {
        if (j > 0) y += 15;
        _text(
          canvas,
          l,
          Offset(lp.dx, y),
          14,
          big ? tokens.textPrimary : tokens.fg,
          big ? FontWeight.w700 : FontWeight.w500,
        );
      }
      y += 15;
      _text(
        canvas,
        scoreLabels[i],
        Offset(lp.dx, y),
        12,
        big ? tokens.textPrimary : tokens.fgMuted,
        FontWeight.w500,
      );
    }
    for (final level in _grid) {
      final tp = TextPainter(
        text: TextSpan(
          text: '$level',
          style: TextStyle(
            fontSize: 10,
            color: tokens.fgMuted,
            fontFamily: OreumType.family,
            shadows: [Shadow(color: tokens.surface, blurRadius: 2)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(_center + 5, _center - _radius * level / 100 - 6),
      );
    }
    canvas.restore();
  }

  void _text(
    Canvas c,
    String s,
    Offset top,
    double size,
    Color color,
    FontWeight w,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          fontSize: size,
          color: color,
          fontWeight: w,
          fontFamily: OreumType.family,
          height: 1,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: 110);
    tp.paint(c, Offset(top.dx - tp.width / 2, top.dy));
  }

  @override
  bool shouldRepaint(RadarPainter old) =>
      old.scores.join(',') != scores.join(',') ||
      old.labels.join() != labels.join() ||
      old.top != top ||
      old.tokens != tokens;
}
