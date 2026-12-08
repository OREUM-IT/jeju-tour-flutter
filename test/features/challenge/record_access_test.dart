// client/lib/record-access.ts in Dart: canContinue with the web's cases
// (tests/record-access.spec.ts — owned / legacy today / legacy earlier / not
// owned) and the GET /records/access store (useRecordAccess): which auth it
// asks with, the cookie-only fallback, reload, and — on native — that no
// write has to wait for it: the owner cookie is made on the device.
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/features/challenge/models.dart';
import 'package:jeju_tour_flutter/features/challenge/record_access.dart';

class _Owns implements RecordPermissions {
  const _Owns([this.sessions = const {}]);
  final Set<int> sessions;
  @override
  bool get ready => true;
  @override
  bool owns(RecordKind kind, int id) =>
      kind == RecordKind.sessions && sessions.contains(id);
}

ChSession _session({
  int id = 24,
  String status = 'active',
  bool legacy = false,
  String? startAt = '2026-12-08T01:00:00.000Z',
}) => ChSession({
  'id': id,
  'nickname': 'Tester',
  'courseId': 't-seongpanak',
  'status': status,
  'legacy': ?(legacy ? true : null),
  'start': startAt == null ? null : {'at': startAt, 'kst': '2026-12-08 10:00'},
});

const _ownerCookie = 'oreum_record_owner_v1';

http.Response _json(int status, Object? body, [Map<String, String>? headers]) =>
    http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json', ...?headers},
    );

Map<String, Object?> _access({
  bool admin = false,
  List<int> certs = const [],
  List<int> sessions = const [],
  List<int> routes = const [],
}) => {
  'success': true,
  'data': {
    'admin': admin,
    'certs': certs,
    'sessions': sessions,
    'routes': routes,
  },
};

ApiClient _client(
  MockClientHandler handler, {
  BearerProvider? bearer,
  MemorySecretStorage? storage,
}) => ApiClient(
  client: MockClient(handler),
  baseUri: Uri.parse('https://www.oreumit.com/api/'),
  bearer: bearer,
  recordOwner: RecordOwnerCookieJar(storage: storage ?? MemorySecretStorage()),
  defaultTimeout: const Duration(seconds: 5),
);

void main() {
  group('canContinue', () {
    // 2026-12-08 12:00 in Jeju.
    final now = DateTime.utc(2026, 12, 8, 3);

    test('a challenge this viewer started, whenever it started', () {
      final s = _session(startAt: '2026-12-05T01:00:00.000Z');
      expect(canContinue(const _Owns({24}), s, now: now), isTrue);
      // Owned stays continuable after it ended (날씨 증빙 on a finished one).
      expect(
        canContinue(const _Owns({24}), _session(status: 'achieved'), now: now),
        isTrue,
      );
    });

    test('a legacy challenge (no author) started today and in progress', () {
      expect(
        canContinue(const _Owns(), _session(legacy: true), now: now),
        isTrue,
      );
    });

    test('a legacy challenge started on an earlier day: nobody', () {
      final s = _session(legacy: true, startAt: '2026-12-05T01:00:00.000Z');
      expect(canContinue(const _Owns(), s, now: now), isFalse);
      final yesterday = _session(
        legacy: true,
        startAt: '2026-12-07T01:00:00.000Z',
      );
      expect(canContinue(const _Owns(), yesterday, now: now), isFalse);
    });

    test("someone else's challenge under the same name", () {
      expect(canContinue(const _Owns(), _session(), now: now), isFalse);
      expect(canContinue(const _Owns({25}), _session(), now: now), isFalse);
    });

    test('the legacy exception needs an active session with a start', () {
      expect(
        canContinue(
          const _Owns(),
          _session(legacy: true, status: 'achieved'),
          now: now,
        ),
        isFalse,
      );
      expect(
        canContinue(
          const _Owns(),
          _session(legacy: true, startAt: null),
          now: now,
        ),
        isFalse,
      );
      expect(
        canContinue(
          const _Owns(),
          _session(legacy: true, startAt: 'not a time'),
          now: now,
        ),
        isFalse,
      );
    });

    test('"today" is the Jeju date, not the UTC date', () {
      // 2026-12-09 00:30 in Jeju (still 12-08 in UTC).
      final s = _session(legacy: true, startAt: '2026-12-08T15:30:00.000Z');
      expect(
        canContinue(const _Owns(), s, now: DateTime.utc(2026, 12, 9, 14, 59)),
        isTrue,
      );
      expect(
        canContinue(const _Owns(), s, now: DateTime.utc(2026, 12, 9, 15)),
        isFalse,
      );
      // 2026-12-08 23:59 in Jeju against 12-09 00:01: same UTC date.
      final late = _session(legacy: true, startAt: '2026-12-08T14:59:00.000Z');
      expect(
        canContinue(const _Owns(), late, now: DateTime.utc(2026, 12, 8, 15, 1)),
        isFalse,
      );
    });

    test('ChSession.legacy reads `legacy: true` only', () {
      expect(_session(legacy: true).legacy, isTrue);
      expect(_session().legacy, isFalse);
      expect(const ChSession({'legacy': 'true'}).legacy, isFalse);
    });
  });

  test('RecordAccess reads admin and the three id lists', () {
    final a = RecordAccess.of({
      'admin': true,
      'certs': [11],
      'sessions': [21, 24],
      'routes': [31, 'x', null],
    })!;
    expect(a.admin, isTrue);
    expect(a.ids(RecordKind.certs), {11});
    expect(a.ids(RecordKind.sessions), {21, 24});
    expect(a.ids(RecordKind.routes), {31});
    expect(RecordAccess.of(null), isNull);
    expect(RecordAccess.of(const <Object?>[]), isNull);
    expect(
      RecordAccess.of(const <String, Object?>{})!.ids(RecordKind.certs),
      isEmpty,
    );
  });

  group('RecordAccessStore', () {
    test('signed out: asked once without a token; nothing is owned until the '
        'answer arrives', () async {
      final seen = <http.Request>[];
      final gate = Completer<void>();
      final api = _client((r) async {
        seen.add(r);
        await gate.future;
        return _json(200, _access(certs: [11], sessions: [21]));
      });
      final store = RecordAccessStore(api);
      addTearDown(store.dispose);
      var notified = 0;
      store.addListener(() => notified++);

      expect(store.ready, isFalse);
      expect(store.owns(RecordKind.sessions, 21), isFalse);
      gate.complete();
      await store.settled;

      expect(seen, hasLength(1));
      expect(seen.single.method, 'GET');
      expect(seen.single.url.path, '/api/records/access');
      expect(seen.single.headers.containsKey('Authorization'), isFalse);
      expect(notified, 1);
      expect(store.ready, isTrue);
      expect(store.owns(RecordKind.sessions, 21), isTrue);
      expect(store.owns(RecordKind.sessions, 22), isFalse);
      expect(store.owns(RecordKind.certs, 11), isTrue);
      expect(store.owns(RecordKind.certs, 21), isFalse);
      expect(store.data!.admin, isFalse);
    });

    test('signed in: asked with the member token', () async {
      final seen = <http.Request>[];
      final api = _client((r) async {
        seen.add(r);
        return _json(200, _access(admin: true, sessions: [21]));
      }, bearer: () async => 'member-token');
      final store = RecordAccessStore(api);
      addTearDown(store.dispose);
      await store.settled;

      expect(seen, hasLength(1));
      expect(seen.single.headers['Authorization'], 'Bearer member-token');
      expect(store.owns(RecordKind.sessions, 21), isTrue);
      expect(store.data!.admin, isTrue);
    });

    test('a token the server cannot verify: asked again without it, for what '
        'this device left', () async {
      final seen = <String?>[];
      final api = _client((r) async {
        seen.add(r.headers['Authorization']);
        return r.headers.containsKey('Authorization')
            ? _json(401, {
                'success': false,
                'message': '로그인 상태를 확인하지 못했습니다. 다시 로그인해 주세요.',
              })
            : _json(200, _access(certs: [11], sessions: [21]));
      }, bearer: () async => 'expired-token');
      final store = RecordAccessStore(api);
      addTearDown(store.dispose);
      await store.settled;

      expect(seen, ['Bearer expired-token', null]);
      expect(store.ready, isTrue);
      expect(store.owns(RecordKind.sessions, 21), isTrue);
      expect(store.data!.admin, isFalse);

      // Asking again goes the same way: the token first, then without.
      await store.reload();
      expect(seen, [
        'Bearer expired-token',
        null,
        'Bearer expired-token',
        null,
      ]);
    });

    test(
      'the fallback also covers a member call that never answers (network)',
      () async {
        final api = _client((r) async {
          if (r.headers.containsKey('Authorization')) {
            throw http.ClientException('offline');
          }
          return _json(200, _access(sessions: [21]));
        }, bearer: () async => 'member-token');
        final store = RecordAccessStore(api);
        addTearDown(store.dispose);
        await store.settled;
        expect(store.owns(RecordKind.sessions, 21), isTrue);
      },
    );

    test(
      'when it cannot be had at all, nothing is ready and nothing is owned',
      () async {
        var calls = 0;
        final api = _client((r) async {
          calls++;
          return _json(503, {'success': false, 'message': 'unavailable'});
        }, bearer: () async => 'member-token');
        final store = RecordAccessStore(api);
        addTearDown(store.dispose);
        await store.settled;
        expect(calls, 2);
        expect(store.ready, isFalse);
        expect(store.data, isNull);
        expect(store.owns(RecordKind.sessions, 21), isFalse);
      },
    );

    test('reload: the answer is replaced when the new one arrives, kept '
        'while it is asked and when asking fails', () async {
      var answer = _json(200, _access(sessions: [21]));
      Completer<void>? gate;
      final api = _client((r) async {
        await gate?.future;
        return answer;
      });
      final store = RecordAccessStore(api);
      addTearDown(store.dispose);
      await store.settled;
      expect(store.owns(RecordKind.sessions, 21), isTrue);

      // A new record: asked again, the old answer stands meanwhile.
      answer = _json(200, _access(sessions: [21, 22]));
      gate = Completer<void>();
      final again = store.reload();
      expect(store.ready, isTrue);
      expect(store.owns(RecordKind.sessions, 21), isTrue);
      expect(store.owns(RecordKind.sessions, 22), isFalse);
      gate.complete();
      await again;
      expect(store.owns(RecordKind.sessions, 22), isTrue);

      // The server is the authority: a record it no longer lists is gone.
      gate = null;
      answer = _json(200, _access(sessions: [22]));
      await store.reload();
      expect(store.owns(RecordKind.sessions, 21), isFalse);

      // Asking again fails: the last answer stays.
      answer = _json(503, {'success': false, 'message': 'unavailable'});
      await store.reload();
      expect(store.ready, isTrue);
      expect(store.owns(RecordKind.sessions, 22), isTrue);
    });

    test(
      'an older answer that arrives late does not replace a newer one',
      () async {
        final gates = <Completer<http.Response>>[];
        final api = _client((r) {
          gates.add(Completer<http.Response>());
          return gates.last.future;
        });
        final store = RecordAccessStore(api);
        addTearDown(store.dispose);
        final first = store.settled;
        await pumpEventQueue();
        final second = store.reload();
        await pumpEventQueue();
        expect(gates, hasLength(2));
        gates[1].complete(_json(200, _access(sessions: [22])));
        await second;
        gates[0].complete(_json(200, _access(sessions: [21])));
        await first;
        expect(store.owns(RecordKind.sessions, 22), isTrue);
        expect(store.owns(RecordKind.sessions, 21), isFalse);
      },
    );

    test('startedHere: the session a 출발 인증 was answered with counts as '
        'owned until the next answer, which then decides', () async {
      var answer = _json(503, {'success': false, 'message': 'unavailable'});
      final api = _client((r) async => answer);
      final store = RecordAccessStore(api);
      addTearDown(store.dispose);
      await store.settled;
      expect(store.ready, isFalse);

      var notified = 0;
      store.addListener(() => notified++);
      store.startedHere(7);
      expect(notified, 1);
      expect(store.owns(RecordKind.sessions, 7), isTrue);
      expect(store.owns(RecordKind.certs, 7), isFalse);
      // Still not an answer: no 「다른 브라우저」 note on its strength.
      expect(store.ready, isFalse);

      // Asking again fails: it stays owned.
      await store.reload();
      expect(store.owns(RecordKind.sessions, 7), isTrue);

      // The answer lists it.
      answer = _json(200, _access(sessions: [7]));
      await store.reload();
      expect(store.owns(RecordKind.sessions, 7), isTrue);

      // The answer does not list it: the server decides.
      store.startedHere(8);
      await store.reload();
      expect(store.owns(RecordKind.sessions, 8), isFalse);
    });

    test('identityChanged: the previous viewer\'s answer is dropped and it is '
        'asked again as the new viewer', () async {
      String? token = 'member-token';
      final seen = <String?>[];
      final api = _client((r) async {
        seen.add(r.headers['Authorization']);
        return r.headers.containsKey('Authorization')
            ? _json(200, _access(admin: true, certs: [11], sessions: [21]))
            : _json(200, _access(sessions: [21]));
      }, bearer: () async => token);
      final store = RecordAccessStore(api);
      addTearDown(store.dispose);
      await store.settled;
      expect(store.owns(RecordKind.certs, 11), isTrue);

      // Signed out.
      token = null;
      store.identityChanged();
      expect(store.ready, isFalse);
      expect(store.owns(RecordKind.certs, 11), isFalse);
      expect(store.owns(RecordKind.sessions, 21), isFalse);
      await store.settled;
      expect(seen, ['Bearer member-token', null]);
      expect(store.owns(RecordKind.certs, 11), isFalse);
      expect(store.owns(RecordKind.sessions, 21), isTrue);
    });

    test('no write waits for the access answer: on a device with empty '
        'storage the write leaves at once, with the cookie the access call '
        'carries', () async {
      final gate = Completer<void>();
      final storage = MemorySecretStorage();
      final seen = <String, String?>{};
      final api = _client((r) async {
        seen[r.url.path] = r.headers['cookie'];
        if (r.url.path == '/api/records/access') {
          await gate.future;
          return _json(200, _access(sessions: [7]));
        }
        return _json(201, {'success': true, 'data': null});
      }, storage: storage);
      final store = RecordAccessStore(api);
      addTearDown(store.dispose);

      // The access call is on its way and unanswered.
      await pumpEventQueue();
      expect(seen.keys, ['/api/records/access']);
      expect(store.ready, isFalse);
      await api
          .post('/challenge/start', {}, auth: ApiAuth.none)
          .timeout(const Duration(seconds: 1));
      final cookie = seen['/api/challenge/start'];
      expect(cookie, matches(RegExp('^$_ownerCookie=[A-Za-z0-9_-]{43}\$')));
      expect(seen['/api/records/access'], cookie);
      expect(storage.values, {
        'oreum-record-owner-cookie': cookie!.substring(_ownerCookie.length + 1),
      });

      gate.complete();
      await store.settled;
      expect(store.owns(RecordKind.sessions, 7), isTrue);
    });

    test('when the access answer cannot be had, the write and the next ask '
        'still carry the cookie of the first ask', () async {
      final seen = <String?>[];
      final api = _client((r) async {
        seen.add(r.headers['cookie']);
        return r.url.path == '/api/records/access'
            ? _json(503, {'success': false, 'message': 'unavailable'})
            : _json(201, {'success': true, 'data': null});
      });
      final store = RecordAccessStore(api);
      addTearDown(store.dispose);
      await store.settled;
      expect(store.ready, isFalse);
      await api.post('/challenge/start', {}, auth: ApiAuth.none);
      await store.reload();
      expect(seen, hasLength(3));
      expect(seen[0], matches(RegExp('^$_ownerCookie=[A-Za-z0-9_-]{43}\$')));
      expect(seen[1], seen[0]);
      expect(seen[2], seen[0]);
    });

    test('an answer after dispose is ignored', () async {
      final gate = Completer<void>();
      final api = _client((r) async {
        await gate.future;
        return _json(200, _access(sessions: [21]));
      });
      final store = RecordAccessStore(api);
      final done = store.settled;
      store.dispose();
      gate.complete();
      await done;
      expect(store.ready, isFalse);
    });
  });
}
