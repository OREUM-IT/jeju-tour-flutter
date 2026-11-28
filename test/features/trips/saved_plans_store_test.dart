import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/app/saved_plans.dart';
import 'package:jeju_tour_flutter/models/course_draft.dart';
import 'package:jeju_tour_flutter/models/json.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../account/wp9_harness.dart';

class FakeLegacy implements LegacyTripItems {
  FakeLegacy(this.items);
  final List<({String id, String title, JsonMap plan})> items;
  final removed = <String>[];
  @override
  List<({String id, String title, JsonMap plan})> plans() => [
    for (final i in items)
      if (!removed.contains(i.id)) i,
  ];
  @override
  Future<void> remove(String id) async => removed.add(id);
}

const legacyPlan = {
  'id': 'legacy-1',
  'name': '예전 코스',
  'savedAt': 1700000000000,
  'draft': {
    'placeIds': ['p1', 'p2'],
    'startDate': '2026-12-01',
    'endDate': '2026-12-02',
  },
};

Future<(SavedPlansStore, MockBackend, FakeAuth, FakeLegacy, SharedPreferences)>
make({
  List<MockRoute> routes = const [],
  Map<String, Object> prefs = const {},
  FakeLegacy? legacy,
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final p = await SharedPreferences.getInstance();
  final b = MockBackend([...routes]);
  final auth = FakeAuth(user: 'member-1');
  final l = legacy ?? FakeLegacy([]);
  final api = ApiClient(
    client: b.client(),
    baseUri: Uri.parse('https://www.oreumit.com/api/'),
  );
  final s = SavedPlansStore(api, auth, prefs: p, legacyItems: l);
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(const Duration(milliseconds: 20));
  return (s, b, auth, l, p);
}

void main() {
  test('refresh reads the member plans with the Bearer', () async {
    final (s, b, _, _, _) = await make(
      routes: [
        (r) => r.method == 'GET' && r.path == '/course/plans'
            ? ok([
                {
                  'id': 'a',
                  'name': '서귀포 2박',
                  'savedAt': 1,
                  'draft': {
                    'placeIds': ['x'],
                  },
                  'places': [],
                },
              ])
            : null,
      ],
    );
    expect(s.loading, isFalse);
    expect(s.plans.single.name, '서귀포 2박');
    expect(s.plans.single.cloud, isTrue);
    expect(
      b.where('GET', '/course/plans').first.headers['Authorization'],
      'Bearer token-member-1',
    );
  });

  test('legacy import never overwrites (migrate:true) and keeps local plans '
      'until the server accepted them', () async {
    var fail = true;
    final legacy = FakeLegacy([
      (
        id: 'old-hike',
        title: '한라산 1박',
        plan: {
          'product': {'nights': 1},
          'request': {'startDate': '2026-12-01'},
          'summary': {'title': '한라산 1박', 'highlights': <Object?>[]},
        },
      ),
      // The old builder's buildCourse() output (kind 'plan', no request):
      // stays on the device — the web 내 여행 would break on it.
      (
        id: 'old-course',
        title: '예전 빌더 코스',
        plan: {
          'planId': 'x',
          'product': {'label': '2박 3일'},
          'summary': {'title': '예전 빌더 코스', 'totalDriveKm': 40},
          'days': <Object?>[],
        },
      ),
    ]);
    final (s, b, _, l, prefs) = await make(
      prefs: {
        SavedPlansStore.legacyKey: jsonEncode([legacyPlan]),
      },
      legacy: legacy,
      routes: [
        (r) => r.method == 'PUT' && fail
            ? jsonResponse({'success': false, 'message': '서버 오류'}, 503)
            : null,
      ],
    );
    expect(s.legacyCount, 2);
    expect(s.legacyCourseCount, 1);
    expect(s.legacyHikeCount, 1);
    await s.importLegacy();
    expect(s.error, '기존 코스를 가져오지 못했습니다. 다시 시도해 주세요.');
    // Nothing was removed after the failure.
    expect(prefs.getString(SavedPlansStore.legacyKey), isNotNull);
    expect(l.removed, isEmpty);
    expect(b.where('POST', '/products'), isEmpty);

    fail = false;
    await s.importLegacy();
    expect(s.error, isNull);
    final put = b.where('PUT', '/course/plans/legacy-1').last.body as Map;
    expect(put['migrate'], isTrue);
    expect(put['cloud'], isTrue);
    expect(put['name'], '예전 코스');
    expect(asMap(put['draft'])['placeIds'], ['p1', 'p2']);
    final post = b.where('POST', '/products').single.body as Map;
    expect(post['title'], '한라산 1박');
    expect(asMap(post['plan'])['product'], {'nights': 1});
    expect(l.removed, ['old-hike']);
    expect(
      [for (final p in b.where('POST', '/products')) asMap(p.body)['title']],
      ['한라산 1박'],
    );
    expect(prefs.getString(SavedPlansStore.legacyKey), isNull);
    expect(s.legacyCount, 0);
  });

  test('the two device imports run on their own', () async {
    final legacy = FakeLegacy([
      (
        id: 'old-hike',
        title: '한라산 1박',
        plan: {
          'product': {'nights': 1},
          'request': {'startDate': '2026-12-01'},
          'summary': {'title': '한라산 1박', 'highlights': <Object?>[]},
        },
      ),
    ]);
    final (s, b, _, l, prefs) = await make(
      prefs: {
        SavedPlansStore.legacyKey: jsonEncode([legacyPlan]),
      },
      legacy: legacy,
    );
    await s.importLegacy(coursePlans: false);
    expect(l.removed, ['old-hike']);
    expect(b.where('PUT', '/course/plans/legacy-1'), isEmpty);
    expect(s.legacyCourseCount, 1);
    await s.importLegacy(hikePlans: false);
    expect(b.where('PUT', '/course/plans/legacy-1'), isNotEmpty);
    expect(prefs.getString(SavedPlansStore.legacyKey), isNull);
  });

  test('remove deletes on the server and drops the row', () async {
    final (s, b, _, _, _) = await make(
      routes: [
        (r) => r.method == 'GET' && r.path == '/course/plans'
            ? ok([
                {'id': 'z', 'name': 'Z', 'savedAt': 1, 'draft': {}},
              ])
            : null,
      ],
    );
    expect(s.plans, hasLength(1));
    await s.remove('z');
    expect(b.where('DELETE', '/course/plans/z'), hasLength(1));
    expect(s.plans, isEmpty);
  });

  test('an account switch clears the list', () async {
    final (s, _, auth, _, _) = await make(
      routes: [
        (r) => r.method == 'GET' && r.path == '/course/plans'
            ? ok([
                {'id': 'z', 'name': 'Z', 'savedAt': 1, 'draft': {}},
              ])
            : null,
      ],
    );
    expect(s.plans, hasLength(1));
    auth.signOutNow();
    expect(s.plans, isEmpty);
    expect(s.signedIn, isFalse);
  });

  test('overwrite keeps the id and name and PUTs the new draft', () async {
    final (s, b, _, _, _) = await make(
      routes: [
        (r) => r.method == 'GET' && r.path == '/course/plans'
            ? ok([
                {
                  'id': 'z',
                  'name': '서귀포 2박',
                  'savedAt': 1,
                  'draft': {
                    'placeIds': ['a'],
                  },
                },
              ])
            : null,
        (r) => r.method == 'PUT' ? ok(null) : null,
      ],
    );
    await s.overwrite(
      'z',
      const CourseDraft(placeIds: ['b', 'c'], name: '새 이름', planId: 'z'),
    );
    final put = b.where('PUT', '/course/plans/z').single.body as Map;
    expect(put['name'], '서귀포 2박');
    expect(put['cloud'], isTrue);
    expect(asMap(put['draft'])['placeIds'], ['b', 'c']);
    expect(asMap(put['draft'])['name'], '서귀포 2박');
    expect(asMap(put['draft'])['planId'], isNull);
    expect(s.plans.single.id, 'z');
    expect(s.plans.single.draft.placeIds, ['b', 'c']);
    expect(s.plans.single.savedAt, greaterThan(1));
    await expectLater(
      s.overwrite('missing', const CourseDraft(placeIds: [])),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          '저장된 코스를 찾을 수 없습니다.',
        ),
      ),
    );
  });
}
