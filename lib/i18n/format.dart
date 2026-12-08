/// Time, date and amount labels in the screen language (client/lib/format.ts,
/// course/schedule.ts dateLabel/durLabel, weather/local-weather.ts stampLabel,
/// rules/format.ts won/m2). Every date is a Jeju (KST) calendar date — the
/// weekday comes from the ISO date itself, never from the device time zone.
library;

import '../core/kst.dart';
import 'home_currency.dart' show icuDecimal;
import 'locales.dart';
import 'tr.dart';

AppLocale _l(AppLocale? l) => l ?? currentLocale();

/// Duration — ko 1시간 30분 · en 1h 30m · ja 1時間30分 · zh 1小时30分 ·
/// zh-TW 1小時30分 · yue 1小時30分鐘 · th 1 ชม. 30 นาที · id 1 jam 30 mnt ·
/// ms 1 jam 30 min · ru 1 ч 30 мин · es 1 h 30 min · vi 1 giờ 30 phút
/// (format.ts minToHM).
String minToHM(int m, [AppLocale? locale]) {
  final h = m ~/ 60, r = m % 60;
  return switch (_l(locale)) {
    AppLocale.en => m < 60 ? '${m}m' : '${h}h${r != 0 ? ' ${r}m' : ''}',
    AppLocale.ja => m < 60 ? '$m分' : '$h時間${r != 0 ? '$r分' : ''}',
    AppLocale.zh => m < 60 ? '$m分' : '$h小时${r != 0 ? '$r分' : ''}',
    AppLocale.zhTW => m < 60 ? '$m分' : '$h小時${r != 0 ? '$r分' : ''}',
    AppLocale.yue => m < 60 ? '$m分鐘' : '$h小時${r != 0 ? '$r分鐘' : ''}',
    AppLocale.th => m < 60 ? '$m นาที' : '$h ชม.${r != 0 ? ' $r นาที' : ''}',
    AppLocale.id => m < 60 ? '$m mnt' : '$h jam${r != 0 ? ' $r mnt' : ''}',
    AppLocale.ms => m < 60 ? '$m min' : '$h jam${r != 0 ? ' $r min' : ''}',
    AppLocale.ru => m < 60 ? '$m мин' : '$h ч${r != 0 ? ' $r мин' : ''}',
    AppLocale.es => m < 60 ? '$m min' : '$h h${r != 0 ? ' $r min' : ''}',
    AppLocale.vi => m < 60 ? '$m phút' : '$h giờ${r != 0 ? ' $r phút' : ''}',
    AppLocale.ko => m < 60 ? '$m분' : '$h시간${r != 0 ? ' $r분' : ''}',
  };
}

/// Stay/leg duration (schedule.ts durLabel) — like [minToHM] but 0 or less
/// reads「0분」.
String durLabel(int m, [AppLocale? locale]) {
  final l = _l(locale);
  if (m <= 0) {
    return switch (l) {
      AppLocale.en => '0m',
      AppLocale.ja || AppLocale.zh || AppLocale.zhTW => '0分',
      AppLocale.yue => '0分鐘',
      AppLocale.th => '0 นาที',
      AppLocale.id => '0 mnt',
      AppLocale.ms || AppLocale.es => '0 min',
      AppLocale.ru => '0 мин',
      AppLocale.vi => '0 phút',
      AppLocale.ko => '0분',
    };
  }
  return minToHM(m, l);
}

/// fmtMin — '-' for null.
String fmtMin(int? m, [AppLocale? locale]) =>
    m == null ? '-' : minToHM(m, locale);

/// 'HH:MM' → minutes (format.ts hmToMin; missing minutes count as 0).
int hmToMin(String? s) {
  final parts = (s ?? '').split(':');
  final h = int.tryParse(parts[0]) ?? 0;
  final m = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
  return h * 60 + m;
}

/// Minutes → 'HH:MM', wrapping around midnight (format.ts minToHMs).
String minToHMs(int m) {
  final h = ((m % 1440) + 1440) % 1440 ~/ 60;
  final mm = ((m % 60) + 60) % 60;
  return '${h.toString().padLeft(2, '0')}:${mm.toString().padLeft(2, '0')}';
}

const idWeekdays = ['Min', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab'];
const msWeekdays = ['Ahd', 'Isn', 'Sel', 'Rab', 'Kha', 'Jum', 'Sab'];
const idMonths = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', //
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];
const msMonths = [
  'Jan', 'Feb', 'Mac', 'Apr', 'Mei', 'Jun', //
  'Jul', 'Ogo', 'Sep', 'Okt', 'Nov', 'Dis',
];

/// format.ts RU_WEEKDAYS · ES_WEEKDAYS · VI_WEEKDAYS (Sunday first).
const ruWeekdays = ['вс', 'пн', 'вт', 'ср', 'чт', 'пт', 'сб'];
const esWeekdays = ['dom', 'lun', 'mar', 'mié', 'jue', 'vie', 'sáb'];
const viWeekdays = ['CN', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7'];

/// RU_MONTHS — the genitive short form that follows a day (16 ноя).
const ruMonths = [
  'янв', 'фев', 'мар', 'апр', 'мая', 'июн', //
  'июл', 'авг', 'сен', 'окт', 'ноя', 'дек',
];
const esMonths = [
  'ene', 'feb', 'mar', 'abr', 'may', 'jun', //
  'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
];
const _enWeekdays = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
const _enMonths = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
const _zhWeekdays = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];
const _twWeekdays = ['週日', '週一', '週二', '週三', '週四', '週五', '週六'];
const _hkWeekdays = ['星期日', '星期一', '星期二', '星期三', '星期四', '星期五', '星期六'];
const _thWeekdays = ['อา.', 'จ.', 'อ.', 'พ.', 'พฤ.', 'ศ.', 'ส.'];
const _thMonths = [
  'ม.ค.', 'ก.พ.', 'มี.ค.', 'เม.ย.', 'พ.ค.', 'มิ.ย.', //
  'ก.ค.', 'ส.ค.', 'ก.ย.', 'ต.ค.', 'พ.ย.', 'ธ.ค.',
];

/// Short weekday for weekday index [wd] (0 = Sunday).
String weekdayName(int wd, [AppLocale? locale]) => switch (_l(locale)) {
  AppLocale.en => _enWeekdays[wd],
  AppLocale.ja => '日月火水木金土'[wd],
  AppLocale.zh => _zhWeekdays[wd],
  AppLocale.zhTW => _twWeekdays[wd],
  AppLocale.yue => _hkWeekdays[wd],
  AppLocale.th => _thWeekdays[wd],
  AppLocale.id => idWeekdays[wd],
  AppLocale.ms => msWeekdays[wd],
  AppLocale.ru => ruWeekdays[wd],
  AppLocale.es => esWeekdays[wd],
  AppLocale.vi => viWeekdays[wd],
  AppLocale.ko => '일월화수목금토'[wd],
};

const _thIntlWeekdays = [
  'อาทิตย์', 'จันทร์', 'อังคาร', 'พุธ', 'พฤหัส', 'ศุกร์', 'เสาร์', //
];

/// The browser's own short weekday for weekday index [wd] (0 = Sunday):
/// `toLocaleDateString(LOCALE_TAG[locale], { weekday: 'short' })`, values of
/// Node 22 (ICU 78, CLDR 48). The web uses it in one place, the crowd
/// forecast's「가장 한산한 날」line (features/course/crowd.tsx); everything else
/// takes format.ts's own table ([weekdayName]). Three languages differ from
/// that table: Cantonese 週一 (not 星期一), Thai จันทร์ (not จ.) and Vietnamese
/// Thứ 2 (not T2).
String intlShortWeekday(int wd, [AppLocale? locale]) => switch (_l(locale)) {
  AppLocale.yue => _twWeekdays[wd],
  AppLocale.th => _thIntlWeekdays[wd],
  AppLocale.vi => wd == 0 ? 'CN' : 'Thứ ${wd + 1}',
  final l => weekdayName(wd, l),
};

/// Short weekday of an ISO date (format.ts weekday).
String weekday(String iso, [AppLocale? locale]) =>
    weekdayName(Kst.weekdayOf(iso), locale);

/// Date label — ko 11월 16일(월) · en Nov 16 (Mon) · ja 11月16日(月) ·
/// zh 11月16日(周一) · zh-TW 11月16日(週一) · yue 11月16日(星期一) ·
/// th 16 พ.ย. (จ.) · id 16 Nov (Sen) · ms 16 Nov (Isn) · ru 16 ноя (пн) ·
/// es 16 nov (lun) · vi T2, 16/11 (schedule.ts dateLabel).
String dateLabel(String iso, [AppLocale? locale]) {
  final p = iso.split('-');
  final m = int.tryParse(p.length > 1 ? p[1] : '') ?? 1;
  final d = int.tryParse(p.length > 2 ? p[2] : '') ?? 1;
  final l = _l(locale);
  final w = weekdayName(Kst.weekdayOf(iso), l);
  return switch (l) {
    AppLocale.en => '${_enMonths[m - 1]} $d ($w)',
    AppLocale.ja ||
    AppLocale.zh ||
    AppLocale.zhTW ||
    AppLocale.yue => '$m月$d日($w)',
    AppLocale.th => '$d ${_thMonths[m - 1]} ($w)',
    AppLocale.id => '$d ${idMonths[m - 1]} ($w)',
    AppLocale.ms => '$d ${msMonths[m - 1]} ($w)',
    AppLocale.ru => '$d ${ruMonths[m - 1]} ($w)',
    AppLocale.es => '$d ${esMonths[m - 1]} ($w)',
    AppLocale.vi => '$w, $d/$m',
    AppLocale.ko => '$m월 $d일($w)',
  };
}

/// n박 m일 through the '{n}박 {m}일' key.
String nightsLabel(num nights, [AppLocale? locale]) =>
    tr(_l(locale), '{n}박 {m}일', {'n': nights, 'm': nights + 1});

/// Tomorrow in Jeju, 'YYYY-MM-DD'.
String tomorrow([DateTime? now]) => Kst.addDays(Kst.today(now), 1);

/// Day-first locales (03/04 is 3 April) — local-weather.ts DAY_FIRST.
bool dayFirst(AppLocale l) => const {
  AppLocale.id,
  AppLocale.ms,
  AppLocale.ru,
  AppLocale.es,
  AppLocale.vi,
}.contains(l);

final _kmaStamp = RegExp(r'^\d{12}$');

/// KMA time (yyyyMMddHHmm) →「11/17 12:00」(day-first languages「17/11 12:00」,
/// Russian with a dot「17.11 12:00」); '–' when unreadable.
String stampLabel(String? stamp, [AppLocale? locale]) {
  if (stamp == null || !_kmaStamp.hasMatch(stamp)) return '–';
  final mm = stamp.substring(4, 6), dd = stamp.substring(6, 8);
  final l = _l(locale);
  final date = dayFirst(l)
      ? '$dd${l == AppLocale.ru ? '.' : '/'}$mm'
      : '$mm/$dd';
  return '$date ${stamp.substring(8, 10)}:${stamp.substring(10, 12)}';
}

/// en-US grouping of an integer (`toLocaleString('en-US')`).
String groupThousands(num n) {
  final neg = n < 0;
  final s = n.abs().round().toString();
  final b = StringBuffer(neg ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '$b';
}

/// Amount (rules/format.ts won) — Korean in 만원 when exact, else 원; other
/// languages ₩ and digits (no 만/원 left untranslated).
String won(int amount, {required bool korean}) {
  if (korean) {
    return amount >= 10000 && amount % 10000 == 0
        ? '${groupThousands(amount ~/ 10000)}만원'
        : '${groupThousands(amount)}원';
  }
  return '₩${groupThousands(amount)}';
}

/// Area — 1069157 →「1,069,157㎡」.
String m2(num n) => '${n < 0 ? '-' : ''}${icuDecimal(n.abs().toDouble(), 3)}㎡';
