// intlShortWeekday — the browser's short weekday, which the web shows on the
// crowd forecast's「가장 한산한 날」line (client/features/course/crowd.tsx:
// toLocaleDateString(LOCALE_TAG[locale], { weekday: 'short' })). Expected
// values are Node 22.23.5 output (ICU 78.3, CLDR 48) for the app's twelve
// locale tags, Sunday first.
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/i18n/format.dart';
import 'package:jeju_tour_flutter/i18n/locales.dart';

const _node = <AppLocale, (String, List<String>)>{
  AppLocale.ko: ('ko-KR', ['일', '월', '화', '수', '목', '금', '토']),
  AppLocale.en: ('en-US', ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']),
  AppLocale.ja: ('ja-JP', ['日', '月', '火', '水', '木', '金', '土']),
  AppLocale.zh: ('zh-CN', ['周日', '周一', '周二', '周三', '周四', '周五', '周六']),
  AppLocale.zhTW: ('zh-TW', ['週日', '週一', '週二', '週三', '週四', '週五', '週六']),
  AppLocale.yue: ('zh-HK', ['週日', '週一', '週二', '週三', '週四', '週五', '週六']),
  AppLocale.th: (
    'th-TH',
    ['อาทิตย์', 'จันทร์', 'อังคาร', 'พุธ', 'พฤหัส', 'ศุกร์', 'เสาร์'],
  ),
  AppLocale.id: ('id-ID', ['Min', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab']),
  AppLocale.ms: ('ms-MY', ['Ahd', 'Isn', 'Sel', 'Rab', 'Kha', 'Jum', 'Sab']),
  AppLocale.ru: ('ru-RU', ['вс', 'пн', 'вт', 'ср', 'чт', 'пт', 'сб']),
  AppLocale.es: ('es-ES', ['dom', 'lun', 'mar', 'mié', 'jue', 'vie', 'sáb']),
  AppLocale.vi: (
    'vi-VN',
    ['CN', 'Thứ 2', 'Thứ 3', 'Thứ 4', 'Thứ 5', 'Thứ 6', 'Thứ 7'],
  ),
};

void main() {
  test('the table covers the twelve languages with their Intl tags', () {
    expect(_node.keys.toSet(), AppLocale.values.toSet());
    for (final l in AppLocale.values) {
      expect(l.tag, _node[l]!.$1, reason: l.code);
    }
  });

  for (final l in AppLocale.values) {
    test('short weekdays as Intl writes them in ${l.code}', () {
      expect([
        for (var wd = 0; wd < 7; wd++) intlShortWeekday(wd, l),
      ], _node[l]!.$2);
    });
  }

  test('only Cantonese, Thai and Vietnamese differ from the calendar table '
      '(format.ts WEEKDAYS)', () {
    final differ = {
      for (final l in AppLocale.values)
        if ([for (var wd = 0; wd < 7; wd++) intlShortWeekday(wd, l)].join() !=
            [for (var wd = 0; wd < 7; wd++) weekdayName(wd, l)].join())
          l,
    };
    expect(differ, {AppLocale.yue, AppLocale.th, AppLocale.vi});
    // The calendar keeps its own short forms.
    expect(weekdayName(1, AppLocale.vi), 'T2');
    expect(weekdayName(1, AppLocale.yue), '星期一');
    expect(weekdayName(1, AppLocale.th), 'จ.');
  });
}
