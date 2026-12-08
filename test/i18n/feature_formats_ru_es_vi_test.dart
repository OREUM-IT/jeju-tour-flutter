// The per-language tables outside lib/i18n in Russian · Spanish · Vietnamese.
// On the web these come from the browser (Intl.DateTimeFormat,
// toLocaleTimeString, Intl.DisplayNames with LOCALE_TAG ru-RU · es-ES ·
// vi-VN); the expected values here were printed by Node 22 (ICU 78, CLDR 48)
// with the options of the web call named at each test.
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/account/country_names.dart';
import 'package:jeju_tour_flutter/features/community/community_api.dart';
import 'package:jeju_tour_flutter/features/home/exchange/bank_exchange_panel.dart';
import 'package:jeju_tour_flutter/features/home/exchange/trend_chart.dart';
import 'package:jeju_tour_flutter/features/weather/weather_format.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';
import 'package:jeju_tour_flutter/ui/wx_credit.dart';

void main() {
  // BankExchangePanel.tsx: toLocaleString(tag, {year, month, day, hour,
  // minute: '2-digit', hour12: false, timeZone: 'Asia/Seoul'}).
  test('postedKst — the bank table time', () {
    const iso = '2026-11-24T00:06:00Z';
    expect(postedKst(iso, AppLocale.ru), '24.11.2026, 09:06');
    expect(postedKst(iso, AppLocale.es), '24/11/2026, 09:06');
    expect(postedKst(iso, AppLocale.vi), '09:06 24/11/2026');
    // Midnight UTC+9 belongs to the next Jeju day; one-digit parts are padded.
    const early = '2026-03-03T15:05:00Z';
    expect(postedKst(early, AppLocale.ru), '04.03.2026, 00:05');
    expect(postedKst(early, AppLocale.es), '04/03/2026, 00:05');
    expect(postedKst(early, AppLocale.vi), '00:05 04/03/2026');
    // Unchanged neighbours.
    expect(postedKst(iso, AppLocale.ms), '24/11/2026, 09:06');
    expect(postedKst(iso, AppLocale.id), '24/11/2026, 09.06');
  });

  // WeatherLivePage.tsx timeLabel: toLocaleTimeString(tag, {hour: '2-digit',
  // minute: '2-digit', timeZone: 'Asia/Seoul'}).
  test('kstTimeLabel — 24-hour clock with a colon', () {
    const iso = [
      '2026-11-24T13:05:00Z',
      '2026-11-24T01:05:00Z',
      '2026-11-24T15:05:00Z',
    ];
    for (final l in [AppLocale.ru, AppLocale.es, AppLocale.vi]) {
      expect(
        [for (final i in iso) kstTimeLabel(i, l)],
        ['22:05', '10:05', '00:05'],
        reason: l.code,
      );
    }
  });

  // ExchangeTrendChart.tsx shortDate: {month: 'numeric', day: 'numeric'}.
  test('trendShortDate — the chart ticks', () {
    final days = [
      DateTime(2026, 11, 17),
      DateTime(2026, 3, 4),
      DateTime(2026, 12, 31),
      DateTime(2026, 1, 1),
    ];
    String all(AppLocale l) =>
        [for (final d in days) trendShortDate(d, l)].join(' ');
    expect(all(AppLocale.ru), '17.11 04.03 31.12 01.01');
    expect(all(AppLocale.es), '17/11 4/3 31/12 1/1');
    expect(all(AppLocale.vi), '17/11 4/3 31/12 1/1');
    // The nine earlier languages keep their values.
    expect(all(AppLocale.ko), '11. 17. 3. 4. 12. 31. 1. 1.');
    expect(all(AppLocale.en), '11/17 3/4 12/31 1/1');
    expect(all(AppLocale.ja), '11/17 3/4 12/31 1/1');
    expect(all(AppLocale.th), '17/11 4/3 31/12 1/1');
    expect(all(AppLocale.id), '17/11 4/3 31/12 1/1');
  });

  // community/api.ts displayDate: {month: 'long', day: 'numeric',
  // timeZone: 'Asia/Seoul'}.
  test('displayDate — month name and day in Jeju time', () {
    const late = '2026-11-20T20:00:00Z'; // 21 November in Jeju
    expect(displayDate(late, AppLocale.ru), '21 ноября');
    expect(displayDate(late, AppLocale.es), '21 de noviembre');
    expect(displayDate(late, AppLocale.vi), '21 tháng 11');
    const may = '2026-05-01T00:00:00Z';
    expect(displayDate(may, AppLocale.ru), '1 мая');
    expect(displayDate(may, AppLocale.es), '1 de mayo');
    expect(displayDate(may, AppLocale.vi), '1 tháng 5');
    // All twelve months (the 15th, noon UTC).
    String month(int m, AppLocale l) => displayDate(
      '2026-${'$m'.padLeft(2, '0')}-15T12:00:00Z',
      l,
    ).replaceFirst(RegExp(r'^15 (de )?'), '');
    expect(
      [for (var m = 1; m <= 12; m++) month(m, AppLocale.ru)],
      [
        'января',
        'февраля',
        'марта',
        'апреля',
        'мая',
        'июня',
        'июля',
        'августа',
        'сентября',
        'октября',
        'ноября',
        'декабря',
      ],
    );
    expect(
      [for (var m = 1; m <= 12; m++) month(m, AppLocale.es)],
      [
        'enero',
        'febrero',
        'marzo',
        'abril',
        'mayo',
        'junio',
        'julio',
        'agosto',
        'septiembre',
        'octubre',
        'noviembre',
        'diciembre',
      ],
    );
    expect(
      [for (var m = 1; m <= 12; m++) month(m, AppLocale.vi)],
      [for (var m = 1; m <= 12; m++) 'tháng $m'],
    );
  });

  // ProfileFields.tsx: Intl.DisplayNames([tag], {type: 'region'}) sorted with
  // localeCompare(tag).
  group('country names', () {
    final codes = countryNames[AppLocale.ko]!.keys.toSet();

    test('every language has a name for every code and a full order', () {
      expect(countryNames.keys.toSet(), AppLocale.values.toSet());
      expect(countryOrder.keys.toSet(), AppLocale.values.toSet());
      for (final l in AppLocale.values) {
        final names = countryNames[l]!;
        expect(names.keys.toSet(), codes, reason: l.code);
        final order = countryOrder[l]!;
        expect(order, hasLength(codes.length), reason: l.code);
        expect(order.toSet(), codes, reason: l.code);
        for (final e in names.entries) {
          expect(e.value.trim(), isNotEmpty, reason: '${l.code} ${e.key}');
        }
      }
    });

    test('Russian · Spanish · Vietnamese names and order', () {
      String names(AppLocale l) => [
        for (final c in ['KR', 'US', 'JP', 'CN', 'VN', 'RU', 'ES', 'GB'])
          countryName(c, l),
      ].join(' | ');
      expect(
        names(AppLocale.ru),
        'Республика Корея | Соединенные Штаты | Япония | Китай | Вьетнам | '
        'Россия | Испания | Великобритания',
      );
      expect(
        names(AppLocale.es),
        'Corea del Sur | Estados Unidos | Japón | China | Vietnam | Rusia | '
        'España | Reino Unido',
      );
      expect(
        names(AppLocale.vi),
        'Hàn Quốc | Hoa Kỳ | Nhật Bản | Trung Quốc | Việt Nam | Nga | '
        'Tây Ban Nha | Vương quốc Anh',
      );
      expect(countryName('CI', AppLocale.ru), 'Кот-д’Ивуар');
      expect(countryName('HK', AppLocale.es), 'RAE de Hong Kong (China)');
      expect(
        countryName('HK', AppLocale.vi),
        'Đặc khu Hành chính Hồng Kông, Trung Quốc',
      );
      expect(countryName('ZZ', AppLocale.vi), 'ZZ');

      expect(countryOrder[AppLocale.ru]!.take(5), [
        'AU',
        'AT',
        'AZ',
        'AX',
        'AL',
      ]);
      expect(countryOrder[AppLocale.es]!.take(5), [
        'AF',
        'AL',
        'DE',
        'AD',
        'AO',
      ]);
      expect(countryOrder[AppLocale.vi]!.take(5), [
        'SA',
        'AF',
        'EG',
        'AL',
        'DZ',
      ]);
      // Not written in Korean, and not a bare copy of the English column.
      final hangul = RegExp('[가-힣]');
      for (final l in [AppLocale.ru, AppLocale.es, AppLocale.vi]) {
        final n = countryNames[l]!;
        expect(n.values.where(hangul.hasMatch), isEmpty, reason: l.code);
        final same = n.keys
            .where((c) => n[c] == countryNames[AppLocale.en]![c])
            .length;
        // (Vietnamese keeps many international spellings: 164 of 252.)
        expect(same, lessThan(l == AppLocale.vi ? 170 : 126), reason: l.code);
      }
      // Cyrillic letters in every Russian name.
      expect(
        countryNames[AppLocale.ru]!.values.where(
          (v) => !RegExp('[а-яА-ЯёЁ]').hasMatch(v),
        ),
        isEmpty,
      );
    });
  });

  // WxCredit.tsx: the list separator is the default ", " (only ko, ja and the
  // Chinese languages have their own).
  test('weather source lists join with a comma and a space', () {
    for (final l in [AppLocale.ru, AppLocale.es, AppLocale.vi]) {
      expect(wxSeparator(l), wxSeparator(AppLocale.en), reason: l.code);
    }
    expect(wxSeparator(AppLocale.en), ', ');
  });
}
