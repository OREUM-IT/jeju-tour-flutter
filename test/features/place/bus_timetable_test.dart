// src/shared/bus-timetable.ts port, with the fixture of the web's
// tests/bus-timetable-clock.spec.ts (281 제주터미널 ↔ 서귀포터미널).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/place/bus_timetable.dart';
import 'package:jeju_tour_flutter/features/place/bus_timetable_logic.dart';

import 'harness.dart';

int kst(String s) => DateTime.parse('$s+09:00').millisecondsSinceEpoch;

Map<String, Object?> serverToday(int ms) {
  final k = DateTime.fromMillisecondsSinceEpoch(
    ms,
    isUtc: true,
  ).add(const Duration(hours: 9));
  final date =
      '${k.year}-${k.month.toString().padLeft(2, '0')}-${k.day.toString().padLeft(2, '0')}';
  final wd = k.weekday % 7;
  return {
    'date': date,
    'dayType': wd == 0 || wd == 6 ? '토·공휴일' : '평일',
    'nowMin': k.hour * 60 + k.minute,
    'ms': ms,
  };
}

final cityHall = [
  for (var i = 0; i < 21; i++) 350 + 30 * i,
  991,
  1000,
  1010,
  1020,
  for (var i = 0; i < 13; i++) 1050 + 30 * i,
  1439,
  1460,
];

Map<String, Object?> view(Map<String, Object?> today) => {
  'num': '281',
  'kind': '일반간선',
  'label': '281',
  'nums': ['281'],
  'empty': false,
  'generated': '2026-11-09',
  'url': 'https://bus.jeju.go.kr/',
  'today': today,
  'dirIndex': 1,
  'dirMatched': true,
  'stopIndex': 1,
  'directions': [
    {
      'sheets': [],
      'nums': ['281'],
      'title': '서귀포터미널→제주터미널',
      'path': '',
      'info': '',
      'effective': '2026-01-01',
      'winter': null,
      'stops': ['서귀포터미널', '성판악', '제주시청', '제주터미널'],
      'trips': [
        for (final m in cityHall)
          {
            'no': '281',
            't': [m - 70, m - 40, m, m + 10],
          },
      ],
    },
    {
      'sheets': [],
      'nums': ['281'],
      'title': '제주터미널→서귀포터미널',
      'path': '',
      'info': '',
      'effective': '2026-01-01',
      'winter': null,
      'stops': ['제주터미널', '제주시청', '성판악', '서귀포터미널'],
      'trips': [
        for (final m in cityHall)
          {
            'no': '281',
            't': [m - 10, m, m + 40, m + 70],
            if (m == 380) 'flags': ['weekday'],
          },
      ],
    },
  ],
};

String nextLabel(TtView v, TtPick p, TtToday today) {
  final d = v.directions[p.dir];
  return nextDepartures(
    d,
    p.num,
    p.col,
    today,
    3,
  ).map((x) => hhmm(x.min)).join(' · ');
}

void main() {
  test('next buses follow the minute (16:30 → 16:31 → 16:32)', () {
    final v = TtView.fromJson(view(serverToday(kst('2026-11-18T16:30:05'))));
    final p = firstPick(v);
    expect(p, const TtPick(dir: 1, col: 1));
    expect(nextLabel(v, p, v.today), '16:31 · 16:40 · 16:50');
    final clock = ttClock(v.today, kst('2026-11-18T16:30:05'));
    final m1 = clockMin(clock, kst('2026-11-18T16:31:15'));
    expect(m1, 991);
    expect(nextLabel(v, p, v.today.withNow(m1)), '16:31 · 16:40 · 16:50');
    final m2 = clockMin(clock, kst('2026-11-18T16:32:15'));
    expect(nextLabel(v, p, v.today.withNow(m2)), '16:40 · 16:50 · 17:00');
    expect(isPast(991, m2), isTrue);
  });

  test('a fast device clock never runs ahead of the server', () {
    final server = kst('2026-11-20T23:59:45');
    final today = TtToday.fromJson(serverToday(server));
    // Device 5 s ahead.
    final clock = ttClock(today, server + 5000);
    expect(clockMin(clock, server + 5000 + 10000), 1439);
    expect(clockMin(clock, server + 5000 + 16000), 1440);
    // Device clock going back never goes below the server minute.
    expect(clockMin(clock, server - 600000), today.nowMin);
  });

  test('midnight rollover: wait while busy, retry 30 s after a failure', () {
    expect(ttRollover(1439, busy: false, failedAt: null, now: 0), isFalse);
    expect(ttRollover(1440, busy: true, failedAt: null, now: 0), isFalse);
    expect(ttRollover(1440, busy: false, failedAt: null, now: 0), isTrue);
    expect(ttRollover(1440, busy: false, failedAt: 1000, now: 20000), isFalse);
    expect(ttRollover(1440, busy: false, failedAt: 1000, now: 31000), isTrue);
    expect(ttRollover(1440, busy: false, failedAt: 50000, now: 1000), isTrue);
  });

  test('after-midnight trips, weekday-only trips and the opened trip text', () {
    final fri = TtView.fromJson(view(serverToday(kst('2026-11-20T23:57:20'))));
    final p = firstPick(fri).copyWith(col: 2); // 성판악
    expect(nextLabel(fri, p, fri.today), '00:10 · 00:39 · 01:00');
    final d = fri.directions[1];
    // 23:30 제주시청 출발 = trip index of 1410.
    final trip = d.trips[cityHall.indexOf(1410)];
    expect(
      tripPathText(d, trip, fri.today.date, (k, [v]) => k),
      '제주터미널 23:20 → 제주시청 23:30 → 성판악 00:10 → 서귀포터미널 00:40',
    );
    final weekdayOnly = d.trips[cityHall.indexOf(380)];
    expect(runsToday(d, weekdayOnly, '2026-11-20', '평일'), isTrue);
    expect(runsToday(d, weekdayOnly, '2026-11-21', '토·공휴일'), isFalse);
    // Saturday refetch keeps the stop and the opened trip.
    final sat = TtView.fromJson(view(serverToday(kst('2026-11-21T00:00:30'))));
    final kept = keepPick(fri, sat, p.copyWith(sel: cityHall.indexOf(1410)));
    expect(kept, TtPick(dir: 1, col: 2, sel: cityHall.indexOf(1410)));
    expect(sat.today.dayType, '토·공휴일');
    expect(nextLabel(sat, kept, sat.today), '00:10 · 00:39 · 01:00');
  });

  test('terminus: no departures leave the last stop (arrivals instead)', () {
    final v = TtView.fromJson(view(serverToday(kst('2026-11-18T12:00:00'))));
    final d = v.directions[1];
    expect(departuresAt(d, null, 3, date: v.today.date), isEmpty);
    expect(
      departuresAt(d, null, 3, arrivals: true, date: v.today.date),
      isNotEmpty,
    );
  });

  test('stop names and official info', () {
    expect(normStop('제주시청(광양방면)'), '제주시청');
    expect(normStop('제주국제공항(하차전용)'), '공항');
    expect(normStop('제주버스터미널(종점)'), '제주터미널');
    expect(nameScore('제주시청(광양방면)', '제주시청'), 1);
    expect(officialFor('[251번] 첫차 06:00 [252번] 첫차 06:30', '252'), '첫차 06:30');
    expect(
      officialFor('[251번] 첫차 06:00 [252번] 첫차 06:30', null),
      '251번 첫차 06:00 · 252번 첫차 06:30',
    );
    expect(hhmm(1460), '00:20');
    expect(effMin(1460, 30), 20);
  });

  testWidgets(
    'BusTimetable counts the server clock and refetches once at midnight',
    (tester) async {
      var deviceNow = kst('2026-11-20T23:59:00');
      final api = FakeApi({
        '/bus/timetable': (_) => view(serverToday(deviceNow)),
      });
      setView(tester, 360);
      await pumpWithProviders(
        tester,
        api: api,
        child: SingleChildScrollView(
          child: BusTimetable(no: '281', stop: '제주시청', now: () => deviceNow),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('오늘(평일) 23:59 이후 다음 차'), findsOneWidget);
      expect(api.count('/bus/timetable'), 1);
      deviceNow += 61000; // 00:00:01
      await tester.pump(ttTick);
      await tester.pumpAndSettle();
      expect(api.count('/bus/timetable'), 2);
      expect(find.textContaining('오늘(토·공휴일) 00:00 이후 다음 차'), findsOneWidget);
      deviceNow += 300000;
      await tester.pump(ttTick);
      await tester.pump(ttTick);
      expect(api.count('/bus/timetable'), 2);
      expectNoOverflow(tester);
      await unpump(tester);
    },
  );
}
