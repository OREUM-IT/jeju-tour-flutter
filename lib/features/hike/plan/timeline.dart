/// 🧾 일자별 타임라인 (client/features/plan/Timeline.tsx) — DayTimeline,
/// StepItem, HoursLine, DemandLine.
library;

import 'package:flutter/material.dart';

import '../../../app/menus.dart' show CertPrefill;
import '../../../i18n/i18n.dart';
import '../../../models/json.dart';
import '../../../models/plan.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/containers.dart';
import '../../../ui/icons/oreum_icons.dart';
import '../../../ui/pressable.dart';
import '../../../ui/wx_credit_widget.dart';
import '../widgets.dart';
import 'bus_guide.dart';
import 'hike_card.dart';
import 'step_extras.dart';
import 'weather_chips.dart';

/// HOURS_STYLE — tag is a Korean key.
({String icon, String tag}) hoursStyle(String status) => switch (status) {
  'confirmed' => (icon: '🕘', tag: '영업 확인'),
  'closed' => (icon: '⛔', tag: '휴무'),
  'nature' => (icon: '🌿', tag: '야외'),
  _ => (icon: '❔', tag: '미확인'),
};

const _koWeekdays = '일월화수목금토';

/// dayWord — a one-letter Korean weekday (목) becomes the screen language's
/// weekday; other words go through the public-text translator.
String dayWord(Translate t, String word, AppLocale locale) {
  final i = word.length == 1 ? _koWeekdays.indexOf(word) : -1;
  return i >= 0
      ? weekday('2026-11-${22 + i}', locale) // 2026-11-22 is a Sunday
      : translatePublicText(t, word);
}

/// won — 만원 above 10,000 (one decimal), else grouped 원.
String _won(num n) => n >= 10000
    ? '${jsString((n / 1000).round() / 10)}만원'
    : '${groupThousands(n)}원';

/// money — Korean in 만원; other languages the 원 amount as digits.
String money(Translate t, AppLocale locale, num n) => locale == AppLocale.ko
    ? _won(n)
    : t('{fare}원', {'fare': groupThousands(n)});

class HoursLine extends StatelessWidget {
  const HoursLine({super.key, required this.hours});
  final HoursBadge hours;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final st = hoursStyle(hours.status);
    final color = switch (hours.status) {
      'confirmed' => k.success,
      'closed' => k.danger,
      'nature' => k.textPrimary,
      _ => k.warning,
    };
    final today = hours.today;
    final style = OreumType.caption
        .weight(FontWeight.w500)
        .copyWith(color: color);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: HikeLinkedText(
        (_, link) => TextSpan(
          style: style,
          children: [
            TextSpan(
              text:
                  '${t(st.tag)}${today.isNotEmpty ? ' · ${dayWord(t, today.split(' ').first, context.appLocale)}' : ''}',
            ),
            if (hours.url != null) ...[
              const TextSpan(text: '  '),
              link(t('지도'), () => hikeOpenUrl(hours.url!), color: color),
            ],
          ],
        ),
      ),
    );
  }
}

/// 맛집 가격대·웨이팅 추정 · 명소 도착 시각 혼잡도.
class DemandLine extends StatelessWidget {
  const DemandLine({super.key, required this.step});
  final PlanStep step;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final locale = context.appLocale;
    final pr = step.place?.price;
    final median = asDoubleOrNull(pr?['median']);
    final w = step.wait, c = step.crowd;
    if ((median == null || median == 0) && w == null && c == null) {
      return const SizedBox.shrink();
    }
    final cap = OreumType.caption.copyWith(color: k.fgMuted);
    String m(Object? n) => money(t, locale, asDouble(n));
    final min = asDoubleOrNull(pr?['min']), max = asDoubleOrNull(pr?['max']);
    final level = asString(c?['level']);
    final crowdColor = switch (level) {
      '혼잡' => k.danger,
      '보통' => k.warning,
      '여유' => k.success,
      _ => k.fgMuted,
    };
    Widget item(String icon, String text, Color color, [String? tip]) {
      Widget row = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          OreumIcon(
            icon,
            size: 14,
            color: color == k.fgMuted ? k.fgSubtle : color,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(text, style: cap.copyWith(color: color)),
          ),
        ],
      );
      if (tip != null && tip.isNotEmpty) {
        row = Tooltip(message: tip, child: row);
      }
      return row;
    }

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        spacing: 12,
        runSpacing: 2,
        children: [
          if (median != null && median > 0)
            item(
              'food',
              '${t('대표 메뉴 {p}', {'p': m(median)})}${min != null && max != null && min > 0 && max > 0 && min != max ? ' (${m(min)}~${m(max)})' : ''}',
              k.fgMuted,
            ),
          if (w != null)
            item(
              'clock',
              t('웨이팅 약 {n}분 추정 (일정에 반영)', {'n': w['min']}),
              k.warning,
              translatePublicText(t, asString(w['basis'])),
            ),
          if (c != null)
            item(
              'users',
              '${t('혼잡도 {l}', {'l': t(level)})}${level != '여유' && c['quietHour'] != null ? ' · ${t('{h}시가 한산', {'h': c['quietHour']})}' : ''}',
              crowdColor,
              translatePublicText(t, asString(c['src'])),
            ),
        ],
      ),
    );
  }
}

class StepItem extends StatefulWidget {
  const StepItem({
    super.key,
    required this.step,
    required this.color,
    required this.highlight,
    required this.transitFrom,
    required this.date,
    required this.transport,
    this.onCertify,
    this.last = false,
  });
  final PlanStep step;
  final Color color;
  final bool highlight;
  final ValueChanged<CertPrefill>? onCertify;
  final PlanPlace? transitFrom;
  final String date;
  final PlanTransport transport;
  final bool last;

  @override
  State<StepItem> createState() => _StepItemState();
}

class _StepItemState extends State<StepItem> {
  bool _open = false;

  @override
  void didUpdateWidget(StepItem old) {
    super.didUpdateWidget(old);
    if (widget.highlight && !old.highlight) _reveal();
  }

  @override
  void initState() {
    super.initState();
    if (widget.highlight) _reveal();
  }

  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    Scrollable.ensureVisible(
      context,
      alignment: .5,
      duration: const Duration(milliseconds: 300),
    );
  });

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final s = widget.step;
    final hike = s.hike;
    final travel = s.travel;
    final hasMore = s.alts.isNotEmpty || s.tips.isNotEmpty;
    final certify = s.type == 'hike' && hike != null ? widget.onCertify : null;
    final mini = OreumType.caption.weight(FontWeight.w600);
    final place = s.place;

    String? selectedLabel() {
      for (final c in hike?.combos ?? const <JsonMap>[]) {
        if (c['key'] == hike!.selected) return asString(c['label']);
      }
      return null;
    }

    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: widget.highlight ? k.primaryBright : k.line,
          width: widget.highlight ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            runSpacing: 2,
            children: [
              Text(
                translatePublicText(t, s.title),
                style: OreumType.body
                    .weight(FontWeight.w700)
                    .copyWith(color: k.fg),
              ),
              Text(
                '${s.time}${s.dur > 0 ? '–${s.end}' : ''}',
                style: OreumType.caption
                    .weight(FontWeight.w600)
                    .copyWith(
                      color: k.fgSubtle,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
            ],
          ),
          if (place?.hours != null) HoursLine(hours: place!.hours!),
          DemandLine(step: s),
          if (hike != null) HikeCard(hike: hike),
          if (s.challenge != null)
            ChallengeStepInfo(c: s.challenge!, onCertify: widget.onCertify),
          if (s.booking != null) BookingLinks(booking: s.booking!),
          if (certify != null || hasMore)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(
                spacing: 16,
                children: [
                  if (certify != null)
                    _Mini(
                      icon: 'flag',
                      label: t('정상 인증'),
                      style: mini,
                      color: k.fgMuted,
                      hover: k.fg,
                      onTap: () => certify(
                        CertPrefill(
                          route: selectedLabel() ?? '',
                          targetId: hike!.selected != null
                              ? 'baengnokdam'
                              : 'eoseungsaeng',
                        ),
                      ),
                    ),
                  if (hasMore)
                    _Mini(
                      label: _open
                          ? t('접기 ▲')
                          : s.alts.isNotEmpty
                          ? t('팁 · 대안 {n}곳 보기 ▼', {'n': s.alts.length})
                          : t('팁 보기 ▼'),
                      style: mini,
                      color: k.textPrimary,
                      hover: k.primaryStrong,
                      onTap: () => setState(() => _open = !_open),
                    ),
                ],
              ),
            ),
          if (_open)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: k.fillWeak,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: k.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final tip in s.tips)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '• ',
                            style: OreumType.caption.copyWith(
                              color: k.fgDisabled,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              translatePublicText(t, tip),
                              style: OreumType.caption.copyWith(
                                color: k.fgMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (s.type == 'hike' && hike != null)
                    WxCredit(
                      spec: specFromSummitAssess(hike.weather, hike.weatherRaw),
                      margin: const EdgeInsets.only(bottom: 6),
                    ),
                  if (s.alts.isNotEmpty)
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final a in s.alts)
                          OreumBadge(
                            '${t('대안')} · ${t(a.name)}${a.distKm != null ? ' (${js(a.distKm)}km)' : ''}${a.hours?.status == 'confirmed' ? ' · ${translatePublicText(t, a.hours!.today.replaceFirst(RegExp(r'^\S+ '), ''))}' : ''}',
                            tone: a.hours?.status == 'confirmed'
                                ? BadgeTone.green
                                : BadgeTone.slate,
                          ),
                      ],
                    ),
                ],
              ),
            ),
        ],
      ),
    );

    final travelLine = travel.min > 0
        ? Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  travel.mode == 'walk'
                      ? t('걸어서 {n}분', {'n': travel.min})
                      : travel.mode == 'bus'
                      ? t('버스 {n}분', {'n': travel.min})
                      : t('이동 {n}분', {'n': travel.min}),
                  style: OreumType.micro.copyWith(color: k.fgSubtle),
                ),
                if (widget.transport == PlanTransport.bus &&
                    widget.transitFrom != null &&
                    place != null &&
                    travel.mode != 'walk')
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: BusGuide(
                      from: widget.transitFrom!,
                      to: place,
                      date: widget.date,
                      departMin: hmToMin(s.time) - travel.min.round(),
                    ),
                  ),
              ],
            ),
          )
        : null;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // timeline-line: the rail behind the step icons.
        if (!widget.last)
          Positioned(
            left: 19,
            top: 0,
            bottom: -16,
            child: Container(width: 2, color: k.line),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (travelLine != null)
              Padding(
                padding: const EdgeInsets.only(left: 48),
                child: travelLine,
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _StepIcon(icon: s.icon, color: widget.color),
                const SizedBox(width: 8),
                Expanded(child: card),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _StepIcon extends StatelessWidget {
  const _StepIcon({required this.icon, required this.color});
  final String icon;
  final Color color;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.tokens.surface,
        shape: BoxShape.circle,
        border: Border.all(color: color, width: 2),
      ),
      child: Text(icon, style: const TextStyle(fontSize: 18, height: 1)),
    ),
  );
}

class _Mini extends StatelessWidget {
  const _Mini({
    required this.label,
    required this.style,
    required this.color,
    required this.hover,
    required this.onTap,
    this.icon,
  });
  final String label;
  final TextStyle style;
  final Color color;
  final Color hover;
  final VoidCallback onTap;
  final String? icon;
  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    semanticLabel: label,
    builder: (context, s) {
      final c = s.hovered ? hover : color;
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 36),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              OreumIcon(icon!, size: 14, color: c),
              const SizedBox(width: 4),
            ],
            Text(label, style: style.copyWith(color: c)),
          ],
        ),
      );
    },
  );
}

class DayTimeline extends StatelessWidget {
  const DayTimeline({
    super.key,
    required this.day,
    required this.color,
    required this.highlightStep,
    required this.transport,
    this.onCertify,
  });
  final PlanDay day;
  final Color color;
  final int? highlightStep;
  final ValueChanged<CertPrefill>? onCertify;
  final PlanTransport transport;

  /// 직전 장소(버스 출발지) — 같은 장소로 돌아오는 이동은 제외.
  static List<PlanPlace?> legs(List<PlanStep> steps) => [
    for (var i = 0; i < steps.length; i++)
      () {
        PlanPlace? prev;
        for (var j = i - 1; j >= 0; j--) {
          if (steps[j].place != null) {
            prev = steps[j].place;
            break;
          }
        }
        final p = steps[i].place;
        return prev != null &&
                p != null &&
                (prev.lat != p.lat || prev.lon != p.lon)
            ? prev
            : null;
      }(),
  ];

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final steps = day.steps;
    final from = legs(steps);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '${t('{n}일차', {'n': day.day})} · ${weekday(day.date, context.appLocale)}',
                          style: UiText.sectionTitle(k),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    translatePublicText(t, day.title),
                    style: UiText.body(k),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: OreumTag('${js(day.km)}km'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        WeatherChips(day: day),
        const SizedBox(height: 20),
        for (var i = 0; i < steps.length; i++) ...[
          if (i > 0) const SizedBox(height: 16),
          StepItem(
            key: ValueKey('${day.date}-$i'),
            step: steps[i],
            color: color,
            highlight: highlightStep == i,
            onCertify: onCertify,
            transitFrom: from[i],
            date: day.date,
            transport: transport,
            last: i == steps.length - 1,
          ),
        ],
      ],
    );
  }
}
