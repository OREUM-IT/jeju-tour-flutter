// The whole app with a real AuthController: sign-in returns to 생성된 일정
// (AccountReturn.courseSave → openCourse(itinerary)), and switching members
// clears the open builder's draft and plan list (store.ts subscribeAuth).
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/app/app.dart';
import 'package:jeju_tour_flutter/app/intents.dart';
import 'package:jeju_tour_flutter/app/legacy.dart';
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/app/router.dart';
import 'package:jeju_tour_flutter/auth/account_return.dart';
import 'package:jeju_tour_flutter/auth/auth_providers.dart';
import 'package:jeju_tour_flutter/core/api.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/core/kst.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:jeju_tour_flutter/features/course/assistant_view.dart';
import 'package:jeju_tour_flutter/features/course/course_page.dart';
import 'package:jeju_tour_flutter/features/course/course_tab.dart';
import 'package:jeju_tour_flutter/features/course/engine/road_queue.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'harness.dart';

Map<String, dynamic> _session(String id) => {
  'access_token': 'token-$id',
  'token_type': 'bearer',
  'expires_in': 3600,
  'expires_at':
      DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
      1000,
  'refresh_token': 'refresh-$id',
  'user': {
    'id': id,
    'aud': 'authenticated',
    'created_at': '2026-11-01T00:00:00Z',
    'app_metadata': {'providers': <String>[]},
    'user_metadata': {},
    'identities': [],
  },
};

/// m1 has one saved plan; everyone else has none.
Object? _plans(http.Request r) {
  if (r.method != 'GET' || !r.url.path.endsWith('/course/plans')) return null;
  if (r.headers['Authorization'] != 'Bearer token-m1') return [];
  return [
    {
      'id': '0f8fad5b-d9cb-469f-a165-70867728950e',
      'name': '지난 여행',
      'savedAt': 1,
      'draft': {
        'placeIds': ['p1', 'p3'],
      },
    },
  ];
}

void main() {
  setUp(() {
    resetCourseLastTab();
    resetAssistantHistory();
    RoadLegs.resetShared();
  });

  testWidgets(
    'sign-in opens 생성된 일정; a member switch clears the draft and plans',
    (tester) async {
      tester.view.physicalSize = const Size(360, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues(draftPrefs(ids: ['p1', 'p3']));
      final preferences = await SharedPreferences.getInstance();
      final auth = GoTrueClient(
        url: '${ApiConfig.supabaseUrl}/auth/v1',
        headers: {'apikey': ApiConfig.supabasePublishableKey},
        httpClient: MockClient((_) async => http.Response(jsonEncode({}), 200)),
        asyncStorage: _MemoryPkce(),
        autoRefreshToken: false,
      );
      final legacy = OreumApi(client: courseHttp());
      addTearDown(legacy.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(preferences),
            apiClientProvider.overrideWithValue(
              ApiClient(client: courseHttp(respond: _plans)),
            ),
            legacyApiProvider.overrideWithValue(legacy),
            initialLocationProvider.overrideWithValue('/home'),
            goTrueClientProvider.overrideWithValue(auth),
          ],
          child: const OreumApp(listenAppLinks: false),
        ),
      );
      await settle(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(OreumApp)),
      );

      // 로그인하고 저장 계속하기 → account page → signed in → 생성된 일정.
      container.read(accountReturnProvider).remember(AccountReturn.courseSave);
      await auth.setInitialSession(jsonEncode(_session('m1')));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      expect(container.read(authControllerProvider).userId, 'm1');
      container.read(appIntentsProvider).signedIn();
      await settle(tester);
      await tester.pump(const Duration(seconds: 5));
      await settle(tester);
      final page = tester.state<CoursePageState>(find.byType(CoursePage));
      expect(page.tab, CourseTab.itinerary);
      final view = tester.widget<CourseTabView>(find.byType(CourseTabView));
      expect(view.mode, CourseTabMode.result);
      expect(view.ctx.draft.placeIds, ['p1', 'p3']);
      expect(view.ctx.plans.plans.map((p) => p.name), ['지난 여행']);

      // Another member signs in on this device: EMPTY_DRAFT, no m1 plans.
      await auth.setInitialSession(jsonEncode(_session('m2')));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await settle(tester);
      expect(container.read(authControllerProvider).userId, 'm2');
      expect(container.read(courseDraftProvider).draft.placeIds, isEmpty);
      final after = tester.widget<CourseTabView>(find.byType(CourseTabView));
      expect(after.ctx.draft.placeIds, isEmpty);
      expect(after.ctx.draft.startDate, isNot(Kst.today()));
      expect(after.ctx.plans.plans, isEmpty);
      expect(find.textContaining('지난 여행'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 4));
    },
  );
}

/// In-memory PKCE storage for the test GoTrueClient.
class _MemoryPkce extends GotrueAsyncStorage {
  final _m = <String, String>{};
  @override
  Future<String?> getItem({required String key}) async => _m[key];
  @override
  Future<void> removeItem({required String key}) async => _m.remove(key);
  @override
  Future<void> setItem({required String key, required String value}) async =>
      _m[key] = value;
}
