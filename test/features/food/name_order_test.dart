// 이름순 on the food list follows the screen language's alphabet
// (FoodTourPage.tsx:169 `t(a.name).localeCompare(t(b.name), locale)`).
// Every expected order below is Node 22.23.5 output (ICU 78.3, CLDR 48):
// `[...names].sort(new Intl.Collator(tag).compare)` with tag vi-VN, ru-RU,
// es-ES, ko and th — the same order as `localeCompare(b, 'vi' | 'ru' | 'es' |
// 'ko' | 'th')`. The Russian, Korean and Thai names are taken from the
// bundled place dictionary, the Vietnamese ones from it and from common dish
// names; the reviews' examples are in. No two names of a list are equal for
// Node (on Thai screens 'กข' and 'ก-ข' are: see the last Thai test).
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/food/food_logic.dart';
import 'package:jeju_tour_flutter/i18n/locales.dart';

/// Intl.Collator('ru-RU'): Cyrillic before Latin, ё with е, digits first.
const _ru = [
  '«Волна»',
  '10 блюд',
  '2 моря',
  '3D-арт с оптическими иллюзиями',
  '9.81 Park Jeju',
  'абрикос',
  'Абрикос',
  'Арт-деревня Кольмэ',
  'Водопад Чхонджиён',
  'Галерея Хари',
  'Долина Андок',
  'Еда',
  'Ёж',
  'Ежевика',
  'Ёлка',
  'Ёлочный базар',
  'Ель',
  'Зал славы корейского бейсбола',
  'Икра',
  'Июнь',
  'Йогурт-бар',
  'Канынгэ',
  'Кафе «Волна»',
  'кафе у моря',
  'Кафе Namo Namo',
  'Ким Чэхун Косари Юккэджан',
  'Конный центр Тхамна',
  'Лавка удона',
  'Мемориальный зал Ким Мандок',
  'Мёнджин Чонбок',
  'Музеи / мемориальные залы',
  'Музей окаменелостей',
  'Олимпийский мемориальный зал',
  'Орым Мурёнъари',
  'Отель Санбансан',
  'Парк Пёльпитнури',
  'Парк тольхарубанов Пукчхон',
  'Пик Сувольбон',
  'Пляж золотого песка Хвасун',
  'Пляж Пхёсон Хэбичхи',
  'Порт Попхван',
  'Ппангыт',
  'Прогулочный теплоход у Санбансана',
  'Ресторан «Майонез»',
  'Ресторан Тхониль Гарден',
  'Рынок в переулке',
  'Смотровая площадка',
  'Сонсан Кодыно Ссампап',
  'Сябу-сябу',
  'Традиционный рынок',
  'Ттунбо Аджосси',
  'Улица Нувемару',
  'Хвангым Оджан',
  'Центр изучения природы и экологии',
  'Чеджу Халла Куксу',
  'Черная свинина',
  'Чёрная свинина',
  'Чеснок',
  'Чхэхунине Хэджангук',
  'Щи',
  'Эклер',
  'Этнографическая деревня Сонып',
  'Юг',
  'Яблоко',
  'Alpha',
  'Artcenic',
  'Club ES Jeju Resort',
  'Dynamic Maze',
  'Grand Josun Jeju',
  'hallasan',
  'Hallasan',
  'Hotel Fine Jeju',
  'Jeju Aerospace Hotel',
  'Jeju T-Park',
  'Lunafall',
  'One and Only',
  'Position Min',
  'Siso Kaimak, филиал в Эволе',
  'Starbucks Чеджу дендрарий Халла DT',
  'Starbucks Чеджу Ильдо DT',
  'Starbucks Чеджу Нохён',
  'Starbucks Чеджу Нохён DT',
  'The Grand Seomeorum',
  'Yudong Coffee',
  'Zeta',
];

/// Intl.Collator('vi-VN'): a ă â … d đ e ê … o ô ơ … u ư, tones as a
/// tie-break.
const _vi = [
  'An',
  'Áo dài',
  'Ăn vặt',
  'Ẩm thực',
  'Ân',
  'Baengnokdam',
  'Bãi biển',
  'Bãi biển Hamdeok',
  'Bãi biển Hyeopjae',
  'Bãi biển Jungmun Saekdal',
  'Bãi đỗ xe',
  'Banh',
  'Bánh',
  'Bánh cuốn',
  'Bánh mì',
  'Bánh xèo',
  'Bảo tàng',
  'Bảo tàng nghệ thuật',
  'Bun',
  'Bún bò Huế',
  'Bún chả',
  'Ca',
  'Cá kho',
  'Cả nhà',
  'Cà phê sữa đá',
  'Cảng Jeju',
  'Chả giò',
  'Cháo lòng',
  'Chè',
  'Chỗ ở',
  'Chợ Dongmun',
  'Chợ Seogwipo Maeil Olle',
  'Chợ truyền thống',
  'Com',
  'Côm',
  'Cơm tấm',
  'Da',
  'Dạ',
  'De',
  'Dê',
  'Dừa',
  'Đà Nẵng',
  'Đá Yongduam',
  'Đậu hũ',
  'Đồi núi lửa oreum',
  'Đường mòn',
  'Đường mòn Olle',
  'Em',
  'Eo',
  'Ê',
  'Êm',
  'Gỏi cuốn',
  'Gwaneumsa',
  'Hallasan',
  'Hủ tiếu',
  'Lẩu hải sản',
  'Mì Quảng',
  'Nem rán',
  'Nhà vệ sinh',
  'Nước mía',
  'Oc',
  'Ô mai',
  'Ốc',
  'Ơ kìa',
  'Ớt',
  'Pho',
  'Phố cổ',
  'Phở bò',
  'Phở gà',
  'Quán ăn',
  'Quán ăn ngon',
  'Quán Ăn Ngon',
  'Quán cà phê',
  'Rau muống',
  'Sân bay quốc tế Jeju',
  'Seongpanak',
  'Seongsan Ilchulbong',
  'Sữa chua',
  'Thác Cheonjeyeon',
  'Thác Cheonjiyeon',
  'Thác Jeongbang',
  'thịt bò',
  'Thịt heo đen Jeju',
  'Thịt lợn',
  'Tom',
  'Tôm hùm',
  'Trà đá',
  'Ủ',
  'Uống',
  'Ưu đãi',
  'Vịt quay',
  'Xôi',
  'Ý',
  'Yến sào',
  'Zeta',
];

/// Intl.Collator('es-ES'): ñ after n.
const _es = [
  'Agua',
  'Águila',
  'Cafe',
  'Café',
  'Cafés',
  'Cafetería',
  'El Niño',
  'El Ñu',
  'El Ogro',
  'Jamon',
  'Jamón',
  'Jamones',
  'nata',
  'Nino',
  'Ninos',
  'Niño',
  'Niños',
  'Nube',
  'Nuez',
  'Nzz',
  'Ñandú',
  'ñora',
  'Ñu',
  'Oca',
  'Último',
  'Uva',
  'Zumo',
];

/// Letter-level cases, each list in Node's order for its language.
const _letters = <AppLocale, List<List<String>>>{
  AppLocale.vi: [
    [
      'd',
      'D',
      'da',
      'dà',
      'dz',
      'đ',
      'Đ',
      'đa',
      'e',
      'E',
      'e a',
      'ea',
      'éa',
      'eb',
      'ê',
      'ề',
      'ể',
      'ễ',
      'ế',
      'ệ',
    ],
    [
      'a',
      'A',
      'à',
      'ả',
      'ã',
      'á',
      'Á',
      'ạ',
      'ab',
      'aB',
      'Ab',
      'àb',
      'áb',
      'ă',
      'ằ',
      'ẳ',
      'ẵ',
      'ắ',
      'ặ',
      'â',
      'ầ',
      'ẩ',
      'ẫ',
      'ấ',
      'ậ',
      'b',
    ],
    [
      'ma',
      'mà',
      'mả',
      'mã',
      'má',
      'mạ',
      'ma á',
      'mà a',
      'má a',
      'ma b',
      'ma-b',
      'mab',
    ],
    [
      'Pho',
      'Phò',
      'Phỏ',
      'Phõ',
      'Phó',
      'Phọ',
      'Pho bo',
      'Phô',
      'Phố',
      'Phô mai',
      'Phơ',
      'phở',
      'Phở',
      'PHỞ',
      'Phở bò',
      'Phở Bò',
    ],
    [
      'i',
      'ì',
      'ỉ',
      'ĩ',
      'í',
      'ị',
      'o',
      'ò',
      'ỏ',
      'õ',
      'ó',
      'ọ',
      'ô',
      'ồ',
      'ổ',
      'ỗ',
      'ố',
      'ộ',
      'ơ',
      'ờ',
      'ở',
      'ỡ',
      'ớ',
      'ợ',
      'u',
      'ù',
      'ủ',
      'ũ',
      'ú',
      'ụ',
      'ü',
      'ua',
      'üa',
      'ub',
      'ư',
      'ừ',
      'ử',
      'ữ',
      'ứ',
      'ự',
      'ưa',
      'v',
      'y',
      'ỳ',
      'ỷ',
      'ỹ',
      'ý',
      'ỵ',
    ],
  ],
  AppLocale.ru: [
    [
      'е',
      'ё',
      'ёж',
      'ел',
      'Ел',
      'ЕЛ',
      'ёл',
      'Ёл',
      'ёлка',
      'Ёлка',
      'ель',
      'Ель',
      'ем',
      'ж',
      'и',
      'иа',
      'ий',
      'ия',
      'й',
      'йа',
      'к',
    ],
    [
      '«а»',
      '10',
      '1а',
      '2',
      '9.81 Park',
      'а',
      'а б',
      'аб',
      'ая',
      'Ая',
      'АЯ',
      'б',
      'Б',
      'я',
      'Я',
      'яблоко',
      'Яблоко',
      'alpha',
      'Alpha',
      'b',
      'B',
    ],
    [
      'a',
      'ă',
      'â',
      'b',
      'd',
      'đ',
      'da',
      'đa',
      'dz',
      'e',
      'é',
      'è',
      'ê',
      'ë',
      'o',
      'ơ',
      'p',
    ],
  ],
  AppLocale.es: [
    [
      'e',
      'é',
      'ea',
      'éa',
      'eb',
      'n',
      'N',
      'na',
      'nz',
      'ñ',
      'Ñ',
      'ña',
      'ñz',
      'o',
      'u',
      'ú',
      'ü',
      'ua',
      'üa',
      'ub',
      'v',
    ],
  ],
};

/// Intl.Collator('ko'): Hangul before Latin, digits and punctuation first.
const _ko = [
  '(가)',
  '1.3km · 왕복 0.9시간 · 어승생악 정상(1,169m)',
  '1100고지습지',
  '9가',
  '가',
  '가 나',
  '가-나',
  '가가',
  '가게',
  '감귤박물관',
  '구엄돌염전',
  '나',
  '낭뜰에쉼팡',
  '더그랜드섬오름',
  '런닝맨 제주점',
  '문화유적지',
  '볼레낭개',
  '산지해장국',
  '섬도코지',
  '수상해양스포츠',
  '스타벅스 제주협재점',
  '아베베베이커리 제주',
  '에코그린리조트',
  '우동가게',
  '인피니티 갤러리',
  '제주 OK',
  '제주김창열미술관',
  '제주올레 03-B코스 온평 - 표선 올레',
  '제주항 제2부두',
  '제주OK',
  '천제연폭포',
  '탐방로',
  '플레이케이팝',
  '한라산',
  '해거름공원바다산책로',
  '황개',
  '힣',
  'A',
  'apple',
  'Apple',
  'OK승마장',
  'SOS박물관',
  'WE호텔 제주',
  'zoo',
  'Яма',
];

/// Intl.Collator('th'): Thai before Latin, a leading vowel under its
/// consonant, tone marks as tie-breaks, punctuation and spaces ignored.
const _th = [
  '10.1 กม. · 3-4 ชั่วโมง',
  '10 กม.',
  '๑๒ กม.',
  '15.7 กม. · 4-5 ชั่วโมง',
  '4.2 กม. · 1-2 ชั่วโมง · เกาะบริวาร',
  '9ก',
  'ก',
  'ก่ก',
  'กข',
  'ก-ค',
  'กง',
  'กา',
  'กาก',
  'กำ',
  'กิ',
  'เกาะ',
  'เกาะเชจู',
  'เกาะบียางโด',
  'เกาะ อูโด',
  'แก',
  'โกโก้',
  'ไก่ทอด',
  'ข',
  '(ข้าว)',
  'เข',
  'คา',
  'ค่า',
  'ค้า',
  'จุดชมวิวบ็อบจองอัก',
  'ตลาดนัด 5 วัน จุงมุน',
  'ตลาดนัดพื้นบ้าน 5 วัน เมืองเชจู',
  'ถนนเลียบชายฝั่งแอวอล',
  'ถนนวัฒนธรรมนัมวอน',
  'ถนนอีแซงจิน',
  'ถนนโอฮยอนดัน',
  'ทางโอลเลแฮบีชี',
  'ท่าเรือข้ามฟากไปเกาะอูโด',
  'ทาฮียอน – สวนธีมสมุนไพร',
  'ที่พักอื่นๆ',
  'นำ',
  'น้ำ',
  'พิพิธภัณฑ์เท็ดดี้แบร์ สาขาเชจู',
  'พิพิธภัณฑ์สัตว์ทะเลเชจู',
  'ฟาร์มท่องเที่ยว',
  'ร้านกาแฟ',
  'ร้านอาหารเฉพาะทาง',
  'ร้าน A',
  'ศาลเทพเจ้าแห่งภูเขา',
  'ศูนย์วิทยาศาสตร์อุตุนิยมวิทยาเชจู',
  'สถานที่ท่องเที่ยวไร้สิ่งกีดขวาง',
  'สวนกวีชิลซิมนี',
  'สวนชิงเกมุลและท่าเรือยงดัง',
  'สวนนิเวศคอลแม',
  'สวนนิเวศธรรมชาติเชจู',
  'สวนแห่งการคิด',
  'หมู่บ้านพื้นเมืองซองอึบ',
  'หอนิทรรศการซอบก',
  'หาดคึมนึง',
  'หาดโซกึมมัก',
  'หาดฮาโด',
  'หุบเขาดนแนโค',
  'ฮ',
  'ฮวังแก',
  'ฮัลลาซาน เส้นทางยองชิล',
  'เ',
  'apple',
  'Apple',
  'Gallery Hari',
  'Gallery Remicon',
  'Garam Dolsotbap',
  'Gasiabang Guksu',
  'Goguksu Airport Main Branch',
  'Running Man สาขาเชจู',
  'Separate payment',
  'zoo',
  'Яма',
];

/// [sorted] comes back from any shuffle, and every pair compares the way
/// its positions say (in both directions).
void _expectOrder(List<String> sorted, AppLocale locale) {
  for (var a = 0; a < sorted.length; a++) {
    for (var b = a + 1; b < sorted.length; b++) {
      final reason = '${locale.code}: "${sorted[a]}" before "${sorted[b]}"';
      expect(
        nameCompare(sorted[a], sorted[b], locale),
        lessThan(0),
        reason: reason,
      );
      expect(
        nameCompare(sorted[b], sorted[a], locale),
        greaterThan(0),
        reason: reason,
      );
    }
  }
  for (final seed in [1, 2, 3]) {
    final names = [...sorted]..shuffle(Random(seed));
    names.sort((a, b) => nameCompare(a, b, locale));
    expect(names, sorted, reason: '${locale.code} shuffle $seed');
  }
  expect(sorted.toSet().length, sorted.length);
}

void main() {
  test('Russian names sort as Intl.Collator("ru-RU") sorts them', () {
    expect(_ru.length, greaterThanOrEqualTo(60));
    _expectOrder(_ru, AppLocale.ru);
    // The review's examples.
    expect(nameCompare('Ель', 'Ёлка', AppLocale.ru), greaterThan(0));
    expect(nameCompare('Ёлка', 'Ёлочный базар', AppLocale.ru), lessThan(0));
    expect(nameCompare('Яблоко', 'Alpha', AppLocale.ru), lessThan(0));
    expect(nameCompare('9.81 Park Jeju', 'абрикос', AppLocale.ru), lessThan(0));
  });

  test('Vietnamese names sort as Intl.Collator("vi-VN") sorts them', () {
    expect(_vi.length, greaterThanOrEqualTo(60));
    _expectOrder(_vi, AppLocale.vi);
    // The review's examples: Ẩm thực | Bánh | Dừa | Đậu hũ | Eo | Ớt | Zeta.
    const review = ['Ẩm thực', 'Bánh', 'Dừa', 'Đậu hũ', 'Eo', 'Ớt', 'Zeta'];
    final names = [...review.reversed]
      ..sort((a, b) => nameCompare(a, b, AppLocale.vi));
    expect(names, review);
  });

  test('Spanish names sort as Intl.Collator("es-ES") sorts them', () {
    _expectOrder(_es, AppLocale.es);
  });

  test('Korean names sort as Intl.Collator("ko") sorts them', () {
    expect(_ko.length, greaterThanOrEqualTo(40));
    _expectOrder(_ko, AppLocale.ko);
    // The review's examples: Hangul before Latin, digits and punctuation
    // before both.
    expect(nameCompare('가게', 'Apple', AppLocale.ko), lessThan(0));
    expect(nameCompare('OK승마장', '가게', AppLocale.ko), greaterThan(0));
    expect(nameCompare('힣', 'A', AppLocale.ko), lessThan(0));
    final names = ['A', '가', '9가', '(가)']
      ..sort((a, b) => nameCompare(a, b, AppLocale.ko));
    expect(names, ['(가)', '9가', '가', 'A']);
  });

  test('Korean screens: what follows an open syllable is weighed against '
      'the final consonant of the closed one', () {
    // Node: [...].sort(new Intl.Collator('ko').compare). The browser compares
    // a syllable as its jamo: 카펫 is 카페 + ㅅ, and ㅅ (Hangul) comes before
    // A (Latin) on a Korean screen; a space, a digit and the next syllable
    // still come before the final consonant.
    _expectOrder([
      '카페',
      '카페 A',
      '카페1',
      '카페베네',
      '카펫',
      '카페A',
      '카페B',
    ], AppLocale.ko);
    _expectOrder(['가', '가 나', '가1', '가나', '각', '갂', '가A', '가z'], AppLocale.ko);
    // Node, kana after the open syllable: 제주도 | 제줏 | 제주DT점 | 제주あ.
    _expectOrder(['제주 DT', '제주도', '제줏', '제주DT점', '제주あ'], AppLocale.ko);
    // Only on Korean screens: elsewhere Latin comes before Hangul and the
    // syllable stays one letter (Node 'en' and 'ja': 카페A | 카펫).
    for (final l in [null, AppLocale.en, AppLocale.ja]) {
      expect(nameCompare('카페A', '카펫', l), lessThan(0), reason: '$l');
      expect(nameCompare('가z', '각', l), lessThan(0), reason: '$l');
    }
  });

  test('Korean screens: names in Hangul only keep the order of their '
      'syllables', () {
    // The final consonant's own weight lies behind every syllable, so two
    // names without another script compare as their code units do.
    final r = Random(20261208);
    String name() => String.fromCharCodes([
      for (var i = r.nextInt(4) + 1; i > 0; i--)
        // Few distinct syllables, so that long common prefixes occur.
        0xAC00 +
            (r.nextBool()
                ? r.nextInt(60)
                : 588 * r.nextInt(19) + r.nextInt(28)),
    ]);
    for (var n = 0; n < 20000; n++) {
      final a = name(), b = name();
      expect(
        nameCompare(a, b, AppLocale.ko).sign,
        a.compareTo(b).sign,
        reason: '"$a" against "$b"',
      );
    }
    // A mark, a digit and a lone jamo after an open syllable stay before the
    // closed one (Node 'ko' gives this order too).
    _expectOrder(['가-다', '가1', '가ㄱ', '가나', '각', '각ㄱ', '각가', '갂'], AppLocale.ko);
  });

  test('Thai names sort as Intl.Collator("th") sorts them', () {
    expect(_th.length, greaterThanOrEqualTo(60));
    _expectOrder(_th, AppLocale.th);
    // The review's examples: Thai before Latin; a leading vowel under its
    // consonant; a tone mark only breaks a tie.
    const review = ['กข', 'กา', 'เกาะ', 'แก', 'ข', 'Apple'];
    final names = [...review.reversed]
      ..sort((a, b) => nameCompare(a, b, AppLocale.th));
    expect(names, review);
    expect(nameCompare('ก่ก', 'กข', AppLocale.th), lessThan(0));
    expect(nameCompare('กา', 'Apple', AppLocale.th), lessThan(0));
    // Digits (Thai ones too) and symbols stay before the Thai letters.
    expect(nameCompare('9ก', 'ก', AppLocale.th), lessThan(0));
    expect(nameCompare('๙ก', 'ก', AppLocale.th), lessThan(0));
    expect(nameCompare('+ก', '9ก', AppLocale.th), lessThan(0));
    // A leading vowel with nothing to follow stays where it is written.
    expect(nameCompare('เ', 'ฮ', AppLocale.th), greaterThan(0));
    expect(nameCompare('เa', 'ฮ', AppLocale.th), greaterThan(0));
  });

  test('punctuation and spaces do not count on Thai screens, and only '
      'there', () {
    // Node: new Intl.Collator('th').compare('ก-ค', 'กข') is 1, and
    // ('เกาะ อูโด', 'เกาะเชจู') is 1: the mark and the space are skipped.
    expect(nameCompare('ก-ค', 'กข', AppLocale.th), greaterThan(0));
    expect(nameCompare('เกาะ อูโด', 'เกาะเชจู', AppLocale.th), greaterThan(0));
    expect(nameCompare('(ข้าว)', 'ข', AppLocale.th), greaterThan(0));
    // Node: 0 for each pair on Thai screens; the app keeps a total order
    // (code units decide), in both directions.
    for (final (a, b) in [
      ('ก-ข', 'กข'),
      ('ก ข', 'กข'),
      ('(ก)', 'ก'),
      ('ก', 'กๆ'),
      ('1', '๑'),
    ]) {
      expect(a.compareTo(b), lessThan(0));
      expect(nameCompare(a, b, AppLocale.th), lessThan(0), reason: '$a $b');
      expect(nameCompare(b, a, AppLocale.th), greaterThan(0), reason: '$a $b');
    }
    // Node: -1 with 'ko', 'en' and 'ja' (ignorePunctuation is false there).
    expect(nameCompare('가-다', '가나', AppLocale.ko), lessThan(0));
    expect(nameCompare('a-c', 'ab', AppLocale.en), lessThan(0));
    expect(nameCompare('あ-う', 'あい', AppLocale.ja), lessThan(0));
    expect(nameCompare('ก-ค', 'กข', AppLocale.en), lessThan(0));
    expect(nameCompare('ก-ค', 'กข'), lessThan(0));
  });

  for (final l in _letters.keys) {
    test('letters, tone marks and case in ${l.code}', () {
      for (final list in _letters[l]!) {
        _expectOrder(list, l);
      }
    });
  }

  test('the alphabet rules belong to their language only', () {
    // Without a language (and in English) Latin stays before Cyrillic and
    // đ · ă · ñ are accented d · a · n.
    for (final l in [null, AppLocale.en, AppLocale.ko]) {
      expect(nameCompare('Alpha', 'Яблоко', l), lessThan(0), reason: '$l');
      expect(nameCompare('đa', 'dz', l), lessThan(0), reason: '$l');
      expect(nameCompare('ăn', 'ao', l), lessThan(0), reason: '$l');
      expect(nameCompare('ña', 'nz', l), lessThan(0), reason: '$l');
    }
    // Hangul and Thai follow Latin unless the screen is Korean or Thai, and
    // a Thai leading vowel is an ordinary letter elsewhere.
    for (final l in [null, AppLocale.en, AppLocale.ja, AppLocale.th]) {
      expect(nameCompare('Apple', '가게', l), lessThan(0), reason: '$l');
    }
    for (final l in [null, AppLocale.en, AppLocale.ja, AppLocale.ko]) {
      expect(nameCompare('Apple', 'กา', l), lessThan(0), reason: '$l');
      expect(nameCompare('ข', 'เกาะ', l), lessThan(0), reason: '$l');
      expect(nameCompare('กข', 'ก่ก', l), lessThan(0), reason: '$l');
    }
    // Without a language the order is the one before the screen language
    // was passed: digits, Latin, then the other scripts by code unit.
    final plain = ['가게', 'กา', 'zoo', 'Яма', 'apple', '9가', 'เกาะ', '(가)']
      ..sort(nameCompare);
    expect(plain, ['(가)', '9가', 'apple', 'zoo', 'Яма', 'กา', 'เกาะ', '가게']);
    expect(nameCompare('Alpha', 'Яблоко', AppLocale.ru), greaterThan(0));
    expect(nameCompare('đa', 'dz', AppLocale.vi), greaterThan(0));
    expect(nameCompare('ăn', 'ao', AppLocale.vi), greaterThan(0));
    expect(nameCompare('ña', 'nz', AppLocale.es), greaterThan(0));
    // Node: new Intl.Collator('en-US') on the same names.
    final names = ['dz', 'đa', 'da', 'Zeta', 'ăn', 'ao', 'Ớt', 'Oz', 'Яблоко']
      ..sort((a, b) => nameCompare(a, b, AppLocale.en));
    expect(names, ['ăn', 'ao', 'da', 'đa', 'dz', 'Ớt', 'Oz', 'Zeta', 'Яблоко']);
  });
}
