import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/core/kst.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:jeju_tour_flutter/features/course/course_page.dart';
import 'package:jeju_tour_flutter/stores/saved_plans_store.dart';
import 'package:jeju_tour_flutter/features/course/entry.dart';
import 'package:jeju_tour_flutter/theme/app_theme.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, Object?> _p(
  String id,
  String name,
  double lat,
  double lon, {
  String cat = 'sea',
  String zone = 'JC',
  int stay = 60,
  int? popRank,
  bool indoor = false,
  List<String> badges = const [],
  String? hours,
}) => {
  'id': id,
  'name': name,
  'lat': lat,
  'lon': lon,
  'cat': cat,
  'zone': zone,
  'stay': stay,
  'auto': cat != 'stay',
  'popRank': popRank,
  'indoor': indoor,
  'badges': badges,
  'hours': hours,
  'open': cat == 'art' ? 600 : null,
  'close': cat == 'art' ? 1080 : null,
};

final fixturePlaces = [
  _p(
    'p1',
    '용두암',
    33.5165,
    126.5119,
    popRank: 3,
    badges: ['k100'],
    hours: '상시 개방',
  ),
  _p('p2', '동문재래시장', 33.5121, 126.5280, cat: 'food', popRank: 5),
  _p('p3', '함덕해수욕장', 33.5430, 126.6697, zone: 'NE', popRank: 2),
  _p(
    'p4',
    '성산일출봉',
    33.4581,
    126.9425,
    zone: 'E',
    popRank: 1,
    badges: ['unesco'],
  ),
  _p('p5', '제주도립미술관', 33.4524, 126.4893, cat: 'art', indoor: true, popRank: 20),
  _p('p6', '천지연폭포', 33.2468, 126.5544, zone: 'S', popRank: 4),
  _p('p7', '한라수목원', 33.4697, 126.4930, cat: 'heal', popRank: 15),
  _p('p8', '협재해수욕장', 33.3940, 126.2397, zone: 'W', popRank: 6),
  _p('p9', '카멜리아힐', 33.2898, 126.3700, cat: 'heal', zone: 'W2', popRank: 9),
  _p('p10', '우도', 33.5060, 126.9530, zone: 'E', popRank: 7),
  _p('s1', '제주시 호텔', 33.4996, 126.5312, cat: 'stay', stay: 0),
  _p('s2', '서귀포 리조트', 33.2500, 126.5600, cat: 'stay', stay: 0, zone: 'S'),
];

Map<String, Object?> _wx(String date) => {
  'code': 61,
  'tmin': 8,
  'tmax': 14,
  'rain': 7.5,
  'prob': 70,
  'wind': 5,
  'gust': 9,
  'snow': 0,
  'src': 'kma+open-meteo',
};

Object? fixtureFor(http.Request r) {
  final path = r.url.path.replaceFirst('/api', '');
  final today = Kst.today();
  if (path == '/course/places') {
    return {
      'generated': '2026-11-27',
      'count': fixturePlaces.length,
      'byCat': {'sea': 5},
      'places': fixturePlaces,
    };
  }
  if (path == '/weather') {
    final days = {
      for (var i = 0; i < 5; i++) Kst.addDays(today, i): _wx(today),
    };
    return {
      'summit': days,
      'zones': {
        'JC': days,
        'NE': days,
        'E': days,
        'S': days,
        'W': days,
        'W2': days,
      },
    };
  }
  if (path == '/course/crowd') {
    return {
      'ok': true,
      'start': today,
      'places': {
        'p1': [80, 80, 20, 20, 20],
        'p3': [10, 10, 10, 10, 10],
      },
    };
  }
  if (path.startsWith('/course/catalogue/')) {
    return {
      'configured': true,
      'status': 'ok',
      'complete': true,
      'places': [],
      'unlocated': [],
    };
  }
  if (path == '/course/leg') {
    return {'km': 4.2, 'min': 9, 'path': [], 'provider': 'osrm'};
  }
  if (path.startsWith('/course/public-data/place/')) {
    return {
      'records': [],
      'sources': [],
      'tips': ['주차장이 좁아요'],
    };
  }
  if (path == '/course/public-data') {
    return {'records': [], 'sources': [], 'total': 0};
  }
  if (path.startsWith('/course/hub/')) {
    return {
      'status': 'ok',
      'complete': true,
      'records': [],
      'source': {'title': '오름'},
    };
  }
  if (path == '/course/plans') return [];
  if (path == '/assistant') {
    return {
      'reply': '동쪽 바다 코스를 짰어요.',
      'engine': 'gemini',
      'places': [
        {'id': 'p4', 'name': '성산일출봉', 'reason': '일출 명소'},
      ],
      'action': {
        'type': 'replace',
        'placeIds': ['p4', 'p10'],
        'startDate': Kst.addDays(today, 3),
        'endDate': Kst.addDays(today, 4),
      },
    };
  }
  return {};
}

/// A per-test answer; null falls back to [fixtureFor].
typedef CourseRespond = Object? Function(http.Request r);

MockClient courseHttp({List<http.Request>? log, CourseRespond? respond}) =>
    MockClient((r) async {
      log?.add(r);
      return http.Response(
        jsonEncode({
          'success': true,
          'data': respond?.call(r) ?? fixtureFor(r),
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

/// Pumps the course builder at [width] on [tab].
Future<void> pumpCourse(
  WidgetTester tester, {
  required double width,
  double height = 900,
  CourseTab tab = CourseTab.course,
  Map<String, Object> prefs = const {},
  List<http.Request>? log,
  MemberSession? session,
  CourseRespond? respond,
  List<Override> overrides = const [],
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues(prefs);
  final preferences = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        apiClientProvider.overrideWithValue(
          ApiClient(
            client: courseHttp(log: log, respond: respond),
          ),
        ),
        ...overrides,
      ],
      child: MaterialApp(
        theme: buildOreumTheme(ThemeChoice.light),
        home: Scaffold(
          body: session == null
              ? CourseEntry(request: CourseRequest(tab: tab, nonce: 1))
              : CoursePage(
                  request: CourseRequest(tab: tab, nonce: 1),
                  session: session,
                ),
        ),
      ),
    ),
  );
  await settle(tester);
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    // Real time for background JSON parsing (compute) and the mock client.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> unpump(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 4));
}

/// A draft with places and a 2-day trip starting today.
Map<String, Object> draftPrefs({
  List<String> ids = const ['p1', 'p3', 'p5', 'p7', 's1'],
}) {
  final today = Kst.today();
  return {
    'oreum-course-draft': jsonEncode({
      'placeIds': ids,
      'startDate': today,
      'endDate': Kst.addDays(today, 1),
    }),
  };
}
