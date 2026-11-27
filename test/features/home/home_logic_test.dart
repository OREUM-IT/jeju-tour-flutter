import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/home/exchange/bank_exchange_panel.dart';
import 'package:jeju_tour_flutter/features/home/exchange/exchange_logic.dart';
import 'package:jeju_tour_flutter/features/home/home_logic.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';
import 'package:jeju_tour_flutter/models/exchange.dart';

import 'fixtures.dart';

CoursePlace _p(
  String id, {
  double lat = 33.4,
  double lon = 126.5,
  String zone = 'E',
  CourseCat cat = CourseCat.sea,
  int? popRank,
  bool auto = true,
  List<CourseBadge> badges = const [],
}) => CoursePlace(
  id: id,
  name: id,
  lat: lat,
  lon: lon,
  cat: cat,
  zone: zone,
  popRank: popRank,
  auto: auto,
  badges: badges,
);

void main() {
  final places = fixturePlaces().places;

  group('popular places (HomePage)', () {
    test('top 3 against the captured fixture', () {
      final top = popularPlaces(places, 'all');
      expect(top, hasLength(10));
      expect(top.take(3).map((p) => p.name), ['성산일출봉', '함덕해수욕장', '협재해수욕장']);
    });

    test('a zone refilters by rank and counts popular places per zone', () {
      final east = popularPlaces(places, 'E');
      expect(east.every((p) => p.zone == 'E'), isTrue);
      expect(east.take(3).map((p) => p.name), ['성산일출봉', '아쿠아플라넷 제주', '섭지코지']);
      final counts = popularZoneCounts(places);
      expect(counts['all'], 100);
      expect(counts['E'], 12);
      expect(counts['NE'], 16);
      expect(counts['SE'], 6);
    });
  });

  group('zone courses (ZONE_COURSES + nearestOrder)', () {
    test('east picks equal the web before nearestOrder', () {
      final picks = zoneCoursePicks(places, zoneCourses.first);
      expect(picks.map((p) => p.name), [
        '성산일출봉',
        '함덕해수욕장',
        '비자림',
        '섭지코지',
        '김녕해수욕장',
      ]);
      final built = buildZoneCourses(places);
      expect(built.map((c) => c.def.key), ['east', 'south', 'west', 'city']);
      final east = built.first.stops;
      expect(east.first.name, '성산일출봉', reason: 'the first stop stays fixed');
      expect(east.map((p) => p.name).toSet(), picks.map((p) => p.name).toSet());
    });

    test('score = popRank (200 when missing) − 20 per badge', () {
      expect(placeScore(_p('a', popRank: 5, badges: [CourseBadge.k100])), -15);
      expect(placeScore(_p('b')), 200);
    });

    test('a course with fewer than 3 stops is dropped', () {
      final few = [
        _p('a', zone: 'JC'),
        _p('b', zone: 'JC'),
        for (var i = 0; i < 4; i++) _p('e$i', zone: 'E', lon: 126.8 + i / 100),
      ];
      final built = buildZoneCourses(few);
      expect(built.map((c) => c.def.key), ['east']);
    });

    test('nearestOrder keeps the first stop and walks to the nearest', () {
      final a = _p('a', lon: 126.0);
      final far = _p('far', lon: 126.9);
      final near = _p('near', lon: 126.1);
      final mid = _p('mid', lon: 126.5);
      expect(nearestOrder([a, far, near, mid]).map((p) => p.id), [
        'a',
        'near',
        'mid',
        'far',
      ]);
      expect(nearestOrder([far, a]).map((p) => p.id), ['far', 'a']);
    });
  });

  group('city tours (matchStops)', () {
    test('야간코스 5/6 and 순환형 10/10 against the fixture', () {
      final night = matchStops(cityTours[0].stops, places);
      final loop = matchStops(cityTours[1].stops, places);
      expect('${night.length}/${cityTours[0].stops.length}', '5/6');
      expect('${loop.length}/${cityTours[1].stops.length}', '10/10');
    });

    test('normName strips spaces, brackets and dots', () {
      expect(normName('제주목 관아 (관덕정)'), '제주목관아관덕정');
      expect(normName('A·B.C-D_E'), 'abcde');
    });
  });

  group('exchange (ExchangeRates · ExchangeTrendChart)', () {
    test('nice ticks match the web scale()', () {
      // Expected values printed by the web function in Node.
      final s1 = niceScale([1324.3, 1322.6, 1324.3, 1330.1, 1346.6]);
      expect(s1.min, 1310);
      expect(s1.max, 1360);
      expect(s1.ticks, [1310, 1320, 1330, 1340, 1350, 1360]);
      final s2 = niceScale([190.5, 192.1, 191.3, 193.9]);
      expect(s2.ticks, [188, 190, 192, 194, 196]);
      final s3 = niceScale([8.4676, 8.4, 8.51]);
      expect(s3.step, closeTo(.05, 1e-12));
      expect(s3.ticks, [8.35, 8.4, 8.45, 8.5, 8.549999999999999]);
      final s4 = niceScale([0.0712, 0.0712]);
      expect(s4.min, closeTo(.06, 1e-12));
      expect(s4.ticks.length, 6);
      expect(s4.ticks.last, closeTo(.085, 1e-12));
    });

    test('converter defaults: locale currency, 100 or 100000 for IDR', () {
      expect(defaultCurrency[AppLocale.ko], 'USD');
      expect(defaultCurrency[AppLocale.ja], 'JPY');
      expect(defaultCurrency[AppLocale.id], 'IDR');
      expect(defaultAmount(AppLocale.ko), '100');
      expect(defaultAmount(AppLocale.id), '100000');
      expect(convert('100', 846.76, 100), closeTo(846.76, 1e-9));
      expect(convert('-1', 1300, 1).isNaN, isTrue);
      expect(invalidAmount('-1', double.nan), isTrue);
      expect(invalidAmount('', double.nan), isFalse);
      expect(invalidAmount('abc', double.nan), isTrue);
    });

    test('rate pick falls back to USD, then the first', () {
      final r = [
        const ExchangeRate('EUR', 1, 1400),
        const ExchangeRate('USD', 1, 1300),
      ];
      expect(pickRate(r, 'JPY', (x) => x.currency)!.currency, 'USD');
      expect(pickRate(r, 'EUR', (x) => x.currency)!.currency, 'EUR');
    });

    test('trend points come from the snapshot history window', () {
      final result = ExchangeRatesResult(fixtureData('exchange-rates.json'));
      final s = result.snapshot!;
      final month = trendPoints(s, 'USD', 30);
      final week = trendPoints(s, 'USD', 7);
      expect(month.length, greaterThan(week.length));
      expect(month.last.date, s.basisDate);
      expect(
        week.every((p) => dateMs(p.date) >= dateMs(s.basisDate) - 6 * dayMs),
        isTrue,
      );
    });

    test('KRW money formatting', () {
      expect(krwMoney(1346.6, AppLocale.ko), '₩1,346.6');
      expect(krwMoney(134660, AppLocale.ko, decimals: 0), '₩134,660');
      expect(krwMoney(1.5, AppLocale.ko, signed: true), '+₩1.5');
      expect(krwMoney(-1.5, AppLocale.ko, signed: true), '-₩1.5');
      expect(krwMoney(134660, AppLocale.id, decimals: 0), '₩134.660');
    });
  });

  test('고시 time follows the screen language like Intl (KST)', () {
    const iso = '2026-11-24T00:06:00Z';
    expect(postedKst(iso), '2026. 11. 24. 09:06');
    expect(postedKst(iso, AppLocale.en), '11/24/2026, 09:06');
    expect(postedKst(iso, AppLocale.ja), '2026/11/24 09:06');
    expect(postedKst(iso, AppLocale.yue), '24/11/2026 09:06');
    expect(postedKst(iso, AppLocale.th), '24/11/2569 09:06');
    expect(postedKst(iso, AppLocale.id), '24/11/2026, 09.06');
    expect(postedKst(iso, AppLocale.ms), '24/11/2026, 09:06');
  });
}
