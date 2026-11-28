import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/core/kst.dart';
import 'package:jeju_tour_flutter/features/food/food_logic.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';

import '../home/fixtures.dart';

CoursePlace _food(
  String name, {
  String? kind,
  CourseCat cat = CourseCat.food,
  int? open,
  int? close,
  String? hours,
}) => CoursePlace(
  id: name,
  name: name,
  lat: 33.5,
  lon: 126.5,
  cat: cat,
  kind: kind,
  zone: 'JC',
  open: open,
  close: close,
  hours: hours,
);

KstNow _at(String date, String hhmm) =>
    KstNow(date, Kst.minutesOf(hhmm)!, Kst.weekdayOf(date));

void main() {
  group('menu classification (MENUS regex tests)', () {
    test('names and kinds pick the first menu in MENU_ORDER', () {
      expect(menuOfPlace(_food('제주 흑돼지 근고기')), FoodMenu.pork);
      expect(menuOfPlace(_food('자매국수')), FoodMenu.noodle);
      expect(menuOfPlace(_food('우진해장국')), FoodMenu.soup);
      expect(menuOfPlace(_food('쌍둥이횟집')), FoodMenu.sea);
      expect(menuOfPlace(_food('제주김만복김밥 본점')), FoodMenu.snack);
      expect(menuOfPlace(_food('동문재래시장')), FoodMenu.market);
      expect(menuOfPlace(_food('제주시 민속오일시장')), FoodMenu.market);
      expect(menuOfPlace(_food('카페 바다', cat: CourseCat.cafe)), FoodMenu.cafe);
      expect(menuOfPlace(_food('어딘가', kind: 'marketplace')), FoodMenu.market);
    });

    test('exclusions and order', () {
      // '전시장' is never a market; '시장점' (a branch inside a market) is not.
      expect(menuOfPlace(_food('제주 전시장')), FoodMenu.all);
      expect(menuOfPlace(_food('올레시장점 국수')), FoodMenu.noodle);
      // Snack (분식) wins over sea words like 새우.
      expect(menuOfPlace(_food('새우 분식')), FoodMenu.snack);
      // 카페 by category comes first, even with a noodle word.
      expect(menuOfPlace(_food('국수 카페', cat: CourseCat.cafe)), FoodMenu.cafe);
      expect(menuOfPlace(_food('호텔 죽집')), FoodMenu.all);
      // 해장국·국물 (죽$) is judged before 해산물 (전복).
      expect(menuOfPlace(_food('전복죽')), FoodMenu.soup);
      expect(menuOfPlace(_food('전복 요리')), FoodMenu.sea);
      expect(menuOfPlace(_food('호박죽')), FoodMenu.soup);
    });

    test('kind label falls back to the Kakao kind, then the category', () {
      expect(kindLabel(_food('어딘가', kind: '한식')), '한식');
      expect(kindLabel(_food('어딘가', kind: 'restaurant')), '맛집·시장');
      expect(kindLabel(_food('자매국수')), '고기국수·면');
    });
  });

  group('five-day markets (marketDay · 대정 rule)', () {
    final daejeong = marketFor('대정오일시장')!;

    test('대정 opens on the 31st and is closed on the following 1st', () {
      expect(marketDay(daejeong, '2026-12-31'), isTrue);
      expect(
        marketDay(daejeong, '2027-01-01'),
        isFalse,
        reason: 'after Dec 31',
      );
      expect(marketDay(daejeong, '2026-10-31'), isTrue);
      expect(marketDay(daejeong, '2026-11-01'), isFalse);
      // A 1st after a 30-day month is an ordinary market day.
      expect(
        marketDay(daejeong, '2026-12-01'),
        isTrue,
        reason: 'Nov has 30 days',
      );
      expect(marketDay(daejeong, '2026-12-06'), isTrue);
      expect(marketDay(daejeong, '2026-12-07'), isFalse);
      expect(isMarketDate('2027-01-01', const [1, 6], '대정오일시장'), isFalse);
    });

    test('markets without hub data: day % 10 and never the 31st', () {
      expect(isMarketDate('2026-12-02', const [2, 7], '제주시 민속오일시장'), isTrue);
      expect(isMarketDate('2026-12-27', const [2, 7], '제주시 민속오일시장'), isTrue);
      expect(isMarketDate('2026-12-31', const [1, 6], '함덕오일시장'), isFalse);
      expect(isMarketDate('2026-12-10', const [5, 0], '세화민속오일시장'), isTrue);
    });

    test('aliases, 성산 and invalid dates', () {
      expect(marketFor('중문향토오일시장')!.name, '중문오일시장');
      expect(marketFor('서귀포향토오일시장')!.name, '서귀포향토 오일시장');
      expect(marketFor('대정오일시장', cat: CourseCat.cafe), isNull);
      expect(marketDay(marketFor('성산오일시장')!, '2026-12-01'), isNull);
      expect(marketDay(daejeong, '2026-02-30'), isNull);
    });

    test('next market day and the month list', () {
      expect(nextMarketDay(const [2, 7], '2026-12-02', '제주시 민속오일시장'), 0);
      expect(nextMarketDay(const [2, 7], '2026-12-03', '제주시 민속오일시장'), 4);
      expect(
        marketDates(const [2, 7], '2026-12-15', '제주시 민속오일시장'),
        '2·7·12·17·22·27',
      );
      expect(
        marketDates(const [1, 6], '2027-01-15', '대정오일시장'),
        '6·11·16·21·26·31',
      );
    });
  });

  group('openNow', () {
    test('overnight close > 1440 counts as the previous day', () {
      final p = _food(
        '김녕오라이',
        open: 1020,
        close: 1500,
        hours: '매일 17:00~01:00',
      );
      expect(openNow(p, _at('2026-12-02', '18:00')), isTrue);
      expect(openNow(p, _at('2026-12-02', '00:30')), isTrue);
      expect(openNow(p, _at('2026-12-02', '01:00')), isFalse);
      expect(openNow(p, _at('2026-12-02', '16:59')), isFalse);
    });

    test('closed weekdays use the opening day, also after midnight', () {
      // 2026-12-02 is a Wednesday; 00:30 on Thursday belongs to Wednesday.
      final p = _food(
        'a',
        open: 1020,
        close: 1500,
        hours: '매일 17:00~01:00 | 휴무 수요일',
      );
      expect(openNow(p, _at('2026-12-02', '18:00')), isFalse);
      expect(openNow(p, _at('2026-12-03', '00:30')), isFalse);
      expect(openNow(p, _at('2026-12-03', '18:00')), isTrue);
    });

    test('break spans, unknown hours and monthly closures', () {
      final p = _food(
        'b',
        open: 600,
        close: 1260,
        hours: '매일 10:00~21:00 | 휴게 15:00~17:00',
      );
      expect(openNow(p, _at('2026-12-02', '15:30')), isFalse);
      expect(openNow(p, _at('2026-12-02', '17:00')), isTrue);
      expect(openNow(_food('c'), _at('2026-12-02', '12:00')), isNull);
      expect(closedWeekdays('휴무 매월 둘째 화요일'), isEmpty);
      expect(closedWeekdays('(휴무: 월,일요일)'), {1, 0});
      expect(breakSpans('휴게 월~토 13:00~14:30'), [(780, 870)]);
    });

    test('a five-day market is closed on non-market days', () {
      final m = _food('제주시 민속오일시장', open: 480, close: 1080);
      expect(openNow(m, _at('2026-12-02', '10:00')), isTrue);
      expect(openNow(m, _at('2026-12-03', '10:00')), isFalse);
    });
  });

  test('food courses against the fixture (≥ 3 stops each)', () {
    final byName = <String, CoursePlace>{};
    for (final p in fixturePlaces().places) {
      if (p.cat == CourseCat.food || p.cat == CourseCat.cafe) {
        byName[p.name] = p;
      }
    }
    final built = buildFoodCourses(byName);
    expect(built, isNotEmpty);
    expect(built.every((c) => c.stops.length >= 3), isTrue);
    expect(built.first.def.key, 'old');
    expect(built.first.stops.first.name, '우진해장국');
  });

  test('이름순 ignores case and Latin accents, then code units', () {
    final names = ['banana', 'Éclair', 'apple', 'Cherry'];
    names.sort(nameCompare);
    expect(names, ['apple', 'banana', 'Cherry', 'Éclair']);
    expect(nameCompare('가', '나'), lessThan(0));
  });
}
