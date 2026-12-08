// 렌터카 업체를 고른 일정의 인수·반납 시간 — src/shared/rentals.ts 와
// client/features/course/schedule.ts rentalLeg 의 웹 벡터
// (prototype/scripts/test-rentals.ts: 같은 입력, 같은 기대값).
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/data/static/origins.dart';
import 'package:jeju_tour_flutter/features/course/engine/rentals.dart';
import 'package:jeju_tour_flutter/features/course/engine/schedule.dart';
import 'package:jeju_tour_flutter/models/course_draft.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';
import 'package:jeju_tour_flutter/models/transport.dart';

import 'fixtures.dart';

const airport = LatLon(33.5104, 126.4914);

/// test-rentals.ts `choiceOf(company('e', {office: 33.5104, 126.5381}))` —
/// 공항에서 동쪽 약 4.3km.
const choice = RentalChoice(
  id: 'rent-00000000000e',
  name: 'e렌트카',
  phone: '064-000-0000',
  lat: 33.5104,
  lon: 126.5381,
);

const day = '2026-11-18';

/// test-rentals.ts draft `d`.
const d = CourseDraft(startDate: day, endDate: day);

void main() {
  group('rentals.ts time estimates', () {
    test('grow with office distance, never below the shuttle minimum', () {
      expect(shuttleMinutes(0), 5);
      expect(pickupMinutes(0), 30);
      expect(returnMinutes(0), 25);
      expect(shuttleMinutes(4), 11);
      expect(pickupMinutes(4), 36);
      expect(returnMinutes(4), 31);
      expect(
        kmBetween(airport, const LatLon(33.5104, 126.5014)),
        closeTo(0.927, 0.01),
      );
    });

    test('reference values computed by the web formula', () {
      // [km, shuttle, pickup, return]
      const cases = <(double, int, int, int)>[
        (1, 5, 30, 25),
        (2, 5, 30, 25),
        (3.7, 10, 35, 30),
        (10, 27, 52, 47),
        (25, 68, 93, 88),
        (50, 135, 160, 155),
      ];
      for (final (km, shuttle, pickup, back) in cases) {
        expect(shuttleMinutes(km), shuttle, reason: '$km km');
        expect(pickupMinutes(km), pickup, reason: '$km km');
        expect(returnMinutes(km), back, reason: '$km km');
      }
      expect(kmBetween(hubAir, choice), closeTo(4.329684514601622, 1e-9));
      expect(kmBetween(hubPort, choice), closeTo(1.6082521865838542, 1e-9));
      expect(
        kmBetween(hubAir, const LatLon(33.2496, 126.5606)),
        closeTo(29.702932317523032, 1e-9),
      );
      expect(kmBetween(airport, airport), 0);
    });
  });

  group('rentalLeg', () {
    final chosen = d.copyWith(rental: choice);

    test('the chosen company and its distance from the gateway', () {
      final air = rentalLeg(chosen, hubAir)!;
      expect(air.rental, choice);
      expect(air.km, kmBetween(hubAir, choice));
      final ship = chosen.copyWith(wide: WideMode.ship, origin: 'wando');
      expect(rentalLeg(ship, hubPort)!.km, kmBetween(hubPort, choice));
    });

    test('none without a company, on public transport or with an own car', () {
      expect(rentalLeg(d, hubAir), isNull);
      expect(
        rentalLeg(chosen.copyWith(local: LocalMode.transit), hubAir),
        isNull,
      );
      expect(
        rentalLeg(
          chosen.copyWith(
            wide: WideMode.own,
            resident: false,
            local: LocalMode.own,
          ),
          hubPort,
        ),
        isNull,
      );
      // 자가용인데 local 값이 driving 으로 남아 있어도 쓰지 않는다.
      expect(rentalLeg(chosen.copyWith(wide: WideMode.own), hubPort), isNull);
    });
  });

  group('a chosen company changes pickup and return (test-rentals.ts)', () {
    final chosen = d.copyWith(rental: choice);
    final km = kmBetween(airport, choice);

    test('domestic air: pickup by distance, return + 40 min check-in', () {
      final plain = inboundChain(d, day)!, picked = inboundChain(chosen, day)!;
      expect(picked.ready - plain.ready, pickupMinutes(km) - 35);
      expect(picked.ready, 8 * 60 + 65 + 25 + 37);
      expect(picked.steps[1].note, contains('e렌트카'));
      expect(
        picked.steps[1].note,
        '항공 1시간 5분 후 도착 · 하기·수하물 25분 · '
        '렌터카 인수 37분 · e렌트카 (사무소까지 약 4.3km)',
      );
      expect(plain.steps[1].note, '항공 1시간 5분 후 도착 · 하기·수하물 25분 · 렌터카 인수 35분');

      expect(outboundChain(d, day)!.buffer, 60);
      final out = outboundChain(chosen, day)!;
      expect(out.buffer, returnMinutes(km) + 40);
      expect(out.buffer, 72);
      expect(out.steps[0].note, contains('e렌트카'));
      expect(out.steps[0].note, '여행지 출발 · 항공 탑승 (렌터카 반납·수속 여유 72분) · e렌트카 반납');
      expect(
        outboundChain(d, day)!.steps[0].note,
        '여행지 출발 · 항공 탑승 (렌터카 반납·수속 여유 60분)',
      );
    });

    test('public transport and own car ignore a stored company', () {
      final transit = d.copyWith(local: LocalMode.transit);
      final picked = chosen.copyWith(local: LocalMode.transit);
      expect(
        inboundChain(picked, day)!.ready,
        inboundChain(transit, day)!.ready,
      );
      expect(
        inboundChain(picked, day)!.steps[1].note,
        inboundChain(transit, day)!.steps[1].note,
      );
      expect(outboundChain(picked, day)!.buffer, 40);
      expect(
        outboundChain(picked, day)!.steps[0].note,
        '여행지 출발 · 항공 탑승 (렌터카 반납·수속 여유 40분)',
      );

      final ferry = chosen.copyWith(
        wide: WideMode.own,
        origin: 'wando',
        resident: false,
        local: LocalMode.own,
      );
      expect(outboundChain(ferry, day)!.buffer, 45);
      expect(outboundChain(ferry, day)!.steps[0].note, isNot(contains('e렌트카')));
      final f = inboundChain(ferry, day)!;
      expect(f.ready, 480 + 180 + 20 + 15);
      expect(f.steps[1].note, endsWith(' · 차량 하선 15분'));
    });

    test('passenger ferry: distance from the port terminal', () {
      final ship = chosen.copyWith(wide: WideMode.ship, origin: 'wando');
      final c = inboundChain(ship, day)!;
      // 제주항 여객터미널에서 약 1.6km → 셔틀 최소 5분.
      expect(c.ready, 480 + 150 + 20 + 30);
      expect(
        c.steps[1].note,
        '여객선 2시간 30분 후 도착 · 하선 20분 · '
        '렌터카 인수 30분 · e렌트카 (사무소까지 약 1.6km)',
      );
      final out = outboundChain(ship, day)!;
      expect(out.buffer, 25 + 40);
      expect(out.steps[0].note, '여행지 출발 · 여객선 승선 (반납·승선 여유 65분) · e렌트카 반납');
    });

    test('international: pickup by distance, departure buffer unchanged', () {
      final intl = chosen.copyWith(origin: 'PVG', depTime: '09:00');
      final c = inboundChain(intl, day)!;
      expect(c.ready, 690 + 60 + 37);
      expect(c.steps[1].note, endsWith(' · 렌터카 인수 37분 · e렌트카 (사무소까지 약 4.3km)'));
      final out = outboundChain(intl, day)!;
      expect(out.buffer, 120);
      expect(
        out.steps[0].note,
        '여행지 출발 · 국제선 탑승 (렌터카 반납·출국 수속 여유 120분) · e렌트카 반납',
      );
    });

    test('applied inbound flight keeps the company in the arrival note', () {
      const x = AppliedTransport(
        mode: 'air',
        direction: TransportDirection.inbound,
        date: day,
        origin: 'GMP',
        time: '10:30',
        name: 'KE1201',
        checkedAt: '2026-11-18T00:00:00Z',
      );
      final c = inboundChain(chosen.copyWith(inboundTransport: x), day)!;
      expect(c.arrive, 630);
      expect(c.ready, 630 + 25 + 37);
      expect(
        c.steps[1].note,
        'KE1201 · 공항공사 제주 도착 시각 반영 · 하기·수하물 25분 · '
        '렌터카 인수 37분 · e렌트카 (사무소까지 약 4.3km)',
      );
      final plain = inboundChain(d.copyWith(inboundTransport: x), day)!;
      expect(
        plain.steps[1].note,
        'KE1201 · 공항공사 제주 도착 시각 반영 · 하기·수하물 25분 · 렌터카 인수 35분',
      );
    });

    test('the itinerary starts and ends by the company times', () {
      final now = DateTime.parse('2026-11-18T01:00:00Z');
      Schedule build(CourseDraft draft, List<CoursePlace> places) =>
          buildSchedule(draft, places, noLegs, day, now: now);
      // 먼 업체(서귀포 쪽, 공항에서 약 29.7km): 인수 105분 · 반납 100 + 40분.
      const far = RentalChoice(
        id: 'rent-0000000000fa',
        name: '먼렌트카',
        lat: 33.2496,
        lon: 126.5606,
      );
      final plain = build(d, cityPlaces);
      final picked = build(d.copyWith(rental: far), cityPlaces);
      expect(plain.days.first.start, 480 + 65 + 25 + 35);
      expect(picked.days.first.start, 480 + 65 + 25 + 105);
      expect(picked.inbound!.ready, picked.days.first.start);
      expect(plain.outbound!.buffer, 60);
      expect(picked.outbound!.buffer, 140);
      // 마지막 일정은 귀가편 출발 − 여유 전에 관문에 닿아야 한다.
      final deadline = picked.outbound!.depart - picked.outbound!.buffer;
      final last = picked.days.last.stops.last;
      expect(last.leave + picked.lastLeg!.min, lessThanOrEqualTo(deadline));
      expect(picked.count, lessThan(plain.count));
    });
  });
}
