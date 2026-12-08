import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/features/challenge/cert_hub.dart';
import 'package:jeju_tour_flutter/features/challenge/checkin.dart';
import 'package:jeju_tour_flutter/features/challenge/evidence.dart';
import 'package:jeju_tour_flutter/features/challenge/models.dart';

import 'harness.dart';

final _meta = fixtureData('challenge/fixtures/meta.json');
final _targets = fixtureData('challenge/fixtures/targets.json');

Map<String, Object?> _session({
  int id = 7,
  String nickname = '한라지기',
  String status = 'active',
  String courseId = 't-seongpanak',
}) => {
  'id': id,
  'nickname': nickname,
  'courseId': courseId,
  'stage': 'p1947',
  'courseName': '성판악 탐방로',
  'demo': true,
  'status': status,
  'statusLabel': status == 'active' ? '진행 중' : '달성',
  'createdAt': '2026-11-27T00:00:00.000Z',
  'start': {
    'at': DateTime.now()
        .toUtc()
        .subtract(const Duration(minutes: 30))
        .toIso8601String(),
    'kst': '2026-11-27 09:00',
    'checks': [
      {'key': 'gps', 'label': 'GPS 위치', 'result': 'pass', 'detail': '지점에서 12m'},
    ],
    'result': 'demo',
    'distance_m': 12,
    'position': {'lat': 33.38, 'lon': 126.62, 'accuracy': 8, 'altitude': 750},
    'photoUrl': '/api/challenge/photos/1',
  },
  'end': null,
  'elapsedMin': null,
  'elapsedNow': 30,
  'badge': null,
  'limitWaived': false,
  'weather': [],
  'course': null,
};

const _checks422 = [
  {
    'key': 'gps',
    'label': 'GPS 위치',
    'result': 'fail',
    'detail': '인증 지점에서 2.3km 떨어져 있습니다',
  },
  {'key': 'acc', 'label': 'GPS 정확도', 'result': 'review', 'detail': '정확도 ±60m'},
  {'key': 'photo', 'label': '사진', 'result': 'pass', 'detail': '새 사진'},
  {'key': 'exif', 'label': '촬영 정보', 'result': 'info', 'detail': 'EXIF 없음'},
];

/// GET /records/access: the sessions this viewer started ([owned]).
Map<String, Object?> _access([List<int> owned = const []]) => ok({
  'admin': false,
  'certs': <int>[],
  'sessions': owned,
  'routes': <int>[],
});

/// Base route: meta, targets, empty lists; nothing is this viewer's.
(int, Object?) Function(String, String, Map<String, String>, Object?) base({
  List<Object?> sessions = const [],
  (int, Object?) Function(String m, String p, Object? b)? post,
}) => (m, p, q, b) {
  if (m == 'POST' && post != null) return post(m, p, b);
  return switch (p) {
    '/records/access' => (200, _access()),
    '/challenge/meta' => (200, ok(_meta)),
    '/certs/targets' => (200, ok(_targets)),
    '/certs' => (200, ok(<Object?>[])),
    '/challenge/sessions' => (200, ok(sessions)),
    '/challenge/hall' => (200, ok(<Object?>[])),
    _ when p.startsWith('/challenge/courses/') => (
      200,
      ok({'id': p.split('/').last, 'lines': <Object?>[]}),
    ),
    _ => (404, failEnv('없음')),
  };
};

void _hooks() {
  CheckinController.debugLocator = () async => GeoPos(
    lat: 33.3615,
    lon: 126.5357,
    accuracy: 6,
    altitude: 1940,
    time: DateTime.now().millisecondsSinceEpoch,
  );
  CheckinController.debugPicker = () async => Uint8List.fromList([1, 2, 3]);
  debugCompress = (b, s, q) async =>
      Uint8List.fromList(img.encodeJpg(img.Image(width: 4, height: 4)));
  addTearDown(() {
    CheckinController.debugLocator = null;
    CheckinController.debugPicker = null;
    debugCompress = null;
  });
}

Future<void> _scrollTo(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
}

Future<void> _fillAndSubmit(WidgetTester tester, String button) async {
  await _scrollTo(tester, find.text('위치 측정').first);
  await tester.tap(find.text('위치 측정').first);
  await settle(tester);
  await _scrollTo(tester, find.text('사진 선택').first);
  await tester.tap(find.text('사진 선택').first);
  await settle(tester);
  await _scrollTo(tester, find.text('닉네임·위치·사진을 오름잇 인증 서버에 전송합니다.').first);
  await tester.tap(find.text('닉네임·위치·사진을 오름잇 인증 서버에 전송합니다.').first);
  await tester.pump();
  await _scrollTo(tester, find.text(button));
  await tester.tap(find.text(button));
  await settle(tester);
}

void main() {
  for (final width in [360.0, 1280.0]) {
    testWidgets(
      'CertHub renders at $width without overflow; no admin buttons',
      (tester) async {
        _hooks();
        await pumpFeature(
          tester,
          const CertHub(),
          route: base(sessions: [_session(status: 'review', id: 9)]),
          width: width,
          prefs: const {'peak-nick': '한라지기'},
        );
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.text('0 to 1947 챌린지'), findsOneWidget);
        expect(find.text('내 진행 현황'), findsWidgets);
        expect(find.text('단계 인증'), findsOneWidget);
        // Hall of fame (fixed sample) and the weather claim tab.
        await _scrollTo(tester, find.text('명예의 전당').first);
        await tester.tap(find.text('명예의 전당').first);
        await settle(tester);
        expect(find.text('한라지기'), findsWidgets);
        expect(find.text('추격 대열'), findsOneWidget);
        await _scrollTo(tester, find.text('안전 하산 인증').first);
        await tester.tap(find.text('안전 하산 인증').first);
        await settle(tester);
        expect(find.text('날씨 증빙 제출'), findsOneWidget);
        // Single summit tab.
        await _scrollTo(tester, find.text('1947-Peak 단독 인증').first);
        await tester.tap(find.text('1947-Peak 단독 인증').first);
        await settle(tester);
        expect(find.text('인증 제출'), findsOneWidget);
        expect(tester.takeException(), isNull);
        for (final admin in ['승인', '반려', '삭제', '날씨 승인', '날씨 반려']) {
          expect(find.widgetWithText(InkWell, admin), findsNothing);
          expect(find.text(admin), findsNothing);
        }
      },
    );
  }

  testWidgets('422 start shows every check row and the message', (
    tester,
  ) async {
    _hooks();
    final log = await pumpFeature(
      tester,
      const CertHub(),
      prefs: const {'peak-nick': '한라지기'},
      route: base(
        post: (m, p, b) => p == '/challenge/start'
            ? (422, failEnv('출발점 인증 조건을 충족하지 못했습니다', {'checks': _checks422}))
            : (404, failEnv('x')),
      ),
    );
    await settle(tester);
    await _fillAndSubmit(tester, '출발 인증');
    final sent = log.lastWhere((s) => s.method == 'POST');
    expect(sent.url.path, '/api/challenge/start');
    final body = sent.body as Map;
    expect(body['nickname'], '한라지기');
    expect(body['courseId'], 't-seongpanak');
    expect(body['photo'], startsWith('data:image/jpeg;base64,'));
    for (final k in [
      'lat',
      'lon',
      'accuracy',
      'altitude',
      'gpsTime',
      'exif',
      'demo',
    ]) {
      expect(body.containsKey(k), isTrue, reason: k);
    }
    expect(find.text('출발점 인증 결과'), findsOneWidget);
    expect(find.text('출발점 인증 조건을 충족하지 못했습니다'), findsOneWidget);
    for (final r in ['통과', '검토', '불가', '참고']) {
      expect(find.text(r), findsOneWidget, reason: r);
    }
    expect(find.textContaining('인증 지점에서 2.3km 떨어져 있습니다'), findsOneWidget);
  });

  testWidgets(
    '409 start shows the existing session; finds own active session after start',
    (tester) async {
      _hooks();
      var started = false;
      final log = await pumpFeature(
        tester,
        const CertHub(),
        prefs: const {'peak-nick': '  한라지기  '},
        route: (m, p, q, b) {
          if (m == 'POST' && p == '/challenge/start') {
            started = true;
            return (
              409,
              failEnv('이미 진행 중인 도전이 있습니다 — 도착점에서 인증하세요', _session()),
            );
          }
          if (p == '/challenge/sessions') {
            return (200, ok(started ? [_session()] : <Object?>[]));
          }
          // The 409 names this viewer's own session (ownActiveSession): the
          // access answer lists it. The name alone would not make it theirs.
          if (p == '/records/access') {
            return (200, _access([if (started) 7]));
          }
          return base()(m, p, q, b);
        },
      );
      await settle(tester);
      await _fillAndSubmit(tester, '출발 인증');
      expect(find.text('이미 진행 중인 도전이 있습니다 — 도착점에서 인증하세요'), findsOneWidget);
      expect(find.text('진행 중'), findsWidgets);
      await settle(tester);
      // The page now knows the active session: next step is 도착 인증.
      expect(find.text('도착 인증'), findsOneWidget);
      expect(find.textContaining('진행 중 · 2026-11-27 09:00 출발'), findsOneWidget);
      // Sessions are looked up by the trimmed record name.
      expect(
        log.any(
          (s) =>
              s.url.path == '/api/challenge/sessions' &&
              s.url.queryParameters['nickname'] == '한라지기',
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'single cert posts the exact body; a 422 cert still renders the CheckList',
    (tester) async {
      _hooks();
      final log = await pumpFeature(
        tester,
        const CertHub(prefill: CertPrefill(targetId: 'baengnokdam', at: 1)),
        prefs: const {'peak-nick': '백록'},
        route: base(
          post: (m, p, b) => p == '/certs'
              ? (
                  422,
                  failEnv('인증 조건을 충족하지 못했습니다', {
                    'id': 0,
                    'certNo': '',
                    'nickname': '백록',
                    'targetId': 'baengnokdam',
                    'targetName': '한라산 정상',
                    'route': '성판악 왕복',
                    'submittedAt': '2026-11-27 10:00',
                    'status': 'rejected',
                    'distance_m': 2300,
                    'checks': _checks422,
                    'photoUrl': '/api/certs/0/photo',
                  }),
                )
              : (404, failEnv('x')),
        ),
      );
      await settle(tester);
      expect(find.text('인증 제출'), findsOneWidget);
      await _fillAndSubmit(tester, '인증 제출');
      final sent = log.lastWhere((s) => s.method == 'POST');
      expect(sent.url.path, '/api/certs');
      final body = Map<String, Object?>.from(sent.body as Map);
      expect(body.keys.toSet(), {
        'nickname',
        'targetId',
        'route',
        'lat',
        'lon',
        'accuracy',
        'altitude',
        'gpsTime',
        'photo',
        'exif',
        'demo',
      });
      expect(body['nickname'], '백록');
      expect(body['targetId'], 'baengnokdam');
      expect(body['route'], '성판악 왕복');
      expect(body['lat'], 33.3615);
      expect(body['demo'], false);
      expect(find.text('검증 결과'), findsOneWidget);
      for (final r in ['통과', '검토', '불가', '참고']) {
        expect(find.text(r), findsWidgets, reason: r);
      }
      expect(find.text('인증 지점 근처에서 위치를 다시 측정하고 새 사진으로 제출하세요.'), findsOneWidget);
    },
  );

  testWidgets('정상 인증 without a summit combo (empty route) preselects the '
      "target's first route (CertPage.tsx truthy prefill)", (tester) async {
    _hooks();
    final first =
        ((_targets as List).cast<Map>().firstWhere(
                      (t) => t['id'] == 'eoseungsaeng',
                    )['routes']
                    as List)
                .first
            as String;
    final log = await pumpFeature(
      tester,
      const CertHub(
        prefill: CertPrefill(route: '', targetId: 'eoseungsaeng', at: 1),
      ),
      prefs: const {'peak-nick': '백록'},
      route: base(
        post: (m, p, b) => p == '/certs'
            ? (422, failEnv('인증 조건을 충족하지 못했습니다'))
            : (404, failEnv('x')),
      ),
    );
    await settle(tester);
    await _fillAndSubmit(tester, '인증 제출');
    final sent = log.lastWhere((s) => s.method == 'POST');
    final body = Map<String, Object?>.from(sent.body as Map);
    expect(body['targetId'], 'eoseungsaeng');
    expect(body['route'], first);
  });
}
