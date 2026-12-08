// Opening 나의 제주 여행 테마 (the questionnaire) over the 테마 screen:
// _ThemeQuizState.initState asks the shared course catalogue to load while
// the modal's widgets are building. When that starts a request — the last
// one failed, or the catalogue is older than its 10 minutes — the store used
// to tell its listeners at once, and the 테마 screen's own listener
// (PlacesBuilder's ValueListenableBuilder, outside the modal being built)
// was marked in the middle of that build: 'setState() or markNeedsBuild()
// called during build'. The web has no such case (React defers a store
// change sent during render).
//
// The width does not decide it (the bottom sheet below 640 px and the dialog
// from 640 px mount the quiz the same way); the state of the catalogue does.
// On the app harness's own HTTP fake the request never ends inside a widget
// test (its body is parsed with compute()), so the catalogue stays "in
// flight" and nothing is announced: those cases are the controls here.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/app/app.dart';
import 'package:jeju_tour_flutter/app/router.dart';
import 'package:jeju_tour_flutter/app/shell_state.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/core/cache/memo_store.dart';
import 'package:jeju_tour_flutter/data/places_repository.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:jeju_tour_flutter/features/questionnaire/ui/theme_quiz.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_harness.dart';

const sizes = [Size(360, 640), Size(390, 844), Size(1280, 900)];

CoursePlace place(int i) => CoursePlace(
  id: 'sea-$i',
  name: '장소 $i',
  lat: 33.4,
  lon: 126.5,
  cat: CourseCat.sea,
  zone: 'JC',
  auto: true,
);

/// GET /api/course/places answered in the test: request 1 fails when
/// [failFirst], otherwise request n answers n + 1 places (2, then 3 …).
class FakePlaces implements PlacesRepository {
  FakePlaces({this.failFirst = false});
  final bool failFirst;
  int requests = 0;
  DateTime now = DateTime(2026, 5, 1, 9);

  @override
  late final MemoStore<CoursePlaces> store = MemoStore<CoursePlaces>(
    () async {
      final n = ++requests;
      if (failFirst && n == 1) throw ApiException('x', status: 500);
      final places = [for (var i = 0; i <= n; i++) place(i)];
      return CoursePlaces(
        generated: 'test',
        count: places.length,
        byCat: const {},
        places: places,
      );
    },
    ttl: PlacesRepository.ttl,
    clock: () => now,
  );

  @override
  Future<CoursePlaces> get({bool force = false}) => store.get(force: force);
  @override
  void load({bool force = false}) => store.load(force: force);
}

/// The whole app at [size] on [location] with [places] as its catalogue.
Future<void> start(
  WidgetTester tester,
  FakePlaces places,
  Size size,
  String location,
) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        apiClientProvider.overrideWithValue(
          ApiClient(
            client: mockHttp(),
            cookies: CommunityCookieJar(storage: MemorySecretStorage()),
          ),
        ),
        placesRepositoryProvider.overrideWithValue(places),
        initialLocationProvider.overrideWithValue(location),
      ],
      child: const OreumApp(listenAppLinks: false),
    ),
  );
  await tester.pumpAndSettle();
}

/// 전체 장소 on the 테마 screen under the modal — the listener that was
/// marked during the modal's build.
Finder allPlaces(int n) => find.text('$n곳');

Future<void> openFromCard(WidgetTester tester) async {
  expect(find.byType(ThemeQuiz), findsNothing);
  await tester.tap(find.text('맞춤 여행 설문'));
  await tester.pumpAndSettle();
}

void main() {
  // /theme and /theme?quiz=1 are deep starts: no intro, no welcome modal.
  setUp(() => ShellState.resetForTest(deep: true));
  tearDown(ShellState.resetForTest);

  for (final size in sizes) {
    final at = '${size.width.round()}x${size.height.round()}';

    group('the questionnaire at $at', () {
      testWidgets('started on /theme?quiz=1 after the catalogue request '
          'failed: opens without an error and asks once more', (tester) async {
        final places = FakePlaces(failFirst: true);
        await start(tester, places, size, '/theme?quiz=1');
        expect(tester.takeException(), isNull);
        expect(find.byType(ThemeQuiz), findsOneWidget);
        // The 테마 screen's request and the questionnaire's, no third.
        expect(places.requests, 2);
        expect(places.store.value.error, isNull);
        expect(places.store.value.loading, isFalse);
        expect(places.store.data!.places, hasLength(3));
        expect(allPlaces(3), findsOneWidget);
        await unpumpApp(tester);
      });

      testWidgets('opened from the 맞춤 여행 설문 card after the catalogue '
          'request failed: opens without an error and asks once more', (
        tester,
      ) async {
        final places = FakePlaces(failFirst: true);
        await start(tester, places, size, '/theme');
        expect(places.requests, 1);
        expect(places.store.value.error, isNotNull);
        await openFromCard(tester);
        expect(tester.takeException(), isNull);
        expect(find.byType(ThemeQuiz), findsOneWidget);
        expect(places.requests, 2);
        expect(places.store.data!.places, hasLength(3));
        expect(allPlaces(3), findsOneWidget);
        await unpumpApp(tester);
      });

      testWidgets('opened from the card with a catalogue older than 10 '
          'minutes: opens without an error, loads it again once and the 테마 '
          'screen below shows the new list', (tester) async {
        final places = FakePlaces();
        await start(tester, places, size, '/theme');
        expect(places.requests, 1);
        expect(allPlaces(2), findsOneWidget);
        places.now = places.now.add(PlacesRepository.ttl);
        await openFromCard(tester);
        expect(tester.takeException(), isNull);
        expect(find.byType(ThemeQuiz), findsOneWidget);
        expect(places.requests, 2);
        expect(places.store.data!.places, hasLength(3));
        expect(allPlaces(2), findsNothing);
        expect(allPlaces(3), findsOneWidget);
        await unpumpApp(tester);
      });

      // Controls: nothing to load when the questionnaire mounts.
      testWidgets('started on /theme?quiz=1 with a catalogue that loads: '
          'one request', (tester) async {
        final places = FakePlaces();
        await start(tester, places, size, '/theme?quiz=1');
        expect(tester.takeException(), isNull);
        expect(find.byType(ThemeQuiz), findsOneWidget);
        expect(places.requests, 1);
        expect(allPlaces(2), findsOneWidget);
        await unpumpApp(tester);
      });

      testWidgets('opened from the card with a fresh catalogue: no second '
          'request', (tester) async {
        final places = FakePlaces();
        await start(tester, places, size, '/theme');
        places.now = places.now.add(
          PlacesRepository.ttl - const Duration(seconds: 1),
        );
        await openFromCard(tester);
        expect(tester.takeException(), isNull);
        expect(find.byType(ThemeQuiz), findsOneWidget);
        expect(places.requests, 1);
        expect(allPlaces(2), findsOneWidget);
        await unpumpApp(tester);
      });

      // The app's own repository over fake HTTP (test/app/app_harness.dart).
      for (final (location, card) in [
        ('/theme?quiz=1', false),
        ('/theme', true),
      ]) {
        final how = card ? 'opened from the card' : 'started on $location';
        testWidgets('$how while the request is in flight (the harness '
            'server): no error, one request', (tester) async {
          final asked = <String>[];
          await pumpApp(
            tester,
            width: size.width,
            height: size.height,
            location: location,
            client: MockClient((request) {
              asked.add(request.url.path);
              return mockHttp().get(request.url);
            }),
          );
          await tester.pumpAndSettle();
          if (card) await openFromCard(tester);
          expect(tester.takeException(), isNull);
          expect(find.byType(ThemeQuiz), findsOneWidget);
          expect(
            asked.where((p) => p.endsWith('/course/places')),
            hasLength(1),
          );
          await unpumpApp(tester);
        });

        testWidgets('$how with no connection: no error, the questionnaire '
            'asks for the catalogue once more', (tester) async {
          final asked = <String>[];
          await pumpApp(
            tester,
            width: size.width,
            height: size.height,
            location: location,
            client: MockClient((request) {
              asked.add(request.url.path);
              if (request.url.path.endsWith('/course/places')) {
                throw http.ClientException('offline', request.url);
              }
              return mockHttp().get(request.url);
            }),
          );
          await tester.pumpAndSettle();
          if (card) await openFromCard(tester);
          expect(tester.takeException(), isNull);
          expect(find.byType(ThemeQuiz), findsOneWidget);
          expect(
            asked.where((p) => p.endsWith('/course/places')),
            hasLength(2),
          );
          await unpumpApp(tester);
        });
      }
    });
  }
}
