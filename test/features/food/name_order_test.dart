// 이름순 on the food list follows the screen language's alphabet
// (FoodTourPage.tsx:169 `t(a.name).localeCompare(t(b.name), locale)`).
// Every expected order below is Node 22.23.5 output (ICU 78.3, CLDR 48):
// `[...names].sort(new Intl.Collator(tag).compare)` with tag vi-VN, ru-RU and
// es-ES — the same order as `localeCompare(b, 'vi' | 'ru' | 'es')`. The
// Russian names are taken from the bundled place dictionary, the Vietnamese
// ones from it and from common dish names; the review's examples are in.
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
