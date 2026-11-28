// The 지도 tab at 360 and 1280 with the real 2026-11-24 catalogue: no
// overflow, ≤ 401 place markers, Enter never runs the AI search (only the
// button does), editing the query clears the AI result, and a Hub place is
// stored in oreum-hub-places-v1 before its id enters the draft (a storage
// failure shows the message and adds nothing).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:jeju_tour_flutter/features/explore/entry.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';
import 'package:jeju_tour_flutter/stores/hub_places_store.dart';
import 'package:jeju_tour_flutter/ui/map/pins.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../place/harness.dart';

const hubId = 'hub-oreum-0123456789abcdef01234567';

Map<String, Object?> placesData() {
  final fx =
      jsonDecode(
            File(
              'test/features/explore/fixtures/places.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  return {
    'generated': fx['generated'],
    'count': (fx['places'] as List).length,
    'byCat': {},
    'places': fx['places'],
    'drama': fx['drama'],
  };
}

Map<String, Object?> catalogue(
  List<Object?> places, [
  List<Object?> unlocated = const [],
]) => {
  'configured': true,
  'status': 'ok',
  'complete': true,
  'source': {
    'id': 's',
    'title': '제주데이터허브',
    'url': 'https://jejudatahub.net',
    'rows': 1,
    'retrieved': '2026-11-24',
  },
  'fetchedAt': '2026-11-24T00:00:00Z',
  'places': places,
  'unlocated': unlocated,
};

FakeApi fakeApi() => FakeApi({
  '/course/places': placesData(),
  '/weather': {'summit': {}, 'zones': {}},
  '/course/catalogue/oreum': catalogue([
    placeJson(
      hubId,
      name: '테스트오름',
      cat: 'heal',
      lat: 33.366,
      lon: 126.357,
      zone: 'W',
      extra: {
        'kind': '오름',
        'hub': {
          'kind': 'oreum',
          'recordId': hubId,
          'address': '제주시 애월읍',
          'asOf': '2026-11-01',
          'facts': [],
        },
      },
    ),
  ]),
  '/course/catalogue/camping': catalogue([]),
  '/course/catalogue/charging': catalogue([]),
  '/course/catalogue/fuel': catalogue([]),
  '/course/catalogue/lodging': catalogue([], [
    {
      'id': 'hub-lodging-0123456789abcdef01234567',
      'kind': 'lodging',
      'name': '바다민박',
      'source': 's',
      'address': '제주시 조천읍 1',
      'asOf': '2026-11-01',
      'apiKind': 'lodging',
      'facts': [
        {'label': '자료상 영업 상태', 'value': '영업/정상'},
      ],
    },
  ]),
  '/course/search': {
    'q': '바다',
    'engine': 'gemini',
    'model': 'm',
    'summary': '바다가 보이는 곳',
    'intent': {
      'cats': ['sea'],
      'zones': ['E'],
      'indoor': false,
      'nature': true,
      'badges': [],
      'keywords': ['바다'],
      'exclude': [],
      'accessible': false,
      'popular': false,
      'openAtMin': null,
    },
    'results': [
      {'id': 'cur-18', 'reason': '바다 전망', 'score': 1},
      {'id': 'cur-16', 'reason': '', 'score': 0.5, 'semantic': true},
    ],
    'ms': 10,
    'cached': false,
  },
});

/// Fails like a full storage.
class FailingHubStore extends HubPlacesStore {
  FailingHubStore(super.prefs) : super(refresh: (p) => p);
  @override
  Future<void> retain(CoursePlace place) async =>
      throw StateError(HubPlacesStore.storageFull);
}

/// Records whether the id was already in the draft when retain ran.
class RecordingHubStore extends HubPlacesStore {
  RecordingHubStore(super.prefs) : super(refresh: (p) => p);
  bool Function(String id) inDraft = (_) => false;
  final seen = <String, bool>{};
  @override
  Future<void> retain(CoursePlace place) async {
    seen[place.id] = inDraft(place.id);
    await super.retain(place);
  }
}

Future<(FakeApi, ProviderContainer)> pumpTab(
  WidgetTester tester, {
  double width = 360,
  HubPlacesStore Function(SharedPreferences prefs)? hubStore,
}) async {
  setView(tester, width, 900);
  final api = fakeApi();
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = await pumpWithProviders(
    tester,
    api: api,
    preferences: prefs,
    overrides: [
      if (hubStore != null)
        hubPlacesStoreProvider.overrideWith((ref) => hubStore(prefs)),
    ],
    child: SingleChildScrollView(child: buildExploreMapTab()),
  );
  await settle(tester, rounds: 8);
  return (api, container);
}

int markerCount(WidgetTester tester) =>
    find.byType(PlacePin).evaluate().length +
    find.byType(ClusterBadge).evaluate().length;

void main() {
  for (final width in [360.0, 1280.0]) {
    testWidgets('tab at $width: layout, markers ≤ 401', (tester) async {
      await pumpTab(tester, width: width);
      expectNoOverflow(tester);
      expect(find.textContaining('장소 목록 · '), findsOneWidget);
      expect(find.textContaining('지도 '), findsWidgets);
      expect(markerCount(tester), greaterThan(0));
      expect(markerCount(tester), lessThanOrEqualTo(401));
      // 더보기 opens all category chips without overflow.
      await tester.tap(find.text('더보기').first);
      await tester.pump(const Duration(milliseconds: 300));
      expectNoOverflow(tester);
      // 드라마 배경 panel.
      await tester.tap(find.text('더보기').last);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('드라마 배경'));
      await settle(tester, rounds: 3);
      expectNoOverflow(tester);
      expect(find.textContaining('촬영지 '), findsWidgets);
      // List paging: 10 rows, then +60.
      final more = find.textContaining('더 보기(남은');
      await tester.scrollUntilVisible(
        more,
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(more);
      await tester.pump(const Duration(milliseconds: 300));
      expectNoOverflow(tester);
      await unpump(tester);
    });
  }

  testWidgets(
    'Enter does not run the AI search; the button does; editing clears it',
    (tester) async {
      final (api, _) = await pumpTab(tester);
      await tester.enterText(find.byType(TextField).first, '바다');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump(const Duration(milliseconds: 300));
      expect(api.count('/course/search'), 0);
      await tester.tap(find.text('AI 검색'));
      await settle(tester, rounds: 3);
      expect(api.count('/course/search'), 1);
      final body = jsonDecode(api.requests.last.body) as Map<String, dynamic>;
      expect(body, {'q': '바다', 'locale': 'ko'});
      expect(find.textContaining('검색 결과 · '), findsOneWidget);
      expect(find.text('바다가 보이는 곳'), findsOneWidget);
      expect(find.text('뜻이 비슷한 곳'), findsOneWidget);
      expectNoOverflow(tester);
      await tester.enterText(find.byType(TextField).first, '바다 ');
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('검색 결과 · '), findsNothing);
      expect(find.text('바다가 보이는 곳'), findsNothing);
      await unpump(tester);
    },
  );

  testWidgets('a Hub place is retained before its id enters the draft', (
    tester,
  ) async {
    final (_, container) = await pumpTab(
      tester,
      hubStore: RecordingHubStore.new,
    );
    final draft = container.read(courseDraftProvider);
    final store = container.read(hubPlacesStoreProvider) as RecordingHubStore;
    store.inDraft = draft.has;
    await tester.enterText(find.byType(TextField).first, '테스트오름');
    await tester.pump(const Duration(milliseconds: 300));
    final add = find.bySemanticsLabel('테스트오름 코스에 담기');
    await tester.scrollUntilVisible(
      add,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(add);
    await settle(tester, rounds: 2);
    expect(draft.has(hubId), isTrue);
    expect(store.seen[hubId], isFalse);
    expect(store.value.any((p) => p.id == hubId), isTrue);
    final prefs = container.read(sharedPreferencesProvider);
    expect(prefs.getString(HubPlacesStore.key), contains(hubId));
    await unpump(tester);
  });

  testWidgets(
    'a storage failure shows the message and does not add the place',
    (tester) async {
      final (_, container) = await pumpTab(
        tester,
        hubStore: FailingHubStore.new,
      );
      final draft = container.read(courseDraftProvider);
      await tester.enterText(find.byType(TextField).first, '테스트오름');
      await tester.pump(const Duration(milliseconds: 300));
      final add = find.bySemanticsLabel('테스트오름 코스에 담기');
      await tester.scrollUntilVisible(
        add,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(add);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(HubPlacesStore.storageFull), findsOneWidget);
      expect(draft.has(hubId), isFalse);
      await tester.pump(const Duration(seconds: 3));
      await unpump(tester);
    },
  );
}
