// forgetSession (client/lib/auth.ts) and accountGone
// (client/features/auth/AccountDelete.tsx) on the AuthController: what the
// account screen does once the server has deleted the member.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/auth/auth_controller.dart';
import 'package:jeju_tour_flutter/auth/supabase_bootstrap.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/account/wp9_harness.dart' show sessionJson;

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// Supabase's answer for a member that no longer exists.
http.Response _noSuchUser([int status = 403]) => _json({
  'code': status,
  'error_code': 'user_not_found',
  'msg': 'User from sub claim in JWT does not exist',
}, status);

/// Supabase's answer when the token's session was ended (signed out on
/// another device) and the member still exists — as the 2024-01-01 API
/// writes it, and as the older one does.
http.Response _sessionEnded({required bool legacy}) => legacy
    ? _json({
        'code': 403,
        'error_code': 'session_not_found',
        'msg': 'Session from session_id claim in JWT does not exist',
      }, 403)
    : http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'code': 'session_not_found',
            'message': 'Session from session_id claim in JWT does not exist',
          }),
        ),
        403,
        headers: {
          'content-type': 'application/json; charset=utf-8',
          'x-supabase-api-version': '2024-01-01',
        },
      );

class _Supabase {
  _Supabase(this.answer);
  final Future<http.Response> Function(http.Request) answer;
  final seen = <http.Request>[];

  late final client = GoTrueClient(
    url: '${ApiConfig.supabaseUrl}/auth/v1',
    headers: {'apikey': ApiConfig.supabasePublishableKey},
    httpClient: MockClient((r) {
      seen.add(r);
      return answer(r);
    }),
    asyncStorage: SecurePkceStorage(MemorySecretStorage()),
    autoRefreshToken: false,
  );

  Iterable<http.Request> to(String name) =>
      seen.where((r) => r.url.path.endsWith('/auth/v1/$name'));
}

Future<void> _drain() => Future<void>.delayed(Duration.zero);

void main() {
  group('forgetSession', () {
    test('signs out with the local scope: one account-change notice, the '
        'state signed out, the stored sign-in left to the SDK', () async {
      final s = _Supabase((_) async => _json({}));
      await s.client.setInitialSession(jsonEncode(sessionJson('m1')));
      var removed = 0;
      final auth = AuthController(
        s.client,
        removeStoredSession: () async => removed++,
      );
      final changes = <(String?, String?)>[];
      auth.onUserChanged((a, b) => changes.add((a, b)));
      expect(auth.userId, 'm1');

      await auth.forgetSession();
      await _drain();

      final logout = s.to('logout').single;
      expect(logout.method, 'POST');
      expect(logout.url.queryParameters['scope'], 'local');
      expect(logout.headers['Authorization'], 'Bearer token-m1');
      expect(s.client.currentSession, isNull);
      expect(auth.session, isNull);
      expect(auth.state.loading, isFalse);
      expect(changes, [('m1', null)]);
      expect(removed, 0, reason: 'the SDK removes it on its signed-out event');
      auth.dispose();
    });

    for (final status in [401, 403, 404]) {
      test('Supabase answering $status (the member is gone) is a finished '
          'sign-out', () async {
        final s = _Supabase((_) async => _noSuchUser(status));
        await s.client.setInitialSession(jsonEncode(sessionJson('m1')));
        var removed = 0;
        final auth = AuthController(
          s.client,
          removeStoredSession: () async => removed++,
        );
        await auth.forgetSession();
        await _drain();
        expect(auth.session, isNull);
        expect(removed, 0);
        auth.dispose();
      });
    }

    test('no answer from Supabase: does not throw, deletes the stored '
        'sign-in itself and is signed out, with one notice', () async {
      final s = _Supabase((_) async => throw http.ClientException('offline'));
      await s.client.setInitialSession(jsonEncode(sessionJson('m1')));
      var removed = 0;
      final auth = AuthController(
        s.client,
        removeStoredSession: () async => removed++,
      );
      final changes = <(String?, String?)>[];
      auth.onUserChanged((a, b) => changes.add((a, b)));
      var notified = 0;
      auth.addListener(() => notified++);

      await auth.forgetSession();
      await _drain();

      expect(removed, 1);
      expect(s.client.currentSession, isNull);
      expect(auth.session, isNull);
      expect(auth.userId, isNull);
      expect(changes, [('m1', null)]);
      expect(notified, greaterThan(0));
      auth.dispose();
    });

    test('a server error from Supabase and a storage that cannot be reached '
        'still end signed out', () async {
      final s = _Supabase((_) async => _json({'msg': 'down'}, 503));
      await s.client.setInitialSession(jsonEncode(sessionJson('m1')));
      final auth = AuthController(
        s.client,
        removeStoredSession: () async => throw StateError('no storage'),
      );
      await auth.forgetSession();
      await _drain();
      expect(auth.session, isNull);
      auth.dispose();
    });

    test('without Supabase (or signed out) there is nothing to do', () async {
      final none = AuthController(null);
      await none.forgetSession();
      expect(none.session, isNull);
      none.dispose();

      final s = _Supabase((_) async => _json({}));
      final auth = AuthController(s.client);
      final changes = <(String?, String?)>[];
      auth.onUserChanged((a, b) => changes.add((a, b)));
      await auth.forgetSession();
      await _drain();
      expect(s.seen, isEmpty);
      expect(changes, isEmpty);
      auth.dispose();
    });
  });

  group('accountGone', () {
    Future<(AuthController, _Supabase)> member(
      Future<http.Response> Function(http.Request) answer,
    ) async {
      final s = _Supabase(answer);
      await s.client.setInitialSession(jsonEncode(sessionJson('m1')));
      return (AuthController(s.client), s);
    }

    for (final status in [401, 403, 404]) {
      test('$status to the user read: gone', () async {
        final (auth, s) = await member((_) async => _noSuchUser(status));
        expect(await auth.accountGone(), AccountGone.gone);
        final read = s.to('user').single;
        expect(read.method, 'GET');
        expect(read.headers['Authorization'], 'Bearer token-m1');
        auth.dispose();
      });
    }

    // The web does not take this for a deleted account: supabase-js turns
    // the code into AuthSessionMissingError (status 400) and only drops the
    // browser's sign-in (auth-js lib/fetch.js handleError).
    for (final legacy in [false, true]) {
      test('session_not_found (${legacy ? 'error_code' : 'code'}): the '
          'session ended, the member is not gone — and nothing is changed '
          'here', () async {
        final (auth, s) = await member(
          (_) async => _sessionEnded(legacy: legacy),
        );
        expect(await auth.accountGone(), AccountGone.sessionEnded);
        expect(s.to('user'), hasLength(1));
        expect(s.to('logout'), isEmpty);
        expect(auth.userId, 'm1', reason: 'the caller decides');
        expect(s.client.currentSession, isNotNull);
        auth.dispose();
      });
    }

    test(
      'any other code with 403 stays gone, as on the web (bad_jwt)',
      () async {
        final (auth, _) = await member(
          (_) async => _json({
            'code': 403,
            'error_code': 'bad_jwt',
            'msg': 'invalid JWT: unable to parse or verify signature',
          }, 403),
        );
        expect(await auth.accountGone(), AccountGone.gone);
        auth.dispose();
      },
    );

    test('the member is still there: not gone', () async {
      final (auth, _) = await member(
        (_) async => _json(sessionJson('m1')['user'] as Object),
      );
      expect(await auth.accountGone(), AccountGone.no);
      auth.dispose();
    });

    for (final status in [400, 429, 500, 503]) {
      test('$status to the user read: not gone', () async {
        final (auth, _) = await member(
          (_) async => _json({'msg': 'no'}, status),
        );
        expect(await auth.accountGone(), AccountGone.no);
        auth.dispose();
      });
    }

    test('연결 실패는 지워진 것으로 보지 않는다', () async {
      final (auth, _) = await member(
        (_) async => throw http.ClientException('offline'),
      );
      expect(await auth.accountGone(), AccountGone.no);
      auth.dispose();
    });

    test(
      'no session, or no Supabase: not gone, and nothing is asked',
      () async {
        final s = _Supabase((_) async => _noSuchUser());
        final auth = AuthController(s.client);
        expect(await auth.accountGone(), AccountGone.no);
        expect(s.seen, isEmpty);
        auth.dispose();
        final none = AuthController(null);
        expect(await none.accountGone(), AccountGone.no);
        none.dispose();
      },
    );

    test('a token that ran out is refreshed before the read, so "expired" '
        'is not taken for "gone"', () async {
      // The SDK reads the expiry from the token itself.
      String jwt(DateTime exp) {
        String part(Object json) =>
            base64Url.encode(utf8.encode(jsonEncode(json)));
        final head = part({'alg': 'HS256', 'typ': 'JWT'});
        final body = part({
          'sub': 'm1',
          'exp': exp.millisecondsSinceEpoch ~/ 1000,
        });
        return '$head.$body.signature';
      }

      final now = DateTime.now();
      final expired = jwt(now.subtract(const Duration(minutes: 5)));
      final renewed = jwt(now.add(const Duration(hours: 1)));
      final s = _Supabase((r) async {
        if (r.url.path.endsWith('/token')) {
          return _json(sessionJson('m1')..['access_token'] = renewed);
        }
        return r.headers['Authorization'] == 'Bearer $renewed'
            ? _json(sessionJson('m1')['user'] as Object)
            : _json({'msg': 'invalid JWT: token is expired'}, 403);
      });
      await s.client.setInitialSession(
        jsonEncode(sessionJson('m1')..['access_token'] = expired),
      );
      final auth = AuthController(s.client);
      expect(await auth.accountGone(), AccountGone.no);
      expect(s.to('token'), hasLength(1));
      expect(s.to('user').single.headers['Authorization'], 'Bearer $renewed');
      auth.dispose();
    });
  });
}
