import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/community/itinerary.dart';
import 'package:jeju_tour_flutter/models/course_draft.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';

import '../course/fixtures.dart';

void main() {
  test('snapshotCourse splits the days with the course schedule engine', () {
    final stay = place('s1', 33.4996, 126.5312, cat: CourseCat.stay);
    final plan = SavedPlan(
      id: 'plan-1',
      name: '이틀 코스',
      savedAt: 0,
      draft: CourseDraft.empty.copyWith(
        placeIds: ['a', 'b', 'c', 'd', 's1'],
        startDate: '2026-12-01',
        endDate: '2026-12-02',
      ),
    );
    final it = snapshotCourse(plan, [...cityPlaces, stay], today: '2026-11-28');
    expect(it, isNotNull);
    expect(it!.kind, 'course');
    expect(it.startDate, '2026-12-01');
    expect(it.endDate, '2026-12-02');
    // Day 1 ends at the lodging (schedule.ts: stays[i] closes day i).
    final first = it.days.first;
    expect(first.day, 1);
    expect(first.date, '2026-12-01');
    expect(first.stops.last.name, 's1');
    final names = [
      for (final d in it.days)
        for (final s in d.stops) s.name,
    ];
    for (final id in ['a', 'b', 'c', 'd']) {
      expect(names, contains(id));
    }
  });

  test('snapshotCourse never invents dates', () {
    final plan = SavedPlan(
      id: 'plan-2',
      name: '날짜 없는 코스',
      savedAt: 0,
      draft: CourseDraft.empty.copyWith(placeIds: ['a', 'b']),
    );
    final it = snapshotCourse(plan, cityPlaces, today: '2026-11-28');
    expect(it, isNotNull);
    expect(it!.startDate, '');
    expect(it.days.every((d) => d.date.isEmpty), isTrue);
  });
}
