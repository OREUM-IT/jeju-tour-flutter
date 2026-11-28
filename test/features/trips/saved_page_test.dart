import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/trips/entry.dart';
import 'package:jeju_tour_flutter/features/trips/saved_page.dart';
import 'package:jeju_tour_flutter/features/hike/entry.dart' show planPlacements;
import 'package:jeju_tour_flutter/features/trips/saved_review.dart';
import 'package:jeju_tour_flutter/models/course_draft.dart';
import 'package:jeju_tour_flutter/models/plan.dart';

import '../account/wp9_harness.dart';

final product = {
  'id': 7,
  'title': '한라산 백록담 1박 2일',
  'createdAt': '2026-11-20T00:00:00Z',
  'product': {'nights': 1, 'label': '1박 2일', 'days': 2},
  'request': {
    'startDate': '2026-12-05',
    'transport': 'rent',
    'pace': 'normal',
    'hub': 'airport',
  },
  'summary': {
    'hikeLabel': '성판악 → 백록담',
    'hikeDay': 2,
    'totalDriveKm': 84,
    'highlights': ['성산일출봉', '백록담'],
  },
};

Map<String, dynamic> planJson() => {
  'product': {'nights': 1, 'label': '1박 2일', 'days': 2},
  'request': {'startDate': '2026-12-05', 'transport': 'rent', 'pace': 'normal'},
  'hub': {'name': '제주국제공항', 'lat': 33.5, 'lon': 126.49},
  'summary': {'title': '한라산'},
  'days': [
    {
      'day': 1,
      'date': '2026-12-05',
      'title': '도착과 동쪽 바다',
      'km': 42,
      'isHike': false,
      'steps': [
        {'type': 'arrive', 'title': '제주공항 도착', 'time': '10:00'},
        {
          'type': 'place',
          'title': '성산일출봉',
          'time': '12:00',
          'place': {'name': '성산일출봉', 'lat': 33.46, 'lon': 126.94},
          'challenge': {'stage': 'zero'},
        },
      ],
    },
    {
      'day': 2,
      'date': '2026-12-06',
      'title': '백록담 산행',
      'km': 42,
      'isHike': true,
      'steps': [
        {
          'type': 'hike',
          'title': '성판악 → 백록담',
          'time': '07:00',
          'challenge': {'stage': 'p1947'},
        },
      ],
    },
  ],
};

MockBackend tripsBackend() => MockBackend([
  (r) => r.method == 'GET' && r.path == '/course/plans'
      ? ok([
          {
            'id': 'plan-1',
            'name': '동쪽 바다 2박',
            'savedAt': 1764000000000,
            'draft': {
              'placeIds': ['a', 'b'],
              'startDate': '2026-12-01',
              'endDate': '2026-12-03',
            },
            'places': [],
          },
        ])
      : null,
  (r) => r.method == 'GET' && r.path == '/products' ? ok([product]) : null,
]);

void main() {
  testWidgets('signed out 내 여행 keeps a pending course-save banner', (
    tester,
  ) async {
    await pumpWp9(
      tester,
      const TripsEntry(reloadKey: 0),
      prefs: {
        'oreum-account-return': jsonEncode({
          'target': 'course-save',
          'at': DateTime.now().millisecondsSinceEpoch,
        }),
      },
    );
    await settle(tester);
    expect(find.text('로그인하면 만들던 일정으로 돌아갑니다.'), findsOneWidget);
    expect(find.text('일정으로 돌아가기'), findsOneWidget);
    expectClean(tester);
  });

  testWidgets('signed out 내 여행 shows the account screen', (tester) async {
    await pumpWp9(tester, const TripsEntry(reloadKey: 0));
    await settle(tester);
    expect(find.text('로그인'), findsWidgets);
    expect(
      find.text('같은 계정으로 로그인하면 다른 기기에서도 내 여행을 이어 볼 수 있어요.'),
      findsOneWidget,
    );
    expectClean(tester);
  });

  for (final width in [360.0, 1280.0]) {
    testWidgets('signed-in 내 여행 fits at $width', (tester) async {
      final h = await pumpWp9(
        tester,
        const TripsEntry(reloadKey: 1),
        width: width,
        auth: FakeAuth(user: 'm-1'),
        backend: tripsBackend(),
      );
      await settle(tester, 20);
      expect(find.text('여행 일정과 티켓을 한곳에'), findsOneWidget);
      expect(find.text('동쪽 바다 2박'), findsOneWidget);
      expect(find.text('한라산 백록담 1박 2일'), findsOneWidget);
      expectClean(tester);

      // 다시 생성 → AppIntents.loadSaved(request, nights).
      final regen = width >= 768
          ? find.text('다시 생성')
          : find.bySemanticsLabel('한라산 백록담 1박 2일 다시 생성');
      await tapIn(tester, regen);
      await settle(tester);
      expect(h.intents.calls, contains('loadSaved'));
      final args = h.intents.args[h.intents.calls.indexOf('loadSaved')];
      expect((args[0] as PlanRequestEcho).startDate, '2026-12-05');
      expect(args[1], 1);

      // 티켓·예매 tab.
      await tapIn(tester, find.text('티켓·예매'));
      await settle(tester, 20);
      expect(find.text('내 티켓 보관함'), findsOneWidget);
      expect(find.text('제주 티켓·예약 둘러보기'), findsOneWidget);
      expectClean(tester);
    });
  }

  testWidgets('deleting a plan asks first, then calls DELETE', (tester) async {
    final b = tripsBackend();
    await pumpWp9(
      tester,
      const TripsEntry(reloadKey: 1),
      auth: FakeAuth(user: 'm-1'),
      backend: b,
    );
    await settle(tester, 20);
    await tapIn(tester, find.bySemanticsLabel('동쪽 바다 2박 삭제'));
    await settle(tester);
    expect(find.text('「동쪽 바다 2박」 플랜을 삭제할까요? 되돌릴 수 없어요.'), findsOneWidget);
    await tester.tap(find.text('삭제').last);
    await settle(tester);
    expect(b.where('DELETE', '/course/plans/plan-1'), hasLength(1));
    expect(find.text('동쪽 바다 2박'), findsNothing);
  });

  for (final width in [360.0, 1280.0]) {
    testWidgets('saved review regenerates a plan-less product at $width', (
      tester,
    ) async {
      var calls = 0;
      await pumpWp9(
        tester,
        SavedReview(item: SavedProduct(product), onBack: () {}, showMap: false),
        width: width,
        auth: FakeAuth(user: 'm-1'),
        overrides: [
          regeneratePlanProvider.overrideWithValue((request, nights) async {
            calls++;
            expect(nights, 1);
            return Plan(planJson());
          }),
        ],
      );
      await settle(tester, 20);
      expect(calls, 1);
      expect(find.text('한라산 백록담 1박 2일'), findsOneWidget);
      expect(find.text('2/5단계'), findsWidgets);
      expect(find.text('1일차'), findsWidgets);
      expect(find.text('전체 지도'), findsOneWidget);
      expectClean(tester);
      await tapIn(tester, find.text('전체 지도'));
      await settle(tester);
      expectClean(tester);
    });
  }

  test('plan nights and placements', () {
    const d = CourseDraft(startDate: '2026-12-01', endDate: '2026-12-03');
    expect(planNights(d, '2026-11-27'), 2);
    expect(planNights(const CourseDraft(), '2026-11-27'), 0);
    final p = planPlacements(Plan(planJson()));
    expect(p.keys.toSet(), {'zero', 'p1947'});
  });
}
