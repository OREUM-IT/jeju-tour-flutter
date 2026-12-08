/// Pure 맛집 기행 rules (client/features/food/FoodTourPage.tsx · food-time.ts ·
/// course/hub-travel.ts). Dates and minutes are Jeju (KST) values.
library;

import '../../core/kst.dart';
import '../../i18n/locales.dart';
import '../../models/categories.dart';
import '../../models/course_place.dart';

// ── 메뉴 분류 ───────────────────────────────────────────────────────────

enum FoodMenu { all, market, pork, noodle, soup, sea, snack, cafe }

class FoodMenuDef {
  const FoodMenuDef(this.key, this.label, this.icon);
  final FoodMenu key;
  final String label;
  final String icon;
}

/// Chip order (MENUS).
const foodMenus = <FoodMenuDef>[
  FoodMenuDef(FoodMenu.all, '전체', ''),
  FoodMenuDef(FoodMenu.market, '시장·오일장', '🧺'),
  FoodMenuDef(FoodMenu.pork, '흑돼지·고기', '🥩'),
  FoodMenuDef(FoodMenu.noodle, '고기국수·면', '🍜'),
  FoodMenuDef(FoodMenu.soup, '해장국·국물', '🥘'),
  FoodMenuDef(FoodMenu.sea, '해산물·갈치', '🐟'),
  FoodMenuDef(FoodMenu.snack, '김밥·분식', '🍙'),
  FoodMenuDef(FoodMenu.cafe, '카페·베이커리', '☕'),
];

final Map<FoodMenu, FoodMenuDef> foodMenuOf = {
  for (final m in foodMenus) m.key: m,
};

final _marketExclude = RegExp('전시장|museum');
final _marketName = RegExp(r'(시장|직판장)$|오일장|5일장');
final _marketKind = RegExp('시장|marketplace');
final _pork = RegExp('흑돼지|돼지|돈사돈|돈이랑|별돈별|숙성도|돔베|뽈살|고기장|금돗|태백산|스테이크|가든');
final _noodle = RegExp('국수|국시|칼국수|우동|막국수|누들|냉면|면옥|라멘|소바');
final _soup = RegExp(r'해장국|몸국|육개장|국밥|뚝배기|순두부|죽$');
final _sea = RegExp(
  r'갈치|고등어|우럭|전복|해녀|횟집|회$|보말|성게|우니|옥돔|광어|아구|물항|수산|새우|어장|해조|바당|술상',
);
final _snack = RegExp('김밥|분식|스낵|찐빵|떡볶이|돈까스');

bool _has(RegExp re, CoursePlace p) =>
    re.hasMatch(p.name) || re.hasMatch(p.kind ?? '');

bool menuTest(FoodMenu m, CoursePlace p) => switch (m) {
  FoodMenu.all => false,
  FoodMenu.market =>
    p.cat == CourseCat.food &&
        !_marketExclude.hasMatch('${p.name} ${p.kind ?? ''}') &&
        (_marketName.hasMatch(p.name) || _marketKind.hasMatch(p.kind ?? '')),
  FoodMenu.pork => _has(_pork, p),
  FoodMenu.noodle => _has(_noodle, p),
  FoodMenu.soup => _has(_soup, p),
  FoodMenu.sea => _has(_sea, p),
  FoodMenu.snack => _has(_snack, p),
  FoodMenu.cafe => p.cat == CourseCat.cafe,
};

/// 판정 순서 — 카페는 업종(cat)으로 먼저, 분식 업종은 이름의 '해녀·새우'보다 먼저.
const menuOrder = [
  FoodMenu.cafe,
  FoodMenu.market,
  FoodMenu.pork,
  FoodMenu.noodle,
  FoodMenu.soup,
  FoodMenu.snack,
  FoodMenu.sea,
];

FoodMenu menuOfPlace(CoursePlace p) {
  for (final m in menuOrder) {
    if (menuTest(m, p)) return m;
  }
  return FoodMenu.all;
}

final _latinKind = RegExp('^[a-z]');

/// 분류 이름 — 메뉴로 못 가르면 카카오 업종(한식·일식…)으로.
String kindLabel(CoursePlace p) {
  final m = menuOfPlace(p);
  if (m != FoodMenu.all) return foodMenuOf[m]!.label;
  final k = p.kind;
  if (k != null && k.isNotEmpty && !_latinKind.hasMatch(k)) return k;
  return catOf[p.cat]!.label;
}

String menuIcon(CoursePlace p) {
  final i = foodMenuOf[menuOfPlace(p)]!.icon;
  return i.isNotEmpty ? i : catOf[p.cat]!.icon;
}

// ── 맛집 기행 코스 ──────────────────────────────────────────────────────

class FoodCourse {
  const FoodCourse({
    required this.key,
    required this.kind,
    required this.title,
    required this.desc,
    required this.when,
    required this.names,
    required this.tags,
  });
  final String key, kind, title, desc, when;
  final List<String> names, tags;
}

const foodCourses = <FoodCourse>[
  FoodCourse(
    key: 'old',
    kind: '제주시 원도심 · 반나절',
    title: '해장국으로 여는 원도심 먹방',
    tags: ['아침', '시장', '고기국수'],
    when: '06:30~14:00',
    desc: '새벽 해장국 한 그릇, 동문시장 골목 간식, 아라찐빵과 김만복김밥을 거쳐 점심은 고기국수로 마무리하는 반나절.',
    names: ['우진해장국', '동문재래시장', '아라찐빵', '제주김만복김밥 본점', '자매국수'],
  ),
  FoodCourse(
    key: 'east',
    kind: '구좌·성산 · 하루',
    title: '해녀의 바다, 동쪽 해산물 기행',
    tags: ['해녀', '전복', '물회'],
    when: '10:00~19:00',
    desc: '해녀촌 물회와 전복 요리, 해녀의집 한 그릇까지 — 해안도로를 따라 동쪽 바다 맛을 이어요.',
    names: ['해녀촌', '곰막식당', '명진전복', '소금바치순이네', '오조해녀의집', '가시아방국수'],
  ),
  FoodCourse(
    key: 'south',
    kind: '서귀포 · 하루',
    title: '올레시장 한 바퀴와 바닷가 횟집',
    tags: ['올레시장', '김밥', '회'],
    when: '09:00~20:00',
    desc: '오는정김밥으로 시작해 매일올레시장 먹거리와 고기국수, 갈칫국 한 그릇, 저녁은 횟집에서 마무리해요.',
    names: ['오는정김밥', '서귀포매일올레시장', '고씨네천지국수', '네거리식당', '쌍둥이횟집'],
  ),
  FoodCourse(
    key: 'jungmun',
    kind: '중문 · 하루',
    title: '갈치조림과 흑돼지, 중문 저녁',
    tags: ['갈치', '흑돼지', '돈가스'],
    when: '08:00~21:00',
    desc: '보말칼국수 점심, 순살 갈치조림, 줄 서는 돈가스와 숙성 흑돼지로 마무리하는 하루.',
    names: ['중문수두리보말칼국수', '제주오성 순살갈치조림', '연돈', '숙성도 중문점'],
  ),
  FoodCourse(
    key: 'west',
    kind: '한림·애월 · 하루',
    title: '서쪽 해안 국수와 노을 카페',
    tags: ['우동', '노을 카페', '고등어쌈밥'],
    when: '10:30~20:00',
    desc: '협재 바다 앞 우동과 한림 칼국수, 해 질 녘엔 애월 바다 카페, 저녁은 고등어쌈밥으로 마무리해요.',
    names: ['수우동', '한림칼국수', '해지개', '이춘옥원조고등어쌈밥 제주애월본점'],
  ),
];

class BuiltFoodCourse {
  const BuiltFoodCourse(this.def, this.stops);
  final FoodCourse def;
  final List<CoursePlace> stops;
}

/// Courses with the places found by exact name; fewer than 3 stops drop out.
List<BuiltFoodCourse> buildFoodCourses(Map<String, CoursePlace> byName) => [
  for (final c in foodCourses)
    if ([for (final n in c.names) ?byName[n]] case final stops
        when stops.length >= 3)
      BuiltFoodCourse(c, stops),
];

// ── 오일장 (course/hub-travel.ts · assets/data/hub-travel-data.json) ─────

/// A dated market from 제주데이터허브 (hub-travel-data.json markets).
class HubMarket {
  const HubMarket(this.name, this.days, {this.daily = false});
  final String name;
  final List<int> days;
  final bool daily;
}

/// hub-travel-data.json `markets` (name · days · daily) — kept in code so the
/// market-day rule is synchronous; the JSON asset carries the full records.
const hubMarkets = <HubMarket>[
  HubMarket('서귀포 매일올레시장', [], daily: true),
  HubMarket('서귀포향토 오일시장', [4, 9]),
  HubMarket('중문오일시장', [3, 8]),
  HubMarket('대정오일시장', [1, 6]),
  HubMarket('고성오일시장', [4, 9]),
  HubMarket('성산오일시장', [1, 6]),
  HubMarket('표선오일시장', [2, 7]),
  HubMarket('모슬포중앙시장', [], daily: true),
];

final _marketNorm = RegExp(r'[\s·()]');
String _norm(String name) => name.replaceAll(_marketNorm, '');
const _marketAlias = {'중문향토오일시장': '중문오일시장', '서귀포향토오일장': '서귀포향토오일시장'};

/// hub-travel.ts marketFor — exact names and explicit aliases only.
HubMarket? marketFor(
  String name, {
  String? nameKo,
  CourseCat cat = CourseCat.food,
}) {
  if (cat != CourseCat.food) return null;
  final n = _norm(nameKo ?? name);
  final want = _marketAlias[n] ?? n;
  for (final m in hubMarkets) {
    if (_norm(m.name) == want) return m;
  }
  return null;
}

int _daysInMonth(int y, int m) => DateTime.utc(y, m + 1, 0).day;

/// hub-travel.ts marketDay — the dated rule plus the official 대정 exception
/// (open on the 31st, closed on the following 1st, across years too). Null:
/// invalid date or the operation needs confirmation (성산).
bool? marketDay(HubMarket m, String iso) {
  final d = Kst.parseDate(iso);
  if (d == null) return null;
  if (m.name == '성산오일시장') return null;
  final day = d.day;
  if (m.name == '대정오일시장' &&
      day == 1 &&
      DateTime.utc(d.year, d.month, 0).day == 31) {
    return false;
  }
  return m.daily || m.days.any((n) => n % 10 == day % 10);
}

/// hub-travel.ts marketNotice.
({String text, String url})? marketNotice(String name) => switch (name) {
  '대정오일시장' => (
    text: '대정오일장은 31일에 열고, 그 다음 달 1일은 쉽니다.',
    url:
        'https://www.visitjeju.net/kr/detail/view?contentsid=CNTS_200000000012266',
  ),
  '성산오일시장' => (
    text: '성산오일시장은 운영 재확인이 필요해 장날 추천에서 제외했습니다.',
    url: 'https://jejudatahub.net/data/view/data/985',
  ),
  _ => null,
};

/// food-time.ts FIVE_DAY.
const fiveDay = <({String name, List<int> days})>[
  (name: '제주시 민속오일시장', days: [2, 7]),
  (name: '서귀포향토오일시장', days: [4, 9]),
  (name: '세화민속오일시장', days: [5, 0]),
  (name: '중문향토오일시장', days: [3, 8]),
  (name: '한림민속5일시장', days: [4, 9]),
  (name: '대정오일시장', days: [1, 6]),
  (name: '함덕오일시장', days: [1, 6]),
];

final Map<String, List<int>> _fiveDayByName = {
  for (final m in fiveDay) m.name: m.days,
};

/// 장날인지 — iso 는 제주 날짜 'YYYY-MM-DD'.
bool isMarketDate(String iso, List<int> days, String name) {
  final market = marketFor(name);
  final day = int.parse(iso.substring(8, 10));
  return market != null
      ? marketDay(market, iso) == true
      : day != 31 && days.contains(day % 10);
}

/// 제주 날짜 from 부터 며칠 뒤에 장이 서는지 (오늘이면 0).
int nextMarketDay(List<int> days, String from, String name) {
  for (var k = 0; k < 11; k++) {
    if (isMarketDate(Kst.addDays(from, k), days, name)) return k;
  }
  return 0;
}

/// 그 달에 장이 서는 날 — [2, 7] → '2·7·12·17·22·27'.
String marketDates(List<int> days, String date, String name) {
  final y = int.parse(date.substring(0, 4)),
      m = int.parse(date.substring(5, 7));
  final last = _daysInMonth(y, m);
  final ym = date.substring(0, 7);
  return [
    for (var d = 1; d <= last; d++)
      if (isMarketDate('$ym-${'$d'.padLeft(2, '0')}', days, name)) d,
  ].join('·');
}

// ── 지금 영업 중 ────────────────────────────────────────────────────────

const _wd = '일월화수목금토';
final _closedRe = RegExp(r'휴무[:\s]*([^|)/[]+)');
final _monthly = RegExp('째|매월|격주');
final _tokSplit = RegExp(r'[,\s(·]+');
final _wdTok = RegExp(r'^([일월화수목금토])(요일)?$');

/// '휴무 수요일' · '휴무 화,수요일' · '(휴무: 월,일요일)' → 요일 번호(0=일).
/// 달마다 다른 휴무('매월 둘째 화요일')는 판단하지 않는다.
Set<int> closedWeekdays(String hours) {
  final out = <int>{};
  for (final m in _closedRe.allMatches(hours)) {
    final g = m[1]!;
    if (_monthly.hasMatch(g)) continue;
    for (final tok in g.split(_tokSplit)) {
      final w = _wdTok.firstMatch(tok);
      if (w != null) out.add(_wd.indexOf(w[1]!));
    }
  }
  return out;
}

final _breakRe = RegExp(r'휴게[^|)\d]*(\d{1,2}):(\d{2})~(\d{1,2}):(\d{2})');

/// '휴게 15:00~17:00' · '휴게 월~토 13:00~14:30' → [시작, 끝] 분.
List<(int, int)> breakSpans(String hours) => [
  for (final m in _breakRe.allMatches(hours))
    (
      int.parse(m[1]!) * 60 + int.parse(m[2]!),
      int.parse(m[3]!) * 60 + int.parse(m[4]!),
    ),
];

/// 지금 영업 중인지 — 영업시간을 모르면 null. close > 1440 은 자정을 넘긴
/// 영업(17:00~01:00 → 1020~1500)이라 자정 뒤에는 전날 영업으로 본다. 오일장은
/// 장날이 아니면 닫힌 것으로 본다.
bool? openNow(CoursePlace p, KstNow at) {
  final open = p.open, close = p.close;
  if (open == null || close == null) return null;
  final marketDays = _fiveDayByName[p.name];
  if (marketDays != null && !isMarketDate(at.date, marketDays, p.name)) {
    return false;
  }
  var min = at.min;
  var wd = at.wd;
  if (min < open && close > 1440 && min + 1440 < close) {
    min += 1440;
    wd = (wd + 6) % 7;
  }
  if (min < open || min >= close) return false;
  final hours = p.hours;
  if (hours == null || hours.isEmpty) return true;
  if (closedWeekdays(hours).contains(wd)) return false;
  return !breakSpans(hours).any((s) => min % 1440 >= s.$1 && min % 1440 < s.$2);
}

/// 이름순 — FoodTourPage.tsx:169 `t(a.name).localeCompare(t(b.name), locale)`.
/// Dart has no ICU collation, so this approximates the browser's with the
/// three levels ICU compares in turn:
///
/// 1. Letters, ignoring case and accents. Spaces, punctuation and symbols
///    come before digits, digits before letters, Latin before the other
///    scripts.
/// 2. Accents, where the letters are equal (ICU's order: none · acute ·
///    grave · breve · circumflex · ring · diaeresis · tilde · cedilla …).
/// 3. Case, lower before upper. Last, code units, so the order is total.
///
/// [locale] (the screen language) adds what its alphabet needs:
/// - Vietnamese: ă â đ ê ô ơ ư are letters of their own, right after
///   a a d e o o u (a ă â b c d đ e ê … o ô ơ … u ư); the tone marks only
///   break ties, in the order huyền · hỏi · ngã · sắc · nặng.
/// - Russian: Cyrillic comes before Latin; ё sorts with е (a tie-break
///   only), й is the letter after и.
/// - Spanish: ñ is the letter after n.
/// - Korean: Hangul comes before Latin. A syllable with a final consonant
///   counts as the open syllable followed by that consonant, as in the
///   browser: a Latin letter or kana right after an open syllable sorts
///   after the same syllable closed (카페베네 · 카펫 · 카페A).
/// - Thai: Thai comes before Latin. A leading vowel (เ แ โ ใ ไ) sorts
///   behind the consonant that follows it (เกาะ under ก); the tone and
///   other marks above a letter only break ties; spaces and punctuation
///   are ignored altogether (Intl.Collator('th') has ignorePunctuation
///   on, and only it); Thai digits are the digits 0-9.
///
/// Checked against Node's Intl.Collator('vi-VN' · 'ru-RU' · 'es-ES' · 'ko' ·
/// 'th') on name samples (test/features/food/name_order_test.dart).
///
/// What still differs from the browser:
/// - The order *among* punctuation marks and symbols is by code unit, and
///   accented letters outside Latin-1 and Vietnamese are not folded.
/// - An emoji, and a symbol outside ASCII, Latin-1, general punctuation and
///   arrows (☆ ✏ 「 」, fullwidth punctuation such as ！ （), is placed like
///   a letter of a foreign script, by its code unit behind Latin: a name
///   that starts with one comes after the Latin names (and after the screen
///   language's own), where the browser lists it before the digits. A
///   fullwidth digit or letter (１ ａ) is placed there too, where the browser
///   files it with the plain digit or letter (１ between 1 and 2, ａ next to
///   a). The same on every screen.
/// - Japanese screens: hiragana and katakana sort by code unit (all hiragana
///   before all katakana), where the browser treats あ and ア, か and が as
///   the same letter and interleaves them; kanji sort by code unit, not in
///   the browser's JIS order.
/// - Chinese screens (简体 · 繁體 · 廣東話): hanzi sort by code unit, not by
///   pinyin or stroke count, and after Latin where the browser lists them
///   before it. On the 廣東話 screen the browser's own order is not fixed:
///   'yue' has no rules of its own there, so it follows the browser's
///   language.
/// - Korean screens: hanja sort by code unit after Latin (the browser lists
///   them among the Hangul names, by their reading), so hanja right after an
///   open syllable come after the same syllable closed (제줏 · 제주漢; the
///   browser: 제주漢 · 제줏), and so does an emoji, such a symbol or a
///   fullwidth digit there (각 · 가１; the browser: 가１ · 각). A lone jamo
///   (ㄱ) comes before every syllable (the browser: ㄱ · 가 … 깋 · ㄴ · 나).
/// - On every screen the scripts that are not the screen language's own
///   follow Latin by code unit (Cyrillic · Thai · kana · Han · Hangul); the
///   browser's order is Cyrillic · Thai · Hangul · kana · Han.
int nameCompare(String a, String b, [AppLocale? locale]) {
  final ka = _NameKey(a, locale), kb = _NameKey(b, locale);
  var c = _compareWeights(ka.primary, kb.primary);
  if (c == 0) c = _compareWeights(ka.secondary, kb.secondary);
  if (c == 0) c = _compareWeights(ka.tertiary, kb.tertiary);
  return c != 0 ? c : a.compareTo(b);
}

int _compareWeights(List<int> a, List<int> b) {
  final n = a.length < b.length ? a.length : b.length;
  for (var i = 0; i < n; i++) {
    if (a[i] != b[i]) return a[i] < b[i] ? -1 : 1;
  }
  return a.length.compareTo(b.length);
}

/// Lower-case accented Latin letters as base letter + marks (Unicode
/// canonical decomposition): the Latin-1 letters and the Vietnamese ones.
/// Marks: ` grave · ' acute · ^ circumflex · ~ tilde · ( breve · : diaeresis
/// · ? hook above · o ring · + horn · . dot below · , cedilla.
const _decompositions =
    'àa` áa\' âa^ ãa~ äa: åao çc, èe` ée\' êe^ '
    'ëe: ìi` íi\' îi^ ïi: ñn~ òo` óo\' ôo^ õo~ '
    'öo: ùu` úu\' ûu^ üu: ýy\' ÿy: ăa( ĩi~ ũu~ '
    'ơo+ ưu+ ạa. ảa? ấa^\' ầa^` ẩa^? ẫa^~ ậa.^ ắa(\' '
    'ằa(` ẳa(? ẵa(~ ặa.( ẹe. ẻe? ẽe~ ếe^\' ềe^` ểe^? '
    'ễe^~ ệe.^ ỉi? ịi. ọo. ỏo? ốo^\' ồo^` ổo^? ỗo^~ '
    'ộo.^ ớo+\' ờo+` ởo+? ỡo+~ ợo+. ụu. ủu? ứu+\' ừu+` '
    'ửu+? ữu+~ ựu+. ỳy` ỵy. ỷy? ỹy~';

const _markSigns = {
  '`': 0x300,
  "'": 0x301,
  '^': 0x302,
  '~': 0x303,
  '(': 0x306,
  ':': 0x308,
  '?': 0x309,
  'o': 0x30A,
  '+': 0x31B,
  '.': 0x323,
  ',': 0x327,
};

/// đ has no decomposition; ICU sorts it as d with this (secondary) stroke.
const _stroke = 0x335;

final Map<int, List<int>> _decomposed = {
  for (final e in _decompositions.split(' '))
    e.codeUnitAt(0): [
      e.codeUnitAt(1),
      for (var i = 2; i < e.length; i++) _markSigns[e[i]]!,
    ],
  0x111: const [0x64, _stroke], // đ
  0x451: const [0x435, 0x308], // ё = е + diaeresis
};

/// Accent order of the second level: ICU's default, and the Vietnamese one
/// (tones first: huyền · hỏi · ngã · sắc · nặng).
const _markRank = <int, int>{
  0x301: 1,
  0x300: 2,
  0x306: 3,
  0x302: 4,
  0x30A: 5,
  0x308: 6,
  0x303: 7,
  0x327: 8,
  _stroke: 9,
  0x309: 10,
  0x31B: 11,
  0x323: 12,
};
const _markRankVi = <int, int>{
  0x300: 1,
  0x309: 2,
  0x303: 3,
  0x301: 4,
  0x323: 5,
  0x306: 6,
  0x302: 7,
  0x30A: 8,
  0x308: 9,
  0x327: 10,
  0x31B: 11,
};

/// Marks that make a letter of its own: (base letter, mark) → its place
/// after the base letter.
const _viLetters = <(int, int), int>{
  (0x61, 0x306): 1, // ă
  (0x61, 0x302): 2, // â
  (0x64, _stroke): 1, // đ
  (0x65, 0x302): 1, // ê
  (0x6F, 0x302): 1, // ô
  (0x6F, 0x31B): 2, // ơ
  (0x75, 0x31B): 1, // ư
};
const _esLetters = <(int, int), int>{
  (0x6E, 0x303): 1, // ñ
};

/// Thai marks that only break ties (the second level), in ICU's order:
/// yamakkan · thanthakhat · maitaikhu · mai ek · mai tho · mai tri ·
/// mai chattawa. Nikhahit (U+0E4D) is a letter there, see [_thaiLetter].
const _thaiMarkRank = <int, int>{
  0x0E4E: 1,
  0x0E4C: 2,
  0x0E47: 3,
  0x0E48: 4,
  0x0E49: 5,
  0x0E4A: 6,
  0x0E4B: 7,
};

/// What Intl.Collator('th') skips at every level: spaces and punctuation
/// (not symbols: $ + < = > ^ ` | ~ keep their place before the digits), and
/// the Thai signs ฯ ๆ ๏ ๚ ๛.
bool _thaiIgnores(int c) {
  if (c < 0x80) {
    return _isPunctuation(c) &&
        !const {
          0x24,
          0x2B,
          0x3C,
          0x3D,
          0x3E,
          0x5E,
          0x60,
          0x7C,
          0x7E,
        }.contains(c);
  }
  if (c >= 0xA0 && c <= 0xBF) {
    // no-break space ¡ § « soft hyphen ¶ · » ¿
    return const {
      0xA0,
      0xA1,
      0xA7,
      0xAB,
      0xAD,
      0xB6,
      0xB7,
      0xBB,
      0xBF,
    }.contains(c);
  }
  if (c >= 0x2000 && c <= 0x206F) return c != 0x2044 && c != 0x2052;
  return c == 0x0E2F ||
      c == 0x0E46 ||
      c == 0x0E4F ||
      c == 0x0E5A ||
      c == 0x0E5B;
}

/// The place of a Thai letter at the first level: code-unit order, except
/// that nikhahit (ํ) comes between the consonants and the vowels (the slot
/// of the ignored ฯ), lakkhangyao (ๅ) is sara aa (า), and phinthu (ฺ) comes
/// after the last vowel (the slot ๅ left).
int _thaiLetter(int c) => switch (c) {
  0x0E4D => 0x0E2F,
  0x0E45 => 0x0E32,
  0x0E3A => 0x0E45,
  _ => c,
};

bool _isHangul(int c) =>
    (c >= 0xAC00 && c <= 0xD7A3) ||
    (c >= 0x1100 && c <= 0x11FF) ||
    (c >= 0x3131 && c <= 0x318E);

/// Spaces, punctuation and symbols (before digits in ICU).
bool _isPunctuation(int c) {
  if (c < 0x80) {
    return !(c >= 0x30 && c <= 0x39) &&
        !(c >= 0x41 && c <= 0x5A) &&
        !(c >= 0x61 && c <= 0x7A);
  }
  if (c >= 0xA0 && c <= 0xBF) {
    // ª º µ are letters, ² ³ ¹ ¼ ½ ¾ digits.
    return !const {
      0xAA,
      0xB2,
      0xB3,
      0xB5,
      0xB9,
      0xBA,
      0xBC,
      0xBD,
      0xBE,
    }.contains(c);
  }
  return (c >= 0x2000 && c <= 0x206F) || (c >= 0x2190 && c <= 0x21FF);
}

/// The three weight rows of one name.
class _NameKey {
  _NameKey(String s, AppLocale? locale) {
    final vi = locale == AppLocale.vi;
    final ru = locale == AppLocale.ru;
    final ko = locale == AppLocale.ko;
    final th = locale == AppLocale.th;
    final letters = vi
        ? _viLetters
        : locale == AppLocale.es
        ? _esLetters
        : const <(int, int), int>{};
    final ranks = vi ? _markRankVi : _markRank;
    final lower = s.toLowerCase();
    final sameLength = lower.length == s.length;
    var base = -1;
    void mark(int m) {
      final own = base < 0 ? null : letters[(base, m)];
      if (own != null) {
        primary[primary.length - 1] += own;
      } else {
        secondary.add(ranks[m] ?? 0x20 + (m & 0xFF));
      }
    }

    // The weights of the letter at [i] of [lower].
    void letter(int i) {
      final c = lower.codeUnitAt(i);
      final d = _decomposed[c];
      base = d == null ? c : d[0];
      var symbol = _isPunctuation(base);
      var third = sameLength && s.codeUnitAt(i) != c ? 1 : 0;
      if (th && base >= 0x0E01 && base <= 0x0E59) {
        if (base >= 0x0E50) {
          base = 0x30 + base - 0x0E50; // ๐-๙ are 0-9
        } else if (base == 0x0E3F) {
          symbol = true; // ฿, a currency sign
        } else {
          // ๅ after า, ำ after ํ + า (equal letters, told apart last).
          if (base == 0x0E45 || base == 0x0E33) third = 1;
          base = _thaiLetter(base);
        }
      }
      final group = symbol
          ? 0
          : base < 0x61
          ? 1 // digits
          : (ru && base >= 0x400 && base <= 0x52F) ||
                (ko && _isHangul(base)) ||
                (th && base >= 0x0E01 && base <= 0x0E4F)
          ? 2 // the screen language's own script before Latin
          : 3;
      // 한글 음절 (U+AC00–D7A3) with a final consonant, on Korean screens: the
      // browser compares it as its jamo, so what follows the open syllable
      // (카페 + A) is weighed against the final consonant (카펫). Two weights:
      // the open syllable, then the final consonant, which lies behind every
      // syllable (U+D7A5 and up, past the syllables of [_isHangul]) and so
      // keeps the code unit order among Hangul-only names.
      final batchim = ko && base >= 0xAC00 && base <= 0xD7A3
          ? (base - 0xAC00) % 28
          : 0;
      primary.add((group << 24) | ((base - batchim) << 2));
      secondary.add(0);
      tertiary.add(third);
      if (batchim != 0) {
        primary.add((2 << 24) | ((0xD7A4 + batchim) << 2));
        secondary.add(0);
        tertiary.add(0);
      }
      if (d != null) {
        for (var j = 1; j < d.length; j++) {
          mark(d[j]);
        }
      }
    }

    for (var i = 0; i < lower.length; i++) {
      final c = lower.codeUnitAt(i);
      if (c >= 0x300 && c <= 0x36F && base >= 0) {
        mark(c); // a combining mark typed after its letter
        continue;
      }
      if (th) {
        if (_thaiIgnores(c)) continue;
        final rank = _thaiMarkRank[c];
        if (rank != null) {
          secondary.add(rank);
          continue;
        }
        final next = i + 1 < lower.length ? lower.codeUnitAt(i + 1) : 0;
        // เ แ โ ใ ไ are written before the consonant they are read after.
        if (c >= 0x0E40 && c <= 0x0E44 && next >= 0x0E01 && next <= 0x0E2E) {
          letter(i + 1);
          letter(i);
          i++;
          continue;
        }
        // ํ + า typed as two signs is the letter ำ.
        if (c == 0x0E4D && next == 0x0E32) {
          base = 0x0E33;
          primary.add((2 << 24) | (base << 2));
          secondary.add(0);
          tertiary.add(0);
          i++;
          continue;
        }
      }
      letter(i);
    }
  }

  final primary = <int>[];
  final secondary = <int>[];
  final tertiary = <int>[];
}
