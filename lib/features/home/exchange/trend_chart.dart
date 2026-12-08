/// 환율 추세 (client/features/home/ExchangeTrendChart.tsx) — the line joins
/// provider observations only; calendar gaps stay on the x axis.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../i18n/i18n.dart';
import '../../../models/exchange.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import 'exchange_logic.dart';
import 'exchange_parts.dart';

const _w = 360.0, _h = 180.0, _left = 4.0, _right = 294.0, _top = 14.0;
const _bottom = 154.0;

class ExchangeTrendChart extends StatefulWidget {
  const ExchangeTrendChart({
    super.key,
    required this.snapshot,
    required this.currency,
  });
  final ExchangeSnapshot? snapshot;
  final String currency;

  @override
  State<ExchangeTrendChart> createState() => _ExchangeTrendChartState();
}

class _ExchangeTrendChartState extends State<ExchangeTrendChart> {
  int _days = 30;
  String? _selKey;
  String? _selDate;
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  String _key() =>
      '${widget.currency}:$_days:${widget.snapshot?.fetchedAt ?? ''}';

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final locale = context.appLocale;
    final s = widget.snapshot;
    final currency = widget.currency;
    ExchangeRate? rate;
    for (final r in s?.rates ?? const <ExchangeRate>[]) {
      if (r.currency == currency) rate = r;
    }
    final unit = rate?.unit ?? 1;
    final points = trendPoints(s, currency, _days);
    final key = _key();
    final selected = _selKey == key
        ? points.indexWhere((p) => p.date == _selDate)
        : -1;
    final active = selected >= 0;
    final index = active ? selected : points.length - 1;
    final latest = points.isEmpty ? null : points.last;
    final previous = points.length < 2 ? null : points[points.length - 2];
    final change = latest != null && previous != null
        ? latest.krw - previous.krw
        : 0.0;
    final percent = latest != null && previous != null
        ? change / previous.krw * 100
        : 0.0;
    final tone = change > 0
        ? (k.isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626))
        : change < 0
        ? (k.isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB))
        : k.fgMuted;
    String money(double v, {bool signed = false}) =>
        krwMoney(v, locale, signed: signed);
    final heading = context.t('{unit} {currency} 환율 추세', {
      'unit': unit,
      'currency': currency,
    });

    void choose(int next) {
      if (points.isEmpty) return;
      final date = points[next.clamp(0, points.length - 1)].date;
      setState(() {
        _selKey = key;
        _selDate = date;
      });
    }

    final end = dateMs(s?.basisDate ?? '');
    final start = end - (_days - 1) * dayMs;

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: k.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Text(
                context.t('환율 추세'),
                style: OreumType.caption
                    .weight(FontWeight.w600)
                    .copyWith(color: k.fg),
              ),
              PressGroup<int>(
                small: true,
                label: context.t('조회 기간'),
                value: _days,
                options: [(7, context.t('1주')), (30, context.t('1개월'))],
                onChanged: (v) => setState(() {
                  _days = v;
                  _selKey = null;
                }),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 12,
            runSpacing: 4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CurrencyFlag(currency),
                  const SizedBox(width: 8),
                  Text(
                    context.t('{unit} {currency} 기준', {
                      'unit': unit,
                      'currency': currency,
                    }),
                    style: OreumType.micro
                        .weight(FontWeight.w500)
                        .copyWith(color: k.fgMuted),
                  ),
                ],
              ),
              if (latest != null)
                Text(
                  money(latest.krw),
                  style: OreumType.caption
                      .weight(FontWeight.w700)
                      .copyWith(color: k.fg, fontFeatures: _tab),
                ),
            ],
          ),
          if (points.length < 2)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              decoration: BoxDecoration(
                color: k.fill,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                context.t('일별 환율 이력이 충분하지 않습니다.'),
                style: OreumType.micro.copyWith(color: k.fgSubtle),
              ),
            )
          else ...[
            const SizedBox(height: 4),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${context.t('직전 관측 대비')} ',
                    style: TextStyle(color: k.fgSubtle),
                  ),
                  TextSpan(
                    text: change == 0
                        ? '→ ${context.t('변동 없음')} · ${money(0)}'
                        : '${change > 0 ? '↑' : '↓'} ${money(change, signed: true)} (${signedPercent(percent, locale)})',
                  ),
                ],
              ),
              textAlign: TextAlign.right,
              style: OreumType.micro.copyWith(color: tone, fontFeatures: _tab),
            ),
            const SizedBox(height: 4),
            Semantics(
              slider: true,
              label: heading,
              value: '${points[index].date} · ${money(points[index].krw)}',
              hint:
                  '${context.t('{start}부터 {end}까지 {count}개 관측값, 최근 환율 {value}', {'start': points.first.date, 'end': latest!.date, 'count': points.length, 'value': money(latest.krw)})}\n${context.t('좌우 화살표로 날짜를 이동하고, Home·End로 처음·마지막 값을 확인하세요.')}',
              increasedValue: _valueAt(points, index + 1, money),
              decreasedValue: _valueAt(points, index - 1, money),
              onIncrease: () => choose(index + 1),
              onDecrease: () => choose(index - 1),
              child: Focus(
                focusNode: _focus,
                onFocusChange: (f) => f
                    ? choose(points.length - 1)
                    : setState(() => _selKey = null),
                onKeyEvent: (_, e) {
                  if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
                    return KeyEventResult.ignored;
                  }
                  final l = e.logicalKey;
                  if (l == LogicalKeyboardKey.arrowLeft ||
                      l == LogicalKeyboardKey.arrowDown) {
                    choose(index - 1);
                  } else if (l == LogicalKeyboardKey.arrowRight ||
                      l == LogicalKeyboardKey.arrowUp) {
                    choose(index + 1);
                  } else if (l == LogicalKeyboardKey.home) {
                    choose(0);
                  } else if (l == LogicalKeyboardKey.end) {
                    choose(points.length - 1);
                  } else if (l == LogicalKeyboardKey.escape) {
                    setState(() => _selKey = null);
                  } else {
                    return KeyEventResult.ignored;
                  }
                  return KeyEventResult.handled;
                },
                child: LayoutBuilder(
                  builder: (context, c) {
                    final width = c.maxWidth;
                    double xOf(String date) =>
                        _left +
                        (dateMs(date) - start) /
                            (end - start) *
                            (_right - _left);
                    void pointer(Offset local) {
                      final pos = local.dx / width * _w;
                      var nearest = 0;
                      for (var i = 1; i < points.length; i++) {
                        if ((xOf(points[i].date) - pos).abs() <
                            (xOf(points[nearest].date) - pos).abs()) {
                          nearest = i;
                        }
                      }
                      choose(nearest);
                    }

                    final point = points[index];
                    final tipLeft = (xOf(point.date) / _w * width).clamp(
                      76.0,
                      (width - 76).clamp(76.0, double.infinity),
                    );
                    return MouseRegion(
                      onHover: (e) => pointer(e.localPosition),
                      onExit: (_) => setState(() => _selKey = null),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (d) {
                          _focus.requestFocus();
                          pointer(d.localPosition);
                        },
                        onHorizontalDragUpdate: (d) => pointer(d.localPosition),
                        child: SizedBox(
                          height: 180,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: _TrendPainter(
                                    points: points,
                                    days: _days,
                                    start: start,
                                    end: end,
                                    index: index,
                                    active: active,
                                    color: tone,
                                    line: k.line,
                                    label: k.fgSubtle,
                                    locale: locale,
                                  ),
                                ),
                              ),
                              if (active)
                                Positioned(
                                  top: 0,
                                  left: tipLeft - 76,
                                  width: 152,
                                  child: IgnorePointer(
                                    child: Center(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: k.surface,
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                          border: Border.all(color: k.line),
                                        ),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              point.date,
                                              style: OreumType.micro.copyWith(
                                                color: k.fgSubtle,
                                                fontFeatures: _tab,
                                              ),
                                            ),
                                            Text(
                                              money(point.krw),
                                              style: OreumType.micro
                                                  .weight(FontWeight.w700)
                                                  .copyWith(
                                                    color: k.fg,
                                                    fontFeatures: _tab,
                                                  ),
                                            ),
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
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              context.t('최근 {days}일의 실제 관측 자료를 연결합니다. 휴일에는 관측값이 없을 수 있습니다.', {
                'days': _days,
              }),
              style: OreumType.micro.copyWith(color: k.fgSubtle, height: 1.625),
            ),
            // The web's sr-only table (ExchangeTrendChart.tsx:130-133).
            Semantics(
              container: true,
              label: [
                '${context.t('일별 참고환율')} · $heading',
                '${context.t('날짜')} · ${context.t('원화 (KRW)')}',
                for (final p in points) '${p.date} · ${money(p.krw)}',
              ].join('\n'),
              child: const SizedBox(width: 1, height: 1),
            ),
          ],
        ],
      ),
    );
  }
}

const _tab = [FontFeature.tabularFigures()];

String _valueAt(List<TrendPoint> points, int i, String Function(double) money) {
  final p = points[i.clamp(0, points.length - 1)];
  return '${p.date} · ${money(p.krw)}';
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.points,
    required this.days,
    required this.start,
    required this.end,
    required this.index,
    required this.active,
    required this.color,
    required this.line,
    required this.label,
    required this.locale,
  });
  final List<TrendPoint> points;
  final int days;
  final double start, end;
  final int index;
  final bool active;
  final Color color, line, label;
  final AppLocale locale;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / _w, sy = size.height / _h;
    final domain = niceScale([for (final p in points) p.krw]);
    double x(String date) =>
        (_left + (dateMs(date) - start) / (end - start) * (_right - _left)) *
        sx;
    double xt(double t) =>
        (_left + (t - start) / (end - start) * (_right - _left)) * sx;
    double y(double v) =>
        (_bottom -
            (v - domain.min) / (domain.max - domain.min) * (_bottom - _top)) *
        sy;
    final grid = Paint()
      ..color = line
      ..strokeWidth = .7;
    void text(String s, Offset at, TextAlign align) {
      final tp = TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            fontSize: 10,
            color: label,
            fontFamily: OreumType.family,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final dx = switch (align) {
        TextAlign.end || TextAlign.right => at.dx - tp.width,
        TextAlign.center => at.dx - tp.width / 2,
        _ => at.dx,
      };
      tp.paint(canvas, Offset(dx, at.dy - tp.height + 2));
    }

    for (final tick in domain.ticks) {
      canvas.drawLine(
        Offset(_left * sx, y(tick)),
        Offset(_right * sx, y(tick)),
        grid,
      );
      text(
        axisNumber(tick, locale),
        Offset((_w - 1) * sx, y(tick) + 3.5 * sy + 3),
        TextAlign.end,
      );
    }
    final marks = [start, start + ((days - 1) ~/ 2) * dayMs, end];
    for (var i = 0; i < marks.length; i++) {
      final px = xt(marks[i]);
      _dashed(
        canvas,
        Offset(px, _top * sy),
        Offset(px, _bottom * sy),
        grid,
        2,
        3,
      );
      final d = DateTime.fromMillisecondsSinceEpoch(
        marks[i].round(),
        isUtc: true,
      );
      text(
        _shortDate(d),
        Offset(px, (_h - 4) * sy),
        i == 0
            ? TextAlign.start
            : i == 2
            ? TextAlign.end
            : TextAlign.center,
      );
    }
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final o = Offset(x(points[i].date), y(points[i].krw));
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    final area = Path.from(path)
      ..lineTo(x(points.last.date), _bottom * sy)
      ..lineTo(x(points.first.date), _bottom * sy)
      ..close();
    canvas.drawPath(area, Paint()..color = color.withValues(alpha: .06));
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    final p = points[index];
    if (active) {
      _dashed(
        canvas,
        Offset(x(p.date), _top * sy),
        Offset(x(p.date), _bottom * sy),
        Paint()
          ..color = color.withValues(alpha: .55)
          ..strokeWidth = 1,
        3,
        3,
      );
    }
    canvas.drawCircle(Offset(x(p.date), y(p.krw)), 3, Paint()..color = color);
  }

  String _shortDate(DateTime d) => trendShortDate(d, locale);

  static void _dashed(
    Canvas c,
    Offset a,
    Offset b,
    Paint p,
    double on,
    double off,
  ) {
    final len = (b - a).distance;
    if (len <= 0) return;
    final dir = (b - a) / len;
    for (var d = 0.0; d < len; d += on + off) {
      c.drawLine(a + dir * d, a + dir * (d + on).clamp(0, len), p);
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.points != points ||
      old.index != index ||
      old.active != active ||
      old.color != color ||
      old.days != days;
}

/// The chart's date ticks — ExchangeTrendChart.tsx shortDate:
/// Intl.DateTimeFormat(LOCALE_TAG, {month:'numeric', day:'numeric'}).
/// Russian writes both parts with two digits and a dot (ICU 78「04.03」).
String trendShortDate(DateTime d, AppLocale locale) => switch (locale) {
  AppLocale.ko => '${d.month}. ${d.day}.',
  AppLocale.en => '${d.month}/${d.day}',
  AppLocale.ja ||
  AppLocale.zh ||
  AppLocale.zhTW ||
  AppLocale.yue => '${d.month}/${d.day}',
  AppLocale.th || AppLocale.id || AppLocale.ms => '${d.day}/${d.month}',
  AppLocale.es || AppLocale.vi => '${d.day}/${d.month}',
  AppLocale.ru =>
    '${'${d.day}'.padLeft(2, '0')}.${'${d.month}'.padLeft(2, '0')}',
};
