import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';
import 'package:jeju_tour_flutter/stores/bookmarks_store.dart';
import 'package:jeju_tour_flutter/stores/course_draft_store.dart';
import 'package:jeju_tour_flutter/stores/hub_places_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

const hubId = 'hub-oreum-0123456789abcdef01234567';

void main() {
  group('parseDraft', () {
    test('garbage becomes EMPTY_DRAFT', () {
      for (final raw in [null, 3, 'x', [], {}]) {
        final d = CourseDraft.parse(raw);
        expect(d.toJson(), CourseDraft.empty.toJson());
      }
      expect(CourseDraft.empty.origin, 'GMP');
      expect(CourseDraft.empty.depTime, '08:00');
      expect(CourseDraft.empty.retTime, '19:00');
    });

    test('validates every field like store.ts', () {
      final d = CourseDraft.parse({
        'placeIds': ['a', 'b', 'a', 3, null],
        'name': 'x' * 50,
        'startDate': '2026-12-01',
        'endDate': '2026/12/03',
        'wide': 'ship',
        'origin': 'mokpo',
        'originEnd': 7,
        'depTime': '7:00',
        'retTime': '18:30',
        'local': 'own',
        'resident': 'yes',
        'stayOv': {'a': 90, 'b': 10, 'c': 601, 'd': '60'},
        'planId': 'p1',
        'inboundTransport': {
          'mode': 'ship',
          'direction': 'in',
          'date': '2026-12-01',
          'origin': 'mokpo',
          'time': '13:30',
          'name': '퀸제누비아2',
          'checkedAt': '2026-11-25T01:00:00Z',
          'planned': true,
        },
        'outboundTransport': {'mode': 'bus'},
      });
      expect(d.placeIds, ['a', 'b']);
      expect(d.name.length, 40);
      expect(d.startDate, '2026-12-01');
      expect(d.endDate, isNull);
      expect(d.wide, WideMode.ship);
      expect(d.origin, 'mokpo');
      expect(d.originEnd, isNull);
      expect(d.depTime, '08:00');
      expect(d.retTime, '18:30');
      expect(
        d.local,
        LocalMode.driving,
        reason: "'own' local only with own wide",
      );
      expect(d.resident, isNull);
      expect(d.stayOv, {'a': 90});
      expect(d.planId, 'p1');
      expect(d.inboundTransport!.planned, isTrue);
      expect(d.outboundTransport, isNull);
      expect(
        CourseDraft.parse({'wide': 'own', 'local': 'transit'}).local,
        LocalMode.own,
      );
      expect(CourseDraft.parse({'local': 'transit'}).local, LocalMode.transit);
    });

    test('round trips through JSON', () {
      final d = CourseDraft.parse({
        'placeIds': ['x'],
        'stayOv': {'x': 120},
        'resident': false,
      });
      final again = CourseDraft.parse(jsonDecode(jsonEncode(d.toJson())));
      expect(again.planKey, d.planKey);
      expect(again.resident, isFalse);
      expect(d.toJson().containsKey('inboundTransport'), isFalse);
    });
  });

  group('CourseDraftStore', () {
    late SharedPreferences prefs;
    late CourseDraftStore store;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      store = CourseDraftStore(
        prefs,
        hubPlaces: HubPlacesStore(prefs, refresh: (p) => p),
      );
    });

    test('add / remove / toggle / move / insertAfter / setStay', () {
      var notified = 0;
      store.addListener(() => notified++);
      store.add('a');
      store.add('b');
      store.add('a');
      expect(store.draft.placeIds, ['a', 'b']);
      expect(notified, 2, reason: 'a duplicate add is a no-op');
      expect(store.toggle('c'), isTrue);
      expect(store.toggle('c'), isFalse);
      store.insertAfter('c', 'a');
      expect(store.draft.placeIds, ['a', 'c', 'b']);
      store.insertAfter('d', 'zz');
      expect(store.draft.placeIds, ['a', 'c', 'b', 'd']);
      store.move(3, 0);
      expect(store.draft.placeIds, ['d', 'a', 'c', 'b']);
      store.move(0, 9);
      expect(store.draft.placeIds, ['d', 'a', 'c', 'b']);
      store.setStay('a', 60, 90);
      store.setStay('c', 60, 60);
      expect(store.draft.stayOv, {'a': 90});
      store.remove('a');
      expect(store.draft.stayOv, isEmpty);
      expect(store.draft.placeIds, ['d', 'c', 'b']);
      expect(jsonDecode(prefs.getString('oreum-course-draft')!)['placeIds'], [
        'd',
        'c',
        'b',
      ]);
    });

    test('replace and clear reset stay overrides and planId', () {
      store.write(
        store.draft.copyWith(placeIds: ['a'], stayOv: {'a': 30}, planId: 'p'),
      );
      store.replace(['b', 'b', 'c']);
      expect(store.draft.placeIds, ['b', 'c']);
      expect(store.draft.stayOv, isEmpty);
      expect(store.draft.planId, isNull);
      store.write(store.draft.copyWith(planId: 'p'));
      store.clear();
      expect(store.draft.placeIds, isEmpty);
      expect(store.draft.planId, isNull);
    });

    test(
      'loadCourse is a union and keeps planId only when nothing was added',
      () {
        store.write(store.draft.copyWith(placeIds: ['a', 'b'], planId: 'p'));
        store.loadCourse(['b']);
        expect(store.draft.planId, 'p');
        store.loadCourse([
          'c',
          'a',
        ], (d) => d.copyWith(startDate: '2026-12-01'));
        expect(store.draft.placeIds, ['a', 'b', 'c']);
        expect(store.draft.planId, isNull);
        expect(store.draft.startDate, '2026-12-01');
        store.applyTheme(['d'], '나만의 테마');
        expect(store.draft.name, '나만의 테마');
        store.applyTheme(['e'], '다른 이름');
        expect(store.draft.name, '나만의 테마');
      },
    );

    test('load(plan) restores Hub places then shows the plan draft', () async {
      final place = CoursePlace(
        id: hubId,
        name: '검증오름',
        lat: 33.4,
        lon: 126.5,
        cat: CourseCat.heal,
        zone: 'JC',
      );
      final plan = SavedPlan(
        id: 'plan-1',
        name: '저장 코스',
        savedAt: 0,
        draft: CourseDraft.parse({
          'placeIds': [hubId],
        }),
        places: [place],
      );
      await store.load(plan);
      expect(store.draft.name, '저장 코스');
      expect(store.draft.planId, 'plan-1');
      expect(store.hubPlaces!.value.single.id, hubId);
    });

    test('reads a stored draft on start', () async {
      SharedPreferences.setMockInitialValues({
        'oreum-course-draft': jsonEncode({
          'placeIds': ['x'],
          'wide': 'air',
        }),
      });
      final s = CourseDraftStore(await SharedPreferences.getInstance());
      expect(s.draft.placeIds, ['x']);
    });
  });

  test('planKey ignores name/planId and sorts overrides', () {
    final a = CourseDraft.parse({
      'placeIds': ['a'],
      'stayOv': {'b': 30, 'a': 20},
      'name': 'A',
    });
    final b = CourseDraft.parse({
      'placeIds': ['a'],
      'stayOv': {'a': 20, 'b': 30},
      'name': 'B',
      'planId': 'x',
    });
    expect(a.planKey, b.planKey);
    expect(jsonDecode(a.planKey)['ov'], [
      ['a', 20],
      ['b', 30],
    ]);
  });

  test('BookmarksStore toggles and persists oreum-course-marks', () async {
    SharedPreferences.setMockInitialValues({
      'oreum-course-marks': jsonEncode(['a', 1]),
    });
    final prefs = await SharedPreferences.getInstance();
    final marks = BookmarksStore(prefs);
    expect(marks.value, ['a']);
    marks.toggle('b');
    marks.toggle('a');
    expect(marks.value, ['b']);
    expect(jsonDecode(prefs.getString('oreum-course-marks')!), ['b']);
  });
}
