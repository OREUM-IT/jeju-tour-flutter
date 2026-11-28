import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/tickets/booking_banners.dart';
import 'package:jeju_tour_flutter/features/tickets/ticket_model.dart';
import 'package:jeju_tour_flutter/features/tickets/tickets_api.dart';
import 'package:jeju_tour_flutter/models/transport.dart';

TravelTicket ticket(
  String id, {
  String date = '',
  String time = '',
  String endDate = '',
  String status = 'booked',
  String kind = 'flight',
  bool deleted = false,
  String? tripKind,
  String? tripId,
  String title = 'T',
}) => TravelTicket(
  id: id,
  deleted: deleted,
  input: TicketInput(
    title: title,
    date: date,
    time: time,
    endDate: endDate,
    status: status,
    kind: kind,
    tripKind: tripKind,
    tripId: tripId,
  ),
);

void main() {
  group('parseTicket (src/shared/tickets.ts)', () {
    TicketInput ok0() => const TicketInput(title: '  김포 → 제주  ');

    test('trims and keeps a valid ticket', () {
      final t = parseTicket(ok0());
      expect(t.title, '김포 → 제주');
      expect(t.people, 1);
      expect(t.flight, isNull);
    });

    void fails(TicketInput t, String message) => expect(
      () => parseTicket(t),
      throwsA(isA<TicketError>().having((e) => e.message, 'message', message)),
    );

    test('rejects what the server rejects', () {
      fails(const TicketInput(), '티켓 이름을 입력해 주세요.');
      fails(ok0().copyWith(date: '2026-13-01'), '이용 날짜와 시각을 확인해 주세요.');
      fails(
        ok0().copyWith(time: '25:00', date: '2026-12-01'),
        '이용 날짜와 시각을 확인해 주세요.',
      );
      fails(ok0().copyWith(time: '10:00'), '이용일을 먼저 선택해 주세요.');
      fails(
        ok0().copyWith(date: '2026-12-02', endDate: '2026-12-01'),
        '유효 종료일은 이용일 이후로 선택해 주세요.',
      );
      fails(ok0().copyWith(people: 0), '인원은 1~99명으로 입력해 주세요.');
      fails(ok0().copyWith(tripKind: 'course'), '연결할 여행을 확인해 주세요.');
      fails(
        ok0().copyWith(url: 'ftp://x'),
        '예매 링크는 http 또는 https 주소를 입력해 주세요.',
      );
      fails(
        ok0().copyWith(
          flight: const TicketFlight(no: 'K', direction: 'in', airport: 'GMP'),
        ),
        '연결한 항공편 정보를 확인해 주세요.',
      );
      fails(
        ok0().copyWith(
          flight: const TicketFlight(
            no: 'KE1201',
            direction: 'in',
            airport: 'CJU',
          ),
        ),
        '연결한 항공편 정보를 확인해 주세요.',
      );
    });

    test('normalises the flight and drops it for other kinds', () {
      final f = parseTicket(
        ok0().copyWith(
          flight: const TicketFlight(
            no: 'ke 1201',
            direction: 'out',
            airport: 'GMP',
          ),
        ),
      ).flight!;
      expect(f.no, 'KE1201');
      expect(
        parseTicket(
          ok0().copyWith(
            kind: 'show',
            flight: const TicketFlight(no: 'x', direction: 'in', airport: 'X'),
          ),
        ).flight,
        isNull,
      );
      expect(ticketUrl('https://example.com'), 'https://example.com/');
    });
  });

  test('ticketTiming in Jeju dates', () {
    const today = '2026-11-27';
    expect(ticketTiming(const TicketInput(), today), TicketTiming.undated);
    expect(
      ticketTiming(const TicketInput(date: '2026-11-26'), today),
      TicketTiming.past,
    );
    expect(
      ticketTiming(
        const TicketInput(date: '2026-11-26', endDate: '2026-11-28'),
        today,
      ),
      TicketTiming.today,
    );
    expect(
      ticketTiming(const TicketInput(date: '2026-11-28'), today),
      TicketTiming.upcoming,
    );
  });

  test('wallet filters, scopes and sort', () {
    const today = '2026-11-27';
    final list = [
      ticket('a', date: '2026-12-02', title: 'B'),
      ticket('b', date: '2026-12-01', time: '09:00', title: 'A'),
      ticket('c'),
      ticket('d', date: '2026-11-01'),
      ticket('e', status: 'used', date: '2026-12-10'),
      ticket('f', deleted: true, date: '2026-12-01'),
      ticket('g', date: '2026-12-01', tripKind: 'course', tripId: 'p1'),
    ];
    List<String> ids(List<TravelTicket> l) => [for (final t in l) t.id];
    expect(ids(filterTickets(list, today: today)), ['g', 'b', 'a', 'c']);
    expect(ids(filterTickets(list, today: today, scope: 'past')), ['d', 'e']);
    expect(ids(filterTickets(list, today: today, scope: 'trash')), ['f']);
    expect(
      ids(filterTickets(list, today: today, scope: 'all', trip: 'course:p1')),
      ['g'],
    );
    expect(ids(filterTickets(list, today: today, trip: 'none')), [
      'b',
      'a',
      'c',
    ]);
  });

  group('ticket-flight.ts', () {
    test('lookup kind', () {
      const today = '2026-11-27';
      expect(flightLookupKind('', today), FlightLookupKind.none);
      expect(flightLookupKind('2026-11-24', today), FlightLookupKind.live);
      expect(flightLookupKind('2026-11-23', today), FlightLookupKind.none);
      expect(flightLookupKind('2026-12-03', today), FlightLookupKind.live);
      expect(flightLookupKind('2026-12-04', today), FlightLookupKind.plan);
      expect(flightLookupKind('2027-11-27', today), FlightLookupKind.plan);
      expect(flightLookupKind('2027-11-28', today), FlightLookupKind.none);
      final p = flightLookupPath(
        FlightLookupKind.plan,
        '2026-12-20',
        direction: 'in',
        airport: 'GMP',
        no: 'RS6347',
      );
      expect(p.path, '/course/transport/schedule');
      expect(p.query, {
        'date': '2026-12-20',
        'direction': 'in',
        'airport': 'GMP',
        'flight': 'RS6347',
      });
    });

    TransportResult<FlightInfo> result(
      String status,
      List<Map<String, dynamic>> items,
    ) => TransportResult.flights({'status': status, 'items': items});

    test('status view', () {
      final item = {
        'flight': 'RS6347',
        'scheduled': '07:15',
        'estimated': '07:15',
        'direction': 'in',
      };
      expect(
        flightStatusView(
          result('unavailable', []),
          FlightLookupKind.live,
          'X',
        ).tone,
        FlightTone.unavailable,
      );
      expect(
        flightStatusView(
          result('ok', [item]),
          FlightLookupKind.live,
          'ZZ1',
        ).tone,
        FlightTone.missing,
      );
      expect(
        flightStatusView(
          result('ok', [item]),
          FlightLookupKind.live,
          'RS6347',
        ).tone,
        FlightTone.ok,
      );
      expect(
        flightStatusView(
          result('ok', [item]),
          FlightLookupKind.plan,
          'RS6347',
        ).tone,
        FlightTone.planned,
      );
      expect(
        flightStatusView(
          result('ok', [
            {...item, 'estimated': '07:40'},
          ]),
          FlightLookupKind.live,
          'RS6347',
        ).tone,
        FlightTone.changed,
      );
      expect(
        flightStatusView(
          result('ok', [
            {...item, 'blocked': true},
          ]),
          FlightLookupKind.live,
          'RS6347',
        ).tone,
        FlightTone.blocked,
      );
    });

    test('flight number and fill only the empty fields', () {
      expect(flightNumberOf('KE 1201'), 'KE1201');
      expect(flightNumberOf('창가 12A'), '');
      final x = FlightInfo({
        'flight': 'RS6347',
        'scheduled': '07:15',
        'direction': 'out',
      });
      final filled = ticketFillFromFlight(
        const TicketInput(title: '내 표'),
        x,
        '제주 → 김포',
        'GMP',
      );
      expect(filled.title, '내 표');
      expect(filled.location, '제주 → 김포');
      expect(filled.seat, 'RS6347');
      expect(filled.time, '07:15');
      expect(
        filled.flight,
        const TicketFlight(no: 'RS6347', direction: 'out', airport: 'GMP'),
      );
    });
  });

  group('attachments', () {
    test('sniffs the real type', () {
      expect(
        sniffTicketMime(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0])),
        'image/jpeg',
      );
      expect(
        sniffTicketMime(Uint8List.fromList('%PDF-1.7'.codeUnits)),
        'application/pdf',
      );
      expect(sniffTicketMime(Uint8List.fromList([1, 2, 3])), isNull);
    });

    test('files over 2 MiB are rejected on the client', () {
      final big = Uint8List(maxTicketFile + 1)..setAll(0, [0xFF, 0xD8, 0xFF]);
      expect(() => readTicketFile('big.jpg', big), throwsA(isA<TicketError>()));
      final small = Uint8List.fromList([0xFF, 0xD8, 0xFF, 1, 2]);
      final a = readTicketFile('t.jpg', small);
      expect(a.mime, 'image/jpeg');
      expect(a.base64, '/9j/AQI=');
      expect(a.base64.startsWith('data:'), isFalse);
    });
  });

  test('booking list puts trip-related sources first', () {
    final all = [
      const BookingSource({
        'id': 'a',
        'kind': 'show',
        'tags': ['서귀포'],
      }),
      const BookingSource({
        'id': 'b',
        'kind': 'ferry',
        'tags': ['우도', '성산항'],
      }),
      const BookingSource({'id': 'c', 'kind': 'ferry', 'tags': []}),
    ];
    final l = bookingList(all, 'all', ['성산항 여객터미널']);
    expect([for (final b in l) b.id], ['b', 'a', 'c']);
    expect([for (final b in bookingList(all, 'show', [])) b.id], ['a']);
  });
}
