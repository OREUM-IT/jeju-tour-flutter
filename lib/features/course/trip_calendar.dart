/// 📅 여행 날짜 달력 (TripCalendar.tsx) — pick the start then the return day.
library;

import 'package:flutter/material.dart';

import '../../core/kst.dart';
import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/pressable.dart';
import 'engine/schedule.dart';
import 'widgets.dart';

/// pickDate — no start or both picked → new start · same day → day trip ·
/// earlier → swaps · later → return day.
(String?, String?) pickDate(String? start, String? end, String day) {
  if (start == null || end != null) return (day, null);
  if (day == start) return (start, start);
  if (day.compareTo(start) < 0) return (day, start);
  return (start, day);
}

/// Web WEEKDAYS (Sunday first).
const _weekdays = <AppLocale, List<String>>{
  AppLocale.ko: ['일', '월', '화', '수', '목', '금', '토'],
  AppLocale.en: ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'],
  AppLocale.ja: ['日', '月', '火', '水', '木', '金', '土'],
  AppLocale.zh: ['日', '一', '二', '三', '四', '五', '六'],
  AppLocale.zhTW: ['日', '一', '二', '三', '四', '五', '六'],
  AppLocale.yue: ['日', '一', '二', '三', '四', '五', '六'],
  AppLocale.th: ['อา', 'จ', 'อ', 'พ', 'พฤ', 'ศ', 'ส'],
  AppLocale.id: idWeekdays,
  AppLocale.ms: msWeekdays,
  AppLocale.ru: ruWeekdays,
  AppLocale.es: esWeekdays,
  AppLocale.vi: viWeekdays,
};

/// The 14-day rule: a return day must stay within MAX_DAYS of the start.
bool tooLong(String? start, String? end, String day) =>
    start != null &&
    end == null &&
    day.compareTo(start) > 0 &&
    Kst.daysBetween(start, day) >= maxDays;

class TripCalendar extends StatefulWidget {
  const TripCalendar({
    super.key,
    required this.start,
    required this.end,
    required this.today,
    required this.onChanged,
  });
  final String? start;
  final String? end;
  final String today;
  final void Function(String? start, String? end) onChanged;

  @override
  State<TripCalendar> createState() => _TripCalendarState();
}

class _TripCalendarState extends State<TripCalendar> {
  late String _ym = (widget.start ?? widget.today).substring(0, 7);

  void _shift(int n) {
    final y = int.parse(_ym.substring(0, 4)), m = int.parse(_ym.substring(5));
    final d = DateTime.utc(y, m + n, 1);
    setState(
      () => _ym =
          '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final i18n = I18nScope.of(context);
    final y = int.parse(_ym.substring(0, 4)), m = int.parse(_ym.substring(5));
    final first = DateTime.utc(y, m, 1);
    final daysIn = DateTime.utc(y, m + 1, 0).day;
    final cells = <String?>[
      for (var i = 0; i < first.weekday % 7; i++) null,
      for (var i = 1; i <= daysIn; i++) '$_ym-${i.toString().padLeft(2, '0')}',
    ];
    final s = widget.start, e = widget.end;
    final picking = s != null && e == null;
    final multi = s != null && e != null && s != e;
    bool inRange(String d) =>
        s != null && e != null && d.compareTo(s) >= 0 && d.compareTo(e) <= 0;
    final title = context.t('{y}년 {m}월', {'y': y, 'm': m});
    Widget nav(String icon, String label, int n) => Pressable(
      onTap: () => _shift(n),
      semanticLabel: label,
      borderRadius: BorderRadius.circular(44),
      builder: (_, st) => Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: st.hovered ? k.fill : null,
        ),
        child: OreumIcon(icon, size: 20, color: k.fgMuted),
      ),
    );
    final rows = <Widget>[];
    for (var r = 0; r < cells.length; r += 7) {
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              for (var c = r; c < r + 7; c++)
                Expanded(
                  child: c >= cells.length || cells[c] == null
                      ? const SizedBox(height: 40)
                      : _day(
                          context,
                          cells[c]!,
                          title,
                          picking,
                          multi,
                          inRange,
                        ),
                ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              nav('chevron-left', context.t('이전 달'), -1),
              Expanded(
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: body(
                    context,
                    w: FontWeight.w700,
                  ).copyWith(fontSize: 17),
                ),
              ),
              nav('chevron-right', context.t('다음 달'), 1),
            ],
          ),
          Row(
            children: [
              for (final w in _weekdays[i18n.locale]!)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      w,
                      textAlign: TextAlign.center,
                      style: caption(context, color: k.fgSubtle),
                    ),
                  ),
                ),
            ],
          ),
          ...rows,
          const SizedBox(height: 8),
          Text(
            picking
                ? context.t('귀가일을 고르세요 (출발일 포함 최대 {max}일 · {until}까지)', {
                    'max': maxDays,
                    'until': Kst.addDays(s, maxDays - 1),
                  })
                : context.t('출발일 → 귀가일 순으로 누르세요 · 같은 날 두 번이면 당일 여행'),
            style: caption(context, color: k.fgSubtle),
          ),
        ],
      ),
    );
  }

  Widget _day(
    BuildContext context,
    String day,
    String title,
    bool picking,
    bool multi,
    bool Function(String) inRange,
  ) {
    final k = context.tokens;
    final s = widget.start, e = widget.end, today = widget.today;
    final isStart = day == s, isEnd = day == e;
    final mid = inRange(day) && !isStart && !isEnd;
    final past = day.compareTo(today) < 0;
    final disabled = tooLong(s, e, day) || past;
    final n = int.parse(day.substring(8));
    final band = !multi
        ? null
        : mid
        ? (0.0, 0.0)
        : isStart
        ? (0.5, 0.0)
        : isEnd
        ? (0.0, 0.5)
        : null;
    final on = isStart || isEnd;
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final size = w.clamp(0.0, 44.0);
        return SizedBox(
          height: size < 32 ? 32 : size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (band != null)
                Positioned(
                  left: w * band.$1,
                  right: w * band.$2,
                  top: 0,
                  bottom: 0,
                  child: ColoredBox(color: k.primaryWeak),
                ),
              Pressable(
                onTap: disabled
                    ? null
                    : () {
                        final (a, b) = pickDate(s, e, day);
                        widget.onChanged(a, b);
                      },
                semanticLabel:
                    '$title $n${day == today ? ', ${context.t('오늘')}' : ''}',
                selected: on,
                borderRadius: BorderRadius.circular(44),
                disabledOpacity: 1,
                builder: (_, st) => Container(
                  width: size,
                  height: size,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: on
                        ? k.primary
                        : (st.hovered && !disabled && !mid ? k.fill : null),
                    border: day == today && !on && !mid
                        ? Border.all(color: k.primary)
                        : null,
                  ),
                  child: Text(
                    '$n',
                    style: label(
                      context,
                      color: on
                          ? Colors.white
                          : disabled
                          ? k.fgDisabled
                          : mid
                          ? k.primaryStrong
                          : k.fg,
                      w: on || day == today
                          ? FontWeight.w700
                          : mid
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
