import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/data/static/origins.dart';
import 'package:jeju_tour_flutter/features/course/engine/course_leg.dart';
import 'package:jeju_tour_flutter/features/course/engine/schedule.dart';
import 'package:jeju_tour_flutter/features/course/engine/transport_selection.dart';
import 'package:jeju_tour_flutter/features/course/engine/crowd_order.dart';
import 'package:jeju_tour_flutter/features/course/engine/road_display.dart';
import 'package:jeju_tour_flutter/models/course_draft.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';
import 'package:jeju_tour_flutter/models/crowd.dart';
import 'package:jeju_tour_flutter/models/transport.dart';

import 'fixtures.dart';

const today = '2026-11-27';
final now = DateTime.parse('2026-11-27T01:00:00Z'); // 10:00 KST

Schedule build(CourseDraft d, List<CoursePlace> places, [LegLookup? legs]) =>
    buildSchedule(d, places, legs ?? noLegs, today, now: now);

void main() {
  group('localLeg (schedule.ts reference vectors)', () {
    const a = LatLon(33.5104, 126.4914);
    // [target, mode, km, min, walk] — computed by the web formula.
    final cases = <(LatLon, LocalMode, double, int, bool)>[
      (const LatLon(33.5106, 126.4915), LocalMode.driving, 0, 0, true),
      (const LatLon(33.513, 126.495), LocalMode.driving, 0.6, 9, false),
      (const LatLon(33.513, 126.495), LocalMode.transit, 0.4, 6, true),
      (const LatLon(33.513, 126.495), LocalMode.own, 0.6, 8, false),
      (const LatLon(33.5, 126.52), LocalMode.driving, 3.9, 14, false),
      (const LatLon(33.5, 126.52), LocalMode.transit, 3.9, 32, false),
      (const LatLon(33.5, 126.52), LocalMode.own, 3.9, 12, false),
      (const LatLon(33.45, 126.56), LocalMode.driving, 12.5, 28, false),
      (const LatLon(33.45, 126.56), LocalMode.transit, 12.5, 48, false),
      (const LatLon(33.45, 126.56), LocalMode.own, 12.5, 25, false),
      (const LatLon(33.25, 126.41), LocalMode.driving, 40.4, 74, false),
      (const LatLon(33.25, 126.41), LocalMode.transit, 40.4, 123, false),
      (const LatLon(33.25, 126.41), LocalMode.own, 40.4, 69, false),
      (const LatLon(33.46, 126.94), LocalMode.driving, 56.7, 64, false),
      (const LatLon(33.46, 126.94), LocalMode.transit, 56.7, 166, false),
      (const LatLon(33.46, 126.94), LocalMode.own, 56.7, 62, false),
    ];
    for (final (b, mode, km, min, walk) in cases) {
      test('${b.lat},${b.lon} ${mode.name}', () {
        final l = localLeg(a, b, mode);
        expect(l.km, km);
        expect(l.min, min);
        expect(l.mode == LegMode.walk, walk);
        expect(l.road, isFalse);
      });
    }

    test('road leg: rent +5, transit 15 + 1.6×, own +3', () {
      const road = CourseLeg(km: 12.3, min: 17.4);
      const b = LatLon(33.45, 126.56);
      expect(localLeg(a, b, LocalMode.driving, road).min, 22);
      expect(localLeg(a, b, LocalMode.transit, road).min, 43);
      expect(localLeg(a, b, LocalMode.own, road).min, 20);
      expect(localLeg(a, b, LocalMode.own, road).km, 12.3);
      expect(localLeg(a, b, LocalMode.own, road).road, isTrue);
    });
  });

  group('legDepart', () {
    test('future day → 10-minute KST stamp; today / past → null', () {
      expect(legDepart('2026-11-28', 9 * 60 + 47, today, now), '202611280950');
      expect(legDepart('2026-11-27', 600, today, now), isNull);
      expect(legDepart('2026-11-30', 23 * 60 + 58, today, now), '202612010000');
      expect(legDepart('2026-11-20', 600, today, now), isNull);
    });
  });

  group('tripDates', () {
    test('defaults to today; 14-day cap', () {
      expect(tripDates(CourseDraft.empty, today), [today]);
      final d = CourseDraft.empty.copyWith(
        startDate: '2026-12-01',
        endDate: '2027-01-30',
      );
      final dates = tripDates(d, today);
      expect(dates.length, maxDays);
      expect(dates.first, '2026-12-01');
      expect(dates.last, '2026-12-14');
    });
  });

  group('chains', () {
    test('inbound ready (GMP air, rent) = depTime + 65 + 25 + 35', () {
      final d = CourseDraft.empty.copyWith(depTime: '08:00');
      final c = inboundChain(d, today)!;
      expect(c.depart, 8 * 60);
      expect(c.arrive, 8 * 60 + 65);
      expect(c.ready, 8 * 60 + 65 + 25 + 35);
      expect(c.hub.key, 'airport');
      expect(c.steps, hasLength(2));
      expect(c.steps[0].note, '출발 · 항공 탑승');
      expect(c.steps[1].note, '항공 1시간 5분 후 도착 · 하기·수하물 25분 · 렌터카 인수 35분');
    });

    test('transit pickup 15; ship prep 20; car ferry +30 and 15', () {
      final transit = CourseDraft.empty.copyWith(local: LocalMode.transit);
      expect(inboundChain(transit, today)!.ready, 480 + 65 + 25 + 15);
      final ship = CourseDraft.empty.copyWith(
        wide: WideMode.ship,
        origin: 'wando',
      );
      expect(inboundChain(ship, today)!.ready, 480 + 150 + 20 + 35);
      final ferry = CourseDraft.empty.copyWith(
        wide: WideMode.own,
        origin: 'wando',
        local: LocalMode.own,
      );
      final f = inboundChain(ferry, today)!;
      expect(f.arrive, 480 + 180);
      expect(f.ready, 480 + 180 + 20 + 15);
      expect(f.steps[0].note, '출발 · 카페리 승선(차량 선적 30분 포함)');
    });

    test('international: local departure time + immigration 60', () {
      final d = CourseDraft.empty.copyWith(origin: 'PVG', depTime: '09:00');
      final c = inboundChain(d, today)!;
      // Shanghai is UTC+8 → KST = local + 60.
      expect(c.depart, 600);
      expect(c.steps[0].localAt, 540);
      expect(c.arrive, 600 + 90);
      expect(c.ready, 690 + 60 + 35);
      final out = outboundChain(d, today)!;
      expect(out.buffer, 120);
    });

    test('residents have no chains', () {
      final d = CourseDraft.empty.copyWith(
        wide: WideMode.own,
        resident: true,
        local: LocalMode.own,
      );
      expect(inboundChain(d, today), isNull);
      expect(outboundChain(d, today), isNull);
    });

    test('outbound buffers', () {
      expect(outboundChain(CourseDraft.empty, today)!.buffer, 60);
      expect(
        outboundChain(
          CourseDraft.empty.copyWith(local: LocalMode.transit),
          today,
        )!.buffer,
        40,
      );
      expect(
        outboundChain(
          CourseDraft.empty.copyWith(
            wide: WideMode.own,
            origin: 'wando',
            local: LocalMode.own,
          ),
          today,
        )!.buffer,
        45,
      );
    });

    test('applied inbound flight: arrival from the lookup', () {
      const x = AppliedTransport(
        mode: 'air',
        direction: TransportDirection.inbound,
        date: today,
        origin: 'GMP',
        time: '10:30',
        name: 'KE1201',
        checkedAt: '2026-11-27T00:00:00Z',
      );
      final d = CourseDraft.empty.copyWith(inboundTransport: x);
      final c = inboundChain(d, today)!;
      expect(c.arrive, 630);
      expect(c.depart, 630 - 65);
      expect(c.transport, x);
      // Another origin invalidates it.
      expect(
        appliedTransport(
          d.copyWith(origin: 'PUS'),
          TransportDirection.inbound,
          today,
        ),
        isNull,
      );
    });
  });

  group('buildSchedule', () {
    test('day windows 09:00–21:00; first day starts at inbound ready', () {
      final d = CourseDraft.empty.copyWith(
        placeIds: cityPlaces.map((p) => p.id).toList(),
        startDate: '2026-12-01',
        endDate: '2026-12-02',
      );
      final s = build(d, cityPlaces);
      expect(s.days, hasLength(2));
      expect(s.days[0].start, 605);
      expect(s.days[1].start, dayStart);
      expect(s.days.every((x) => x.end == dayEnd), isTrue);
      final first = s.days[0].stops.first;
      expect(first.arrive, 605 + first.move!.min);
      expect(first.from!.name, '제주국제공항');
      for (final day in s.days) {
        for (final st in day.stops) {
          expect(st.leave, lessThanOrEqualTo(dayEnd));
        }
      }
    });

    test('stays are lodging, not stops', () {
      final d = CourseDraft.empty.copyWith(
        placeIds: [...cityPlaces.map((p) => p.id), stayA.id],
        startDate: '2026-12-01',
        endDate: '2026-12-02',
      );
      final s = build(d, [...cityPlaces, stayA]);
      expect(s.stays, [stayA]);
      expect(s.days[0].lodging, stayA);
      expect(s.days[1].lodging, isNull);
      expect(
        s.days
            .expand((x) => x.stops)
            .any((st) => st.place.cat == CourseCat.stay),
        isFalse,
      );
      expect(s.days[0].lodgingMove, isNotNull);
      expect(s.count, cityPlaces.length);
    });

    test('last day ends by retTime − buffer; the rest is dropped', () {
      final long = [
        for (var i = 0; i < 8; i++)
          place('p$i', 33.50 - i * 0.005, 126.52 + i * 0.005, stay: 90),
      ];
      final d = CourseDraft.empty.copyWith(
        placeIds: long.map((p) => p.id).toList(),
        retTime: '17:00',
      );
      final s = build(d, long);
      final deadline = 17 * 60 - 60;
      final out = s.outbound!;
      expect(out.depart - out.buffer, deadline);
      final stops = s.days.single.stops;
      final last = stops.last;
      expect(
        last.leave +
            localLeg(last.place.position, hubAir, LocalMode.driving).min,
        lessThanOrEqualTo(deadline),
      );
      expect(s.dropped, isNotEmpty);
      expect(s.dropped.first.id, 'p${stops.length}');
      expect(s.count + s.dropped.length, long.length);
      expect(s.lastLeg, isNotNull);
      expect(s.outbound!.hub.name, '제주국제공항');
    });

    test('opening wait and closing time', () {
      final p = place('museum', 33.5, 126.53, open: 11 * 60, close: 12 * 60);
      final d = CourseDraft.empty.copyWith(placeIds: ['museum']);
      final s = build(d, [p]);
      final st = s.days.single.stops.single;
      expect(st.wait, 11 * 60 - st.arrive);
      expect(st.leave, 12 * 60);
      expect(st.late, isFalse);
      final tooLate = place('x', 33.5, 126.53, close: 10 * 60);
      expect(build(d.copyWith(placeIds: ['x']), [tooLate]).dropped, [tooLate]);
    });

    test('stay override applies', () {
      final d = CourseDraft.empty.copyWith(
        placeIds: ['a'],
        stayOv: const {'a': 150},
      );
      expect(
        build(d, cityPlaces.take(1).toList()).days.single.stops.single.stay,
        150,
      );
    });

    test('road legs replace the estimate; future days carry departure', () {
      final d = CourseDraft.empty.copyWith(
        placeIds: ['a', 'b'],
        startDate: '2026-12-01',
      );
      CourseLeg? legs(LatLon a, LatLon b, String? depart) =>
          const CourseLeg(km: 5, min: 10);
      final s = build(d, cityPlaces.take(2).toList(), legs);
      final st = s.days.single.stops;
      expect(st[0].move!.road, isTrue);
      expect(st[0].move!.min, 15);
      expect(st[0].move!.depart, isNotNull);
      final pairs = roadPairs(
        s,
        cityPlaces.take(2).toList(),
        (a, b, d) => true,
      );
      expect(pairs.poll, isFalse);
      expect(pairs.pairs.first.depart, st[0].move!.depart);
    });

    test('roadPairs on today polls and waits on unsettled predictions', () {
      final d = CourseDraft.empty.copyWith(placeIds: ['a', 'b', 'c']);
      final s = build(d, cityPlaces.take(3).toList());
      final r = roadPairs(s, cityPlaces.take(3).toList(), (a, b, d) => false);
      expect(r.poll, isTrue);
      expect(r.pairs.every((p) => p.depart == null), isTrue);
      final keys = r.pairs.map((p) => p.key).toSet();
      expect(keys.length, r.pairs.length);
      final future = build(
        d.copyWith(startDate: '2026-12-01'),
        cityPlaces.take(3).toList(),
      );
      final w = roadPairs(
        future,
        cityPlaces.take(3).toList(),
        (a, b, d) => false,
      );
      // Only the first predicted leg of the day is requested until it settles.
      expect(w.pairs.where((p) => p.depart != null), hasLength(1));
    });
  });

  group('recommend · tidy · stays', () {
    final pool = [
      for (var i = 0; i < 30; i++)
        place(
          'r$i',
          33.25 + (i % 6) * 0.05,
          126.2 + (i ~/ 6) * 0.15,
          auto: true,
          popRank: i + 1,
          cat: i.isEven ? CourseCat.sea : CourseCat.heal,
        ),
      place('food', 33.5, 126.5, auto: true, popRank: 1, cat: CourseCat.food),
    ];

    test('day trip: at most 4, no food, fits the window', () {
      final ids = recommend(CourseDraft.empty, pool, today);
      expect(ids.length, inInclusiveRange(1, 4));
      expect(ids, isNot(contains('food')));
      final s = build(CourseDraft.empty.copyWith(placeIds: ids), [
        for (final id in ids) pool.firstWhere((p) => p.id == id),
      ]);
      expect(s.dropped, isEmpty);
    });

    test('multi-day keeps stays at the end', () {
      final d = CourseDraft.empty.copyWith(
        startDate: '2026-12-01',
        endDate: '2026-12-03',
        placeIds: [stayA.id],
      );
      final ids = recommend(d, [...pool, stayA], today);
      expect(ids.last, stayA.id);
      expect(ids.length, greaterThan(4));
      expect(ids.length, lessThanOrEqualTo(maxAutoStops + 1));
    });

    test('tidy: nearest-neighbour from the first stop, stays last', () {
      final far = place('far', 33.25, 126.56);
      final d = CourseDraft.empty.copyWith(
        placeIds: ['a', 'far', stayA.id, 'b', 'c'],
      );
      final ids = tidy(d, [...cityPlaces, far, stayA]);
      expect(ids.first, 'a');
      expect(ids.last, stayA.id);
      expect(ids[ids.length - 2], 'far');
      expect(
        tidy(CourseDraft.empty.copyWith(placeIds: ['a', 'b']), cityPlaces),
        ['a', 'b'],
      );
    });

    test('nearbyStays and indoorAlternatives', () {
      final far = place('far-stay', 33.25, 126.9, cat: CourseCat.stay);
      expect(nearbyStays(cityPlaces.first.position, [stayA, far]), [stayA]);
      final indoor = place(
        'in',
        33.51,
        126.53,
        indoor: true,
        cat: CourseCat.art,
      );
      final food = place('f', 33.51, 126.53, indoor: true, cat: CourseCat.food);
      expect(indoorAlternatives(cityPlaces.first, [indoor, food], <String>{}), [
        indoor,
      ]);
      expect(indoorAlternatives(cityPlaces.first, [indoor], {'in'}), isEmpty);
    });
  });

  group('crowdOrder', () {
    test('no forecast keeps the order', () {
      final d = CourseDraft.empty.copyWith(placeIds: ['a', 'b']);
      expect(crowdOrder(d, cityPlaces, today, null), ['a', 'b']);
    });

    test('swaps attractions to a quieter day', () {
      final ps = [
        place('s1', 33.50, 126.53, stay: 300),
        place('s2', 33.505, 126.535, stay: 300),
        place('s3', 33.51, 126.54, stay: 300),
        place('s4', 33.515, 126.545, stay: 300),
      ];
      final d = CourseDraft.empty.copyWith(
        placeIds: ps.map((p) => p.id).toList(),
        startDate: '2026-12-01',
        endDate: '2026-12-02',
      );
      final s = build(d, ps);
      expect(s.days[0].stops.map((x) => x.place.id), ['s1', 's2']);
      final f = CrowdForecast(
        ok: true,
        start: '2026-12-01',
        places: {
          's1': [10, 10],
          's2': [90, 10],
          's3': [10, 10],
          's4': [10, 90],
        },
      );
      final ids = crowdOrder(d, ps, today, f);
      expect(ids, ['s1', 's3', 's2', 's4']);
    });
  });

  test('routeLines: estimate without road, access gaps with road', () {
    const a = LatLon(33.5, 126.5), b = LatLon(33.6, 126.6);
    final est = routeLines(a, b, localLeg(a, b, LocalMode.driving));
    expect(est.single.kind, RouteKind.estimate);
    final road = localLeg(
      a,
      b,
      LocalMode.driving,
      const CourseLeg(km: 15, min: 20, path: [(33.501, 126.5), (33.6, 126.6)]),
    );
    final lines = routeLines(a, b, road);
    expect(lines.first.kind, RouteKind.road);
    expect(lines.where((l) => l.kind == RouteKind.access), hasLength(1));
  });

  test('prepareSavedDraft freezes dates and names', () {
    final d = prepareSavedDraft(CourseDraft.empty, [today], '11월 27일(금) 제주 여행');
    expect(d.startDate, today);
    expect(d.endDate, today);
    expect(d.name, '11월 27일(금) 제주 여행');
  });

  test('departureFor subtracts duration and time difference', () {
    expect(departureFor(originOf('GMP', 'air'), '10:30'), '09:25');
    expect(departureFor(originOf('PVG', 'air'), '13:00'), '10:30');
  });
}
