import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/core/cache/memo_store.dart';
import 'package:jeju_tour_flutter/core/kst.dart';

void main() {
  test(
    'Jeju today/minute/weekday come from UTC+9 regardless of device zone',
    () {
      // 2026-11-24 15:30 UTC = 2026-11-25 00:30 KST (Wednesday).
      final t = DateTime.utc(2026, 11, 24, 15, 30);
      expect(Kst.today(t), '2026-11-25');
      expect(Kst.nowMinute(t), 30);
      expect(Kst.weekday(t), 3);
      expect(Kst.now(t), const KstNow('2026-11-25', 30, 3));
      // Local DateTime is converted first.
      expect(Kst.today(t.toLocal()), '2026-11-25');
      expect(Kst.today(DateTime.utc(2026, 12, 31, 14, 59)), '2026-12-31');
      expect(Kst.today(DateTime.utc(2026, 12, 31, 15)), '2027-01-01');
    },
  );

  test('kstStamp', () {
    expect(Kst.stamp('2026-11-24T15:30:00Z'), '2026-11-25 00:30');
    expect(
      Kst.stamp(DateTime.utc(2026, 1, 1).millisecondsSinceEpoch),
      '2026-01-01 09:00',
    );
    expect(Kst.stamp('nope'), '');
    expect(Kst.stamp(null), '');
  });

  test('calendar maths in UTC', () {
    expect(Kst.addDays('2026-12-31', 1), '2027-01-01');
    expect(Kst.addDays('2028-02-28', 1), '2028-02-29');
    expect(Kst.addDays('2026-03-01', -1), '2026-02-28');
    expect(Kst.daysBetween('2026-11-25', '2026-12-02'), 7);
    expect(Kst.daysBetween('2026-12-02', '2026-11-25'), -7);
    expect(Kst.weekdayOf('2026-11-16'), 1);
    expect(Kst.parseDate('2026-02-30'), isNull);
    expect(Kst.isIsoDate('2026-02-28'), isTrue);
    expect(Kst.hhmm(1500), '01:00');
    expect(Kst.minutesOf('17:20'), 1040);
    expect(Kst.minutesOf('24:00'), isNull);
  });

  testWidgets('KstClock notifies only when the minute changes', (tester) async {
    var now = DateTime.utc(2026, 11, 24, 15, 30, 5);
    final clock = KstClock(clock: () => now, tick: const Duration(seconds: 30));
    var calls = 0;
    clock.addListener(() => calls++);
    now = now.add(const Duration(seconds: 20));
    clock.refresh();
    expect(calls, 0);
    now = now.add(const Duration(seconds: 40));
    clock.refresh();
    expect(calls, 1);
    expect(clock.value.min, 31);
    expect(clock.today, '2026-11-25');
    clock.dispose();
  });

  group('MemoStore', () {
    test('de-duplicates in-flight loads and honours the TTL', () async {
      var now = DateTime(2026);
      var fetches = 0;
      final store = MemoStore<int>(
        () async => ++fetches,
        ttl: const Duration(minutes: 10),
        clock: () => now,
      );
      final a = store.get(), b = store.get();
      expect(await a, 1);
      expect(await b, 1);
      expect(await store.get(), 1);
      now = now.add(const Duration(minutes: 11));
      expect(await store.get(), 2);
      expect(await store.get(force: true), 3);
      expect(fetches, 3);
    });

    test('an error keeps the last good value and is exposed', () async {
      var fail = false;
      final store = MemoStore<String>(
        () async => fail ? throw StateError('x') : 'ok',
        ttl: Duration.zero,
      );
      expect(await store.get(), 'ok');
      fail = true;
      await expectLater(store.get(), throwsStateError);
      expect(store.value.data, 'ok');
      expect(store.value.error, isA<StateError>());
      expect(store.value.loading, isFalse);
    });

    test(
      'KeyedMemo keeps at most maxEntries and notifies subscribers',
      () async {
        var n = 0;
        final memo = KeyedMemo<int>(
          (k) async => ++n,
          ttl: const Duration(minutes: 3),
          maxEntries: 2,
        );
        final got = <int>[];
        final off = memo.subscribe('/a', got.add);
        await memo.read('/a');
        await memo.read('/b');
        await memo.read('/a'); // cached
        await memo.read('/c'); // evicts /a (oldest insertion)
        expect(memo.length, 2);
        expect(memo.peek('/a'), isNull);
        await memo.read('/a');
        expect(got, [1, 4]);
        off();
        await memo.read('/a', refresh: true);
        expect(got, [1, 4]);
      },
    );
  });
}
