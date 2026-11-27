import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/course/engine/course_leg.dart';
import 'package:jeju_tour_flutter/features/course/engine/road_queue.dart';
import 'package:jeju_tour_flutter/features/course/engine/schedule.dart';
import 'package:jeju_tour_flutter/models/course_draft.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';

const a = LatLon(33.50, 126.50);
const b = LatLon(33.45, 126.56);
const c = LatLon(33.40, 126.60);
const d = LatLon(33.35, 126.70);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('RoadQueue: at most 2 concurrent, dedup by key', () async {
    final q = RoadQueue<int>();
    var active = 0, peak = 0, calls = 0;
    final gates = <Completer<int>>[];
    Future<int> load() {
      calls++;
      active++;
      if (active > peak) peak = active;
      final g = Completer<int>();
      gates.add(g);
      return g.future.whenComplete(() => active--);
    }

    for (final k in ['k1', 'k2', 'k3', 'k4', 'k1', 'k2']) {
      q.ensure(k, load);
    }
    await Future<void>.delayed(Duration.zero);
    expect(calls, 2);
    expect(q.active, 2);
    expect(q.state('k3'), RoadState.queued);
    gates[0].complete(1);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(calls, 3);
    expect(peak, 2);
    expect(q.value('k1'), 1);
    expect(q.state('k1'), RoadState.ready);
    // Fresh value: not requested again.
    q.ensure('k1', load);
    await Future<void>.delayed(Duration.zero);
    expect(calls, 3);
    for (final g in gates.skip(1)) {
      if (!g.isCompleted) g.complete(2);
    }
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    for (final g in gates.skip(1)) {
      if (!g.isCompleted) g.complete(3);
    }
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(calls, 4);
    expect(peak, 2);
  });

  test('RoadQueue: TTL 60 s for live keys, 30 min for predicted', () async {
    var now = DateTime(2026, 11, 27, 10);
    final q = RoadQueue<int>(maxAge: RoadLegs.liveAge, clock: () => now);
    var calls = 0;
    Future<int> load() async => ++calls;
    q.ensure('live', load);
    q.ensure('pred', load, age: RoadLegs.predictedAge);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(calls, 2);
    now = now.add(const Duration(seconds: 59));
    q.ensure('live', load);
    await Future<void>.delayed(Duration.zero);
    expect(calls, 2);
    now = now.add(const Duration(seconds: 2));
    q.ensure('live', load);
    q.ensure('pred', load, age: RoadLegs.predictedAge);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(calls, 3);
    now = now.add(const Duration(minutes: 30));
    q.ensure('pred', load, age: RoadLegs.predictedAge);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(calls, 4);
  });

  test(
    'a failure pauses with retry; legOf falls back to the estimate',
    () async {
      var fail = true;
      var calls = 0;
      final legs = RoadLegs(
        queue: RoadQueue<CourseLeg>(maxAge: RoadLegs.liveAge),
        observeLifecycle: false,
        loader: (p) async {
          calls++;
          if (fail) throw StateError('down');
          return const CourseLeg(km: 9, min: 11, provider: 'kakao');
        },
      );
      legs.update(const [RoadPair(a, b)], enabled: true, poll: false);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(legs.paused, isTrue);
      expect(legs.pending, 0);
      expect(legs.legOf(a, b, null), isNull);
      // The schedule then uses the straight-line estimate.
      expect(
        localLeg(a, b, LocalMode.driving, legs.legOf(a, b, null)).road,
        isFalse,
      );
      fail = false;
      legs.retry();
      expect(legs.pending, 1);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(calls, 2);
      expect(legs.paused, isFalse);
      expect(legs.legOf(a, b, null)!.km, 9);
      // A predicted key reuses the latest value of the same leg meanwhile.
      expect(legs.legOf(a, b, '202612011000')!.km, 9);
      legs.dispose();
    },
  );

  testWidgets('today legs poll every 60 s only while foregrounded', (
    tester,
  ) async {
    var now = DateTime(2026, 11, 27, 10);
    Future<void> elapse(Duration d) async {
      now = now.add(d);
      await tester.pump(d);
    }

    var calls = 0;
    final legs = RoadLegs(
      queue: RoadQueue<CourseLeg>(maxAge: RoadLegs.liveAge, clock: () => now),
      observeLifecycle: false,
      loader: (p) async {
        calls++;
        return const CourseLeg(km: 1, min: 2, provider: 'kakao');
      },
    );
    legs.update(
      const [RoadPair(a, b), RoadPair(c, d, '202612011000')],
      enabled: true,
      poll: true,
    );
    await tester.pump();
    expect(calls, 2);
    await elapse(const Duration(seconds: 61));
    await tester.pump();
    expect(calls, 3); // only the live (depart-now) leg refreshes
    legs.setForeground(false);
    await elapse(const Duration(seconds: 60));
    await elapse(const Duration(seconds: 60));
    expect(calls, 3);
    legs.setForeground(true); // resume refreshes at once
    await tester.pump();
    expect(calls, 4);
    legs.update(
      const [RoadPair(c, d, '202612011000')],
      enabled: true,
      poll: false,
    );
    await elapse(const Duration(minutes: 5));
    expect(calls, 4);
    legs.dispose();
  });
}
