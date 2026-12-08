// Durations, weekdays and dates in Russian · Spanish · Vietnamese —
// client/lib/format.ts, features/course/schedule.ts (dateLabel, durLabel),
// features/weather/local-weather.ts (stampLabel) at 2cb10b1. Vectors from
// scripts/test-i18n-prebuilt.ts, scripts/test-i18n-cross-service.ts and
// scripts/test-local-weather.ts.
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';

void main() {
  // 2026-11-15 is a Sunday.
  const week = [
    '2026-11-15',
    '2026-11-16',
    '2026-11-17',
    '2026-11-18',
    '2026-11-19',
    '2026-11-20',
    '2026-11-21',
  ];

  test('Russian: durations, weekdays, dates (test-i18n-prebuilt.ts)', () {
    const l = AppLocale.ru;
    expect(
      [
        for (final m in [45, 60, 90, 125]) minToHM(m, l),
      ],
      ['45 мин', '1 ч', '1 ч 30 мин', '2 ч 5 мин'],
    );
    expect(
      [
        for (final m in [0, 45, 60, 90]) durLabel(m, l),
      ],
      ['0 мин', '45 мин', '1 ч', '1 ч 30 мин'],
    );
    expect(
      [for (final d in week) weekday(d, l)],
      ['вс', 'пн', 'вт', 'ср', 'чт', 'пт', 'сб'],
    );
    expect(dateLabel('2026-11-16', l), '16 ноя (пн)');
    expect(dateLabel('2026-05-01', l), '1 мая (пт)');
    expect(dateLabel('2026-12-25', l), '25 дек (пт)');
  });

  test('Spanish and Vietnamese: durations, weekdays, dates '
      '(test-i18n-cross-service.ts)', () {
    expect(minToHM(90, AppLocale.es), '1 h 30 min');
    expect(minToHM(90, AppLocale.vi), '1 giờ 30 phút');
    expect(dateLabel('2026-11-16', AppLocale.es), '16 nov (lun)');
    expect(dateLabel('2026-11-16', AppLocale.vi), 'T2, 16/11');

    expect(
      [
        for (final m in [45, 60, 125]) minToHM(m, AppLocale.es),
      ],
      ['45 min', '1 h', '2 h 5 min'],
    );
    expect(
      [
        for (final m in [45, 60, 125]) minToHM(m, AppLocale.vi),
      ],
      ['45 phút', '1 giờ', '2 giờ 5 phút'],
    );
    expect(
      [for (final d in week) weekday(d, AppLocale.es)],
      ['dom', 'lun', 'mar', 'mié', 'jue', 'vie', 'sáb'],
    );
    expect(
      [for (final d in week) weekday(d, AppLocale.vi)],
      ['CN', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7'],
    );
    // Every month of the Spanish table; Vietnamese writes numbers.
    expect(
      [
        for (var m = 1; m <= 12; m++)
          dateLabel('2026-${'$m'.padLeft(2, '0')}-01', AppLocale.es),
      ],
      [
        '1 ene (jue)',
        '1 feb (dom)',
        '1 mar (dom)',
        '1 abr (mié)',
        '1 may (vie)',
        '1 jun (lun)',
        '1 jul (mié)',
        '1 ago (sáb)',
        '1 sep (mar)',
        '1 oct (jue)',
        '1 nov (dom)',
        '1 dic (mar)',
      ],
    );
    expect(dateLabel('2026-05-01', AppLocale.vi), 'T6, 1/5');
    expect(dateLabel('2026-11-15', AppLocale.vi), 'CN, 15/11');
  });

  test('calendar headers: seven distinct cells, twelve months', () {
    for (final days in [ruWeekdays, esWeekdays, viWeekdays]) {
      expect(days, hasLength(7));
      expect(days.toSet(), hasLength(7));
    }
    expect(ruMonths, hasLength(12));
    expect(esMonths, hasLength(12));
    expect(ruMonths.toSet(), hasLength(12));
    expect(esMonths.toSet(), hasLength(12));
    for (var wd = 0; wd < 7; wd++) {
      expect(weekdayName(wd, AppLocale.ru), ruWeekdays[wd]);
      expect(weekdayName(wd, AppLocale.es), esWeekdays[wd]);
      expect(weekdayName(wd, AppLocale.vi), viWeekdays[wd]);
    }
  });

  // 'course durations reuse the shared formatter for all locales while
  // keeping the nonpositive clamp'.
  test('durLabel clamps to zero in all twelve languages and otherwise equals '
      'minToHM', () {
    const zero = {
      'ko': '0분',
      'en': '0m',
      'ja': '0分',
      'zh': '0分',
      'zh-TW': '0分',
      'yue': '0分鐘',
      'th': '0 นาที',
      'id': '0 mnt',
      'ms': '0 min',
      'ru': '0 мин',
      'es': '0 min',
      'vi': '0 phút',
    };
    expect(zero.keys, [for (final l in AppLocale.values) l.code]);
    for (final l in AppLocale.values) {
      for (final m in [-100000, -1, 0]) {
        expect(durLabel(m, l), zero[l.code], reason: '${l.code}: $m');
      }
      for (final m in [15, 45, 60, 90, 125]) {
        expect(durLabel(m, l), minToHM(m, l), reason: '${l.code}: $m');
      }
    }
  });

  test('stampLabel: day first, Russian with a dot (local-weather.ts)', () {
    const stamp = '202603041205';
    expect(stampLabel(stamp, AppLocale.ko), '03/04 12:05');
    expect(stampLabel(stamp, AppLocale.en), '03/04 12:05');
    expect(stampLabel(stamp, AppLocale.id), '04/03 12:05');
    expect(stampLabel(stamp, AppLocale.ms), '04/03 12:05');
    expect(stampLabel(stamp, AppLocale.ru), '04.03 12:05');
    expect(stampLabel(stamp, AppLocale.es), '04/03 12:05');
    expect(stampLabel(stamp, AppLocale.vi), '04/03 12:05');
    expect(stampLabel('202611171200', AppLocale.ru), '17.11 12:00');
    expect(stampLabel(null, AppLocale.ru), '–');
    expect(stampLabel('2026', AppLocale.vi), '–');
    // DAY_FIRST = id · ms · ru · es · vi.
    expect(
      [
        for (final l in AppLocale.values)
          if (dayFirst(l)) l.code,
      ],
      ['id', 'ms', 'ru', 'es', 'vi'],
    );
  });

  test('the earlier nine languages are unchanged', () {
    expect(minToHM(90, AppLocale.en), '1h 30m');
    expect(dateLabel('2026-11-16', AppLocale.en), 'Nov 16 (Mon)');
    expect(minToHM(90, AppLocale.ko), '1시간 30분');
    expect(dateLabel('2026-11-16', AppLocale.ko), '11월 16일(월)');
    expect(minToHM(90, AppLocale.ms), '1 jam 30 min');
    expect(dateLabel('2026-08-01', AppLocale.ms), '1 Ogo (Sab)');
  });
}
