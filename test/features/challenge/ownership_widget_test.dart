// Record ownership on the 챌린지 screens (ChallengePage.tsx · Weather.tsx ·
// CertPage.tsx with client/lib/record-access.ts; the cases of the web's
// tests/record-access.spec.ts): "my challenge in progress" is the one this
// viewer can continue, not the one with the same name; start, finish, weather
// evidence and 정상 인증 go out by the owner cookie alone, without the member
// token — a cookie the device makes itself, so the first write waits for
// nothing (as on the web, where the post leaves at the tap).
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/auth/auth_providers.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/features/challenge/cert_hub.dart';
import 'package:jeju_tour_flutter/features/challenge/checkin.dart';
import 'package:jeju_tour_flutter/features/challenge/evidence.dart';
import 'package:jeju_tour_flutter/features/challenge/models.dart';
import 'package:jeju_tour_flutter/ui/buttons.dart';

import '../account/wp9_harness.dart' show FakeAuth;
import 'harness.dart';

final _meta = fixtureData('challenge/fixtures/meta.json');
final _targets = fixtureData('challenge/fixtures/targets.json');

const _nick = 'Tester';
const _notYours = '이 도전을 시작한 브라우저에서만 이어서 인증할 수 있습니다.';
const _attachNote = '2026-11-24 09:00에 출발한 구간이 있어, 이 증빙은 그 기록에 붙어 하산으로 처리됩니다.';
const _ownerCookie = 'oreum_record_owner_v1';

/// `oreum_record_owner_v1=<43 base64url characters>` and nothing else.
final _ownerOnly = RegExp('^$_ownerCookie=[A-Za-z0-9_-]{43}\$');

/// What the server does for a request without the owner cookie
/// (src/record-access.ts ensureOwnerCookie): a new one in the answer.
/// [minted] counts them.
Map<String, String>? Function(Sent sent) _mintWhenAbsent(List<String> minted) =>
    (sent) {
      if ((sent.cookie ?? '').contains('$_ownerCookie=')) return null;
      minted.add('${sent.method} ${sent.url.path}');
      return {
        'set-cookie':
            '$_ownerCookie=${'M' * 43}; Max-Age=31536000; Path=/api; '
            'HttpOnly; Secure; SameSite=Lax',
      };
    };
final _elsewhere = find.byKey(const ValueKey('challenge-started-elsewhere'));
final _progress = find.byKey(const ValueKey('active-progress'));

/// Started now (today in Jeju) unless [startedAt] says otherwise.
Map<String, Object?> _session({
  int id = 24,
  String status = 'active',
  bool legacy = false,
  DateTime? startedAt,
}) => {
  'id': id,
  'nickname': _nick,
  'courseId': 't-seongpanak',
  'stage': 'p1947',
  'courseName': '성판악 탐방로',
  'demo': false,
  'status': status,
  'statusLabel': status == 'active' ? '진행 중' : '달성',
  'createdAt': '2026-11-24T00:00:00.000Z',
  'legacy': ?(legacy ? true : null),
  'start': {
    'at': (startedAt ?? DateTime.now()).toUtc().toIso8601String(),
    'kst': '2026-11-24 09:00',
    'checks': <Object?>[],
    'result': 'review',
    'distance_m': 5,
    'photoUrl': null,
  },
  'end': null,
  'elapsedMin': null,
  'elapsedNow': status == 'active' ? 0 : 200,
  'badge': null,
  'limitWaived': false,
  'weather': <Object?>[],
  'course': null,
};

DateTime _threeDaysAgo() => DateTime.now().subtract(const Duration(days: 3));

Map<String, Object?> _access([List<int> sessions = const []]) => ok({
  'admin': false,
  'certs': <int>[],
  'sessions': sessions,
  'routes': <int>[],
});

/// Lists and the access answer; [post] answers the writes.
ApiRoute _route({
  List<Object?> Function()? sessions,
  (int, Object?) Function()? access,
  (int, Object?) Function(String path, Object? body)? post,
}) => (m, p, q, b) {
  if (m == 'POST') return post?.call(p, b) ?? (404, failEnv('없음'));
  return switch (p) {
    '/records/access' => access?.call() ?? (200, _access()),
    '/challenge/meta' => (200, ok(_meta)),
    '/certs/targets' => (200, ok(_targets)),
    '/certs' => (200, ok(<Object?>[])),
    '/challenge/sessions' => (200, ok(sessions?.call() ?? <Object?>[])),
    '/challenge/hall' => (200, ok(<Object?>[])),
    _ when p.startsWith('/challenge/courses/') => (
      200,
      ok({'id': p.split('/').last, 'lines': <Object?>[]}),
    ),
    _ => (404, failEnv('없음')),
  };
};

const _down = (503, {'success': false, 'message': 'unavailable'});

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

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await settle(tester);
}

const _consent = '닉네임·위치·사진을 오름잇 인증 서버에 전송합니다.';

/// Position, photo and (unless already given) consent, then [button].
Future<void> _submit(
  WidgetTester tester,
  String button, {
  bool consent = true,
  bool locate = true,
}) async {
  if (locate) await _tap(tester, find.text('위치 측정').last);
  await _tap(tester, find.text('사진 선택').last);
  if (consent) await _tap(tester, find.text(_consent).last);
  await _tap(tester, find.widgetWithText(OreumButton, button).last);
}

Finder _button(String label) => find.widgetWithText(OreumButton, label);

List<Sent> _posts(List<Sent> log) =>
    log.where((s) => s.method == 'POST').toList();
List<Sent> _accessCalls(List<Sent> log) =>
    log.where((s) => s.url.path == '/api/records/access').toList();

void main() {
  testWidgets("someone else's challenge in progress under the same name is "
      'not taken for mine: a start is offered, with the note', (tester) async {
    _hooks();
    final log = await pumpFeature(
      tester,
      const CertHub(),
      prefs: const {'peak-nick': _nick},
      route: _route(sessions: () => [_session()]),
    );
    await settle(tester);
    expect(tester.takeException(), isNull);
    // The record is listed, but it is not "in progress" for this viewer.
    expect(find.textContaining('성판악 탐방로'), findsWidgets);
    expect(_button('출발 인증'), findsOneWidget);
    expect(_button('도착 인증'), findsNothing);
    expect(_progress, findsNothing);
    expect(_button('날씨 증빙'), findsNothing);
    expect(_elsewhere, findsOneWidget);
    expect(
      find.descendant(
        of: _elsewhere,
        matching: find.textContaining('이 브라우저에서 시작한 도전이 아니에요'),
      ),
      findsOneWidget,
    );
    // Asked once, signed out: no member token.
    expect(_accessCalls(log), hasLength(1));
    expect(_accessCalls(log).single.method, 'GET');
    expect(_accessCalls(log).single.authorization, isNull);

    // 안전 하산 인증: the claim would not attach to that session either.
    await _tap(tester, find.text('안전 하산 인증').first);
    expect(find.text('날씨 증빙 제출'), findsOneWidget);
    expect(find.text(_attachNote), findsNothing);
  });

  testWidgets('a challenge this viewer started continues to the finish, also '
      'days later', (tester) async {
    _hooks();
    await pumpFeature(
      tester,
      const CertHub(),
      prefs: const {'peak-nick': _nick},
      route: _route(
        sessions: () => [_session(startedAt: _threeDaysAgo())],
        access: () => (200, _access([24])),
      ),
    );
    await settle(tester);
    expect(_button('도착 인증'), findsOneWidget);
    expect(_button('출발 인증'), findsNothing);
    expect(find.text('진행 중 · 2026-11-24 09:00 출발'), findsOneWidget);
    expect(_elsewhere, findsNothing);
    // 날씨 증빙 on the progress card and on the record.
    expect(_button('날씨 증빙'), findsNWidgets(2));
    // A weather claim attaches to a session this viewer started.
    await _tap(tester, find.text('안전 하산 인증').first);
    expect(find.text(_attachNote), findsOneWidget);
  });

  testWidgets('a legacy challenge (no author) started today continues to '
      'the finish; a weather claim does not attach to it', (tester) async {
    _hooks();
    await pumpFeature(
      tester,
      const CertHub(),
      prefs: const {'peak-nick': _nick},
      route: _route(sessions: () => [_session(legacy: true)]),
    );
    await settle(tester);
    expect(_button('도착 인증'), findsOneWidget);
    expect(find.text('진행 중 · 2026-11-24 09:00 출발'), findsOneWidget);
    expect(_elsewhere, findsNothing);
    expect(_button('날씨 증빙'), findsNWidgets(2));
    // Weather.tsx: owns() without the legacy exception (the server's
    // ownActiveSession).
    await _tap(tester, find.text('안전 하산 인증').first);
    expect(find.text('날씨 증빙 제출'), findsOneWidget);
    expect(find.text(_attachNote), findsNothing);
  });

  testWidgets('a legacy challenge started on an earlier day is continued by '
      'nobody', (tester) async {
    _hooks();
    await pumpFeature(
      tester,
      const CertHub(),
      prefs: const {'peak-nick': _nick},
      route: _route(
        sessions: () => [_session(legacy: true, startedAt: _threeDaysAgo())],
      ),
    );
    await settle(tester);
    expect(_button('출발 인증'), findsOneWidget);
    expect(_progress, findsNothing);
    expect(_button('날씨 증빙'), findsNothing);
    expect(_elsewhere, findsOneWidget);
  });

  testWidgets('while the access answer cannot be had, the note is not shown '
      'and no 날씨 증빙 is offered (fail closed)', (tester) async {
    _hooks();
    await pumpFeature(
      tester,
      const CertHub(),
      prefs: const {'peak-nick': _nick},
      route: _route(sessions: () => [_session()], access: () => _down),
    );
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.textContaining('성판악 탐방로'), findsWidgets);
    expect(_button('출발 인증'), findsOneWidget);
    expect(_elsewhere, findsNothing);
    expect(_button('날씨 증빙'), findsNothing);
  });

  testWidgets('first start on a device with empty storage: the POST leaves '
      'while the access call is unanswered, with a 43-character owner cookie '
      'and no Authorization; the access calls and the finish carry the same '
      'cookie, for a signed-in member too', (tester) async {
    _hooks();
    final auth = FakeAuth(user: 'u1');
    final storage = MemorySecretStorage();
    final minted = <String>[];
    final gate = Completer<void>();
    var held = false;
    var started = false, finished = false;
    final log = await pumpFeature(
      tester,
      const CertHub(),
      prefs: const {'peak-nick': _nick},
      overrides: [authControllerProvider.overrideWith((ref) => auth)],
      bearer: auth.accessToken,
      recordOwner: RecordOwnerCookieJar(storage: storage),
      responseHeaders: _mintWhenAbsent(minted),
      // The hub's first access call stays unanswered (weak signal).
      hold: (sent) {
        if (held || sent.url.path != '/api/records/access') return null;
        held = true;
        return gate.future;
      },
      route: _route(
        sessions: () => [
          if (started)
            _session(id: 7, status: finished ? 'achieved' : 'active'),
        ],
        access: () => (200, _access([if (started) 7])),
        post: (p, b) {
          if (p == '/challenge/start') {
            started = true;
            return (201, ok(_session(id: 7)));
          }
          if (p == '/challenge/sessions/7/finish') {
            finished = true;
            return (201, ok(_session(id: 7, status: 'achieved')));
          }
          return (404, failEnv('없음'));
        },
      ),
    );
    await settle(tester);
    // The hub asked whose records these are — as the member — already with
    // the cookie this device made.
    final first = _accessCalls(log).single;
    expect(first.authorization, 'Bearer token-u1');
    expect(first.cookie, matches(_ownerOnly));
    final cookie = first.cookie!;
    expect(storage.values, {
      'oreum-record-owner-cookie': cookie.substring(_ownerCookie.length + 1),
    });
    expect(_posts(log), isEmpty);

    await _submit(tester, '출발 인증');
    // Sent although the access call has not been answered.
    expect(gate.isCompleted, isFalse);
    final start = _posts(log).single;
    expect(start.url.path, '/api/challenge/start');
    expect(start.cookie, cookie);
    expect(start.authorization, isNull);
    expect(find.text('출발점 인증 결과'), findsOneWidget);
    expect(_button('도착 인증'), findsOneWidget);
    expect(_elsewhere, findsNothing);
    // Asked again after the create, as the member, with the same cookie.
    expect(_accessCalls(log), hasLength(2));
    expect(_accessCalls(log).last.authorization, 'Bearer token-u1');
    expect(_accessCalls(log).last.cookie, cookie);

    // The first answer arrives late: nothing changes.
    gate.complete();
    await settle(tester);
    expect(_button('도착 인증'), findsOneWidget);

    await _submit(tester, '도착 인증', consent: false);
    expect(find.text('도착점 인증 결과'), findsOneWidget);
    final finish = _posts(log).last;
    expect(_posts(log), hasLength(2));
    expect(finish.url.path, '/api/challenge/sessions/7/finish');
    expect(finish.cookie, cookie);
    expect(finish.authorization, isNull);
    expect(_accessCalls(log), hasLength(3));
    expect(_accessCalls(log).last.cookie, cookie);

    // Only /records/access ever carried the member token (the lists are
    // public reads, as on the web), every request carried the one cookie,
    // and the server never had to mint one.
    for (final s in log) {
      expect(
        s.authorization,
        s.url.path == '/api/records/access' ? 'Bearer token-u1' : isNull,
        reason: '${s.method} ${s.url.path}',
      );
      expect(s.cookie, cookie, reason: '${s.method} ${s.url.path}');
    }
    expect(minted, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GET /records/access answers 503 from the start: the first '
      'start still carries a 43-character owner cookie and no Authorization, '
      'and the access calls and the finish after it carry the same cookie', (
    tester,
  ) async {
    _hooks();
    final auth = FakeAuth(user: 'u1');
    final minted = <String>[];
    var started = false, finished = false;
    final log = await pumpFeature(
      tester,
      const CertHub(),
      prefs: const {'peak-nick': _nick},
      overrides: [authControllerProvider.overrideWith((ref) => auth)],
      bearer: auth.accessToken,
      recordOwner: RecordOwnerCookieJar(storage: MemorySecretStorage()),
      responseHeaders: _mintWhenAbsent(minted),
      route: _route(
        sessions: () => [
          if (started)
            _session(id: 7, status: finished ? 'achieved' : 'active'),
        ],
        access: () => _down,
        post: (p, b) {
          if (p == '/challenge/start') {
            started = true;
            return (201, ok(_session(id: 7)));
          }
          if (p == '/challenge/sessions/7/finish') {
            finished = true;
            return (201, ok(_session(id: 7, status: 'achieved')));
          }
          return (404, failEnv('없음'));
        },
      ),
    );
    await settle(tester);
    // Asked as the member, then by the cookie alone; neither was answered.
    expect(_accessCalls(log).map((s) => s.authorization), [
      'Bearer token-u1',
      null,
    ]);
    final cookie = _accessCalls(log).first.cookie!;
    expect(cookie, matches(_ownerOnly));
    expect(_button('출발 인증'), findsOneWidget);

    await _submit(tester, '출발 인증');
    final start = _posts(log).single;
    expect(start.url.path, '/api/challenge/start');
    expect(start.cookie, cookie);
    expect(start.authorization, isNull);
    // The session the start was answered with is this device's own.
    expect(_button('도착 인증'), findsOneWidget);
    expect(_elsewhere, findsNothing);
    expect(_accessCalls(log), hasLength(4));

    await _submit(tester, '도착 인증', consent: false);
    expect(_posts(log), hasLength(2));
    final finish = _posts(log).last;
    expect(finish.url.path, '/api/challenge/sessions/7/finish');
    expect(finish.cookie, cookie);
    expect(finish.authorization, isNull);
    expect(find.text('도착점 인증 결과'), findsOneWidget);
    expect(find.text(_notYours), findsNothing);
    expect(_accessCalls(log), hasLength(6));
    for (final s in log) {
      expect(s.cookie, cookie, reason: '${s.method} ${s.url.path}');
    }
    expect(minted, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('정상 인증 and the weather claim leave at the tap, with the '
      'form as it was then, while the access call is unanswered', (
    tester,
  ) async {
    _hooks();
    final gate = Completer<void>();
    final minted = <String>[];
    final log = await pumpFeature(
      tester,
      const CertHub(prefill: CertPrefill(targetId: 'baengnokdam', at: 1)),
      prefs: const {'peak-nick': _nick},
      recordOwner: RecordOwnerCookieJar(storage: MemorySecretStorage()),
      responseHeaders: _mintWhenAbsent(minted),
      hold: (sent) =>
          sent.url.path == '/api/records/access' ? gate.future : null,
      route: _route(
        post: (p, b) => p == '/certs'
            ? (
                201,
                ok({
                  'id': 11,
                  'certNo': 'HALLA-2026-00011',
                  'nickname': _nick,
                  'targetId': 'baengnokdam',
                  'targetName': '한라산 정상',
                  'route': '성판악 왕복',
                  'submittedAt': '2026-11-24 10:00',
                  'status': 'verified',
                  'distance_m': 10,
                  'checks': <Object?>[],
                  'photoUrl': '/api/certs/11/photo',
                }),
              )
            : (
                201,
                ok({
                  ..._session(id: 31, status: 'weather_review'),
                  'start': null,
                  'attachedToActive': false,
                }),
              ),
      ),
    );
    await settle(tester);
    final cookie = _accessCalls(log).single.cookie!;
    expect(cookie, matches(_ownerOnly));

    await _submit(tester, '인증 제출');
    expect(gate.isCompleted, isFalse);
    final cert = _posts(log).single;
    expect(cert.url.path, '/api/certs');
    expect(cert.cookie, cookie);
    expect(cert.authorization, isNull);
    final certBody = cert.body as Map;
    expect(certBody['nickname'], _nick);
    expect(certBody['targetId'], 'baengnokdam');
    expect(certBody['photo'], startsWith('data:image/jpeg;base64,'));
    expect(certBody['lat'], 33.3615);
    expect(certBody['demo'], isFalse);

    await _tap(tester, find.text('안전 하산 인증').first);
    await _submit(tester, '날씨 증빙 제출', locate: false);
    expect(gate.isCompleted, isFalse);
    expect(_posts(log), hasLength(2));
    final claim = _posts(log).last;
    expect(claim.url.path, '/api/challenge/weather-claim');
    expect(claim.cookie, cookie);
    expect(claim.authorization, isNull);
    final claimBody = claim.body as Map;
    expect(claimBody['nickname'], _nick);
    expect(claimBody['courseId'], isNotNull);
    expect(claimBody['photo'], startsWith('data:image/jpeg;base64,'));
    expect(claimBody['demo'], isFalse);

    expect(minted, isEmpty);
    gate.complete();
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('right after a start the page moves on to 도착 인증, also when '
      'asking the access again fails', (tester) async {
    _hooks();
    var started = false;
    await pumpFeature(
      tester,
      const CertHub(),
      prefs: const {'peak-nick': _nick},
      route: _route(
        sessions: () => [if (started) _session(id: 7)],
        access: () => started ? _down : (200, _access()),
        post: (p, b) {
          started = true;
          return (201, ok(_session(id: 7)));
        },
      ),
    );
    await settle(tester);
    await _submit(tester, '출발 인증');
    expect(_button('도착 인증'), findsOneWidget);
    expect(_elsewhere, findsNothing);
    expect(_progress, findsOneWidget);
  });

  testWidgets('a 403 at the finish shows the server message; the page then '
      'asks again whose challenge it is', (tester) async {
    _hooks();
    var refused = false;
    final log = await pumpFeature(
      tester,
      const CertHub(),
      prefs: const {'peak-nick': _nick},
      route: _route(
        sessions: () => [_session(id: 7)],
        access: () => (200, _access([if (!refused) 7])),
        post: (p, b) {
          refused = true;
          return (403, failEnv(_notYours));
        },
      ),
    );
    await settle(tester);
    expect(_button('도착 인증'), findsOneWidget);
    await _submit(tester, '도착 인증');
    expect(_posts(log).single.url.path, '/api/challenge/sessions/7/finish');
    expect(find.text('도착점 인증 결과'), findsOneWidget);
    expect(find.text(_notYours), findsOneWidget);
    // The server's word: not this viewer's challenge after all.
    expect(_accessCalls(log), hasLength(2));
    expect(_button('출발 인증'), findsOneWidget);
    expect(_elsewhere, findsOneWidget);
  });

  testWidgets('날씨 증빙 on my challenge is sent without the member token; a '
      '403 shows the server message', (tester) async {
    _hooks();
    final auth = FakeAuth(user: 'u1');
    final log = await pumpFeature(
      tester,
      const CertHub(),
      prefs: const {'peak-nick': _nick},
      overrides: [authControllerProvider.overrideWith((ref) => auth)],
      bearer: auth.accessToken,
      route: _route(
        sessions: () => [_session(id: 7)],
        access: () => (200, _access([7])),
        post: (p, b) => (403, failEnv(_notYours)),
      ),
    );
    await settle(tester);
    await _tap(tester, _button('날씨 증빙').first);
    expect(find.text('증빙 제출'), findsOneWidget);
    await _submit(tester, '증빙 제출', locate: false);
    final sent = _posts(log).single;
    expect(sent.url.path, '/api/challenge/sessions/7/weather');
    expect(sent.authorization, isNull);
    expect((sent.body as Map)['reason'], '강풍');
    expect(find.text(_notYours), findsOneWidget);
  });

  testWidgets('a weather claim without a start is sent without the member '
      'token, and the access is asked again', (tester) async {
    _hooks();
    final auth = FakeAuth(user: 'u1');
    final log = await pumpFeature(
      tester,
      const CertHub(),
      prefs: const {'peak-nick': _nick},
      overrides: [authControllerProvider.overrideWith((ref) => auth)],
      bearer: auth.accessToken,
      route: _route(
        post: (p, b) => (
          201,
          ok({
            ..._session(id: 31, status: 'weather_review'),
            'start': null,
            'attachedToActive': false,
          }),
        ),
      ),
    );
    await settle(tester);
    await _tap(tester, find.text('안전 하산 인증').first);
    expect(_accessCalls(log), hasLength(1));
    await _submit(tester, '날씨 증빙 제출', locate: false);
    final sent = _posts(log).single;
    expect(sent.url.path, '/api/challenge/weather-claim');
    expect(sent.authorization, isNull);
    expect((sent.body as Map)['nickname'], _nick);
    expect(_accessCalls(log), hasLength(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('정상 인증 is sent without the member token, and the access is '
      'asked again after it', (tester) async {
    _hooks();
    final auth = FakeAuth(user: 'u1');
    final log = await pumpFeature(
      tester,
      const CertHub(prefill: CertPrefill(targetId: 'baengnokdam', at: 1)),
      prefs: const {'peak-nick': _nick},
      overrides: [authControllerProvider.overrideWith((ref) => auth)],
      bearer: auth.accessToken,
      route: _route(
        post: (p, b) => (
          201,
          ok({
            'id': 11,
            'certNo': 'HALLA-2026-00011',
            'nickname': _nick,
            'targetId': 'baengnokdam',
            'targetName': '한라산 정상',
            'route': '성판악 왕복',
            'submittedAt': '2026-11-24 10:00',
            'status': 'verified',
            'distance_m': 10,
            'checks': <Object?>[],
            'photoUrl': '/api/certs/11/photo',
          }),
        ),
      ),
    );
    await settle(tester);
    expect(_accessCalls(log), hasLength(1));
    await _submit(tester, '인증 제출');
    final sent = _posts(log).single;
    expect(sent.url.path, '/api/certs');
    expect(sent.authorization, isNull);
    expect(_accessCalls(log), hasLength(2));
    expect(_accessCalls(log).last.authorization, 'Bearer token-u1');
  });

  testWidgets('signing in or out asks again as the new viewer', (tester) async {
    _hooks();
    final auth = FakeAuth();
    final log = await pumpFeature(
      tester,
      const CertHub(),
      prefs: const {'peak-nick': _nick},
      overrides: [authControllerProvider.overrideWith((ref) => auth)],
      bearer: auth.accessToken,
      route: _route(
        sessions: () => [_session(id: 7)],
        // Listed for the signed-in viewer only.
        access: () => (200, _access([if (auth.userId != null) 7])),
      ),
    );
    await settle(tester);
    expect(_accessCalls(log).single.authorization, isNull);
    expect(_button('출발 인증'), findsOneWidget);
    expect(_elsewhere, findsOneWidget);

    auth.signIn('u1');
    await settle(tester);
    expect(_accessCalls(log), hasLength(2));
    expect(_accessCalls(log).last.authorization, 'Bearer token-u1');
    expect(_button('도착 인증'), findsOneWidget);
    expect(_elsewhere, findsNothing);

    auth.signOutNow();
    await settle(tester);
    expect(_accessCalls(log), hasLength(3));
    expect(_accessCalls(log).last.authorization, isNull);
    expect(_button('출발 인증'), findsOneWidget);
  });
}
