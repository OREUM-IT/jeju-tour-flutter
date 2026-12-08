// Which received links are auth returns (AuthRedirect.isCallback).
//
// On devices a link is an auth return only when it carries `code`, or
// `error` / `error_code` / `error_description`, and neither `access_token`
// nor `refresh_token`: the app signs in with PKCE, and the SDK would store a
// session from tokens written into a link whatever the flow — a tapped link
// could sign the app into the link author's account. The web's Capacitor app
// passes on the code and the error values only (client/lib/app-auth.ts
// appReturnPath). The predicate is the one gate in front of the SDK
// (supabase_flutter `_handleDeeplink` → `getSessionFromUrl`), which the last
// test drives for real.
//
// It never throws: a broken percent-escape in the address (`/?%FF=1`) must
// not stop the web build before runApp.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/auth/auth_controller.dart';
import 'package:jeju_tour_flutter/auth/social_auth.dart';
import 'package:jeju_tour_flutter/auth/social_auth_service.dart';
import 'package:jeju_tour_flutter/auth/supabase_bootstrap.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/account/wp9_harness.dart' show sessionJson;
import 'social_auth_test.dart' show FakeBackend;

const _app = 'kr.oreumit.app://auth-callback';
const _site = 'https://www.oreumit.com/?account=1';
const _tokens =
    'access_token=their-token&refresh_token=their-refresh'
    '&expires_in=3600&token_type=bearer';

/// Links that carry tokens: never an auth return on a device.
const _tokenLinks = [
  '$_app#$_tokens',
  '$_app?$_tokens',
  '$_app#$_tokens&type=signup',
  '$_app#$_tokens&type=recovery',
  '$_app#access_token=their-token',
  '$_app#refresh_token=their-refresh',
  // With a code as well: refused whole.
  '$_app?code=c#$_tokens',
  '$_app?code=c&access_token=their-token',
  '$_app?code=c&refresh_token=their-refresh',
  '$_app?access_token=their-token#code=c',
  // With an error as well.
  '$_app?error=access_denied#$_tokens',
  // The site address the same way.
  '$_site#$_tokens',
  '$_site&code=c&refresh_token=their-refresh',
  // A broken escape next to them does not hide them.
  '$_app?code=c&%FF=1#$_tokens',
  '$_app?code=c#%FF=1&$_tokens',
];

/// Returns the app's own flows produce.
const _returns = [
  '$_app?code=c',
  '$_app/?code=c',
  '$_app?error=access_denied&error_description=The+user+denied+access',
  '$_app?error=server_error&error_code=unexpected_failure'
      '&error_description=d',
  '$_app#error=access_denied&error_code=otp_expired&error_description=d',
  '$_app?error_code=otp_expired',
  '$_app?error_description=d',
  '$_site&code=c',
  '$_site&error=access_denied&error_description=d',
  '$_site#error=access_denied',
];

Uri _u(String link) => Uri.parse(link);

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Future<void> _wait([int ms = 60]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

/// Waits until [done] (the SDK works on real time here), 10 s at most.
Future<void> _until(bool Function() done) async {
  final end = DateTime.now().add(const Duration(seconds: 10));
  while (!done() && DateTime.now().isBefore(end)) {
    await _wait(10);
  }
}

void main() {
  group('on devices', () {
    test('a link that carries tokens is not an auth return', () {
      for (final link in _tokenLinks) {
        expect(AuthRedirect.isCallback(_u(link)), isFalse, reason: link);
        expect(
          AuthRedirect.callbackOn(_u(link), web: false),
          isFalse,
          reason: link,
        );
      }
    });

    test('a code or an error is', () {
      for (final link in _returns) {
        expect(AuthRedirect.isCallback(_u(link)), isTrue, reason: link);
      }
      expect(AuthRedirect.isFailure(_u('$_app?error=access_denied')), isTrue);
      expect(AuthRedirect.isFailure(_u('$_app#error=access_denied')), isTrue);
      expect(AuthRedirect.isFailure(_u('$_app?code=c')), isFalse);
    });

    test('nothing to exchange, another address, or a shared link is not', () {
      for (final link in [
        _app,
        '$_app?type=signup',
        _site,
        'https://www.oreumit.com/?code=c',
        'https://other.example/?account=1&code=c',
        'kr.oreumit.app://other?code=c',
        'https://www.oreumit.com/app/?account=1&code=c',
      ]) {
        expect(AuthRedirect.isCallback(_u(link)), isFalse, reason: link);
      }
    });
  });

  group('on the web build', () {
    test("the page's own return address keeps the SDK's rule: the e-mail "
        'confirmation comes back with its tokens in the fragment', () {
      const page = 'https://app.example/?account=1';
      for (final link in [
        '$page#$_tokens&type=signup',
        '$page&code=c',
        '$page#error=access_denied',
        '$page&error_code=otp_expired',
        '$page&error_description=d',
      ]) {
        expect(
          AuthRedirect.callbackOn(_u(link), web: true),
          isTrue,
          reason: link,
        );
      }
      expect(AuthRedirect.callbackOn(_u(page), web: true), isFalse);
      expect(
        AuthRedirect.callbackOn(_u('$page#refresh_token=r'), web: true),
        isFalse,
        reason: 'as before: not one of the SDK\'s five values',
      );
      expect(
        AuthRedirect.isEmailSignIn(_u('$page#$_tokens&type=signup')),
        isTrue,
      );
    });
  });

  group('a broken percent-escape never throws', () {
    test('the app starts on <host>/?%FF=1', () {
      final auth = AuthController(
        null,
        launchUri: _u('https://x.example/?%FF=1'),
      );
      expect(auth.state.linkError, isFalse);
      expect(auth.session, isNull);
      auth.dispose();

      // The other values are still read.
      final failed = AuthController(
        null,
        launchUri: _u('https://x.example/?%FF=1&error=access_denied'),
      );
      expect(failed.state.linkError, isTrue);
      failed.dispose();
      final hash = AuthController(
        null,
        launchUri: _u('https://x.example/?account=1#%FF=1&error=x'),
      );
      expect(hash.state.linkError, isTrue);
      hash.dispose();
    });

    test('isCallback and isFailure read around it, in the query and in the '
        'fragment', () {
      for (final web in [true, false]) {
        expect(
          AuthRedirect.callbackOn(_u('https://x.example/?%FF=1'), web: web),
          isFalse,
        );
        expect(
          AuthRedirect.callbackOn(_u('https://x.example/#%FF=1'), web: web),
          isFalse,
        );
        expect(
          AuthRedirect.callbackOn(_u('https://x.example/?%'), web: web),
          isFalse,
        );
      }
      // /?%FF=1&code=abc
      final query = _u('https://x.example/?%FF=1&code=abc');
      expect(AuthRedirect.callbackOn(query, web: true), isTrue);
      expect(AuthRedirect.isCallback(query), isFalse, reason: 'not our host');
      expect(AuthRedirect.isFailure(query), isFalse);
      expect(AuthRedirect.isCallback(_u('$_app?%FF=1&code=abc')), isTrue);
      expect(AuthRedirect.isCallback(_u('$_site&%FF=1&code=abc')), isTrue);
      expect(AuthRedirect.isFailure(_u('$_app?%FF=1&error=x')), isTrue);
      expect(AuthRedirect.isFailure(_u('$_app?%FF=1')), isFalse);

      // A fragment with a broken escape.
      final fragment = _u('$_app#%FF=1&error=access_denied');
      expect(AuthRedirect.isCallback(fragment), isTrue);
      expect(AuthRedirect.isFailure(fragment), isTrue);
      expect(AuthRedirect.isFailure(_u('$_app#%FF=1')), isFalse);
      expect(AuthRedirect.isFailure(_u('$_app#%ZZ&error=x')), isTrue);
      expect(
        AuthRedirect.isEmailSignIn(
          _u('https://x.example/#%FF=1&access_token=t&type=signup'),
        ),
        isTrue,
      );
      expect(
        AuthRedirect.callbackOn(
          _u('https://x.example/#%FF=1&access_token=t'),
          web: true,
        ),
        isTrue,
      );
    });

    test('the start-up return is read without throwing', () {
      // Not the web build here: nothing was captured, nothing is consumed.
      expect(AuthRedirectStartup.consume(), isNull);
    });
  });

  group('the social sign-in listener', () {
    late SharedPreferences prefs;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
    });

    SocialAuthService service(SocialAuthBackend backend) {
      final s = SocialAuthService(
        auth: AuthController(null),
        prefs: prefs,
        backend: backend,
        client: MockClient((req) async => http.Response('{}', 200)),
        open: (url, p) async => true,
        callbackWait: const Duration(milliseconds: 20),
      );
      addTearDown(s.dispose);
      return s;
    }

    Future<String> attempt() async {
      final stored = SocialAttempt(
        provider: SocialProvider.google,
        owner: null,
        startedAt: DateTime.now().millisecondsSinceEpoch,
      ).encode();
      await prefs.setString(SocialAttempt.prefKey, stored);
      return stored;
    }

    test('leaves a stored attempt untouched for a link with tokens: no '
        'error, no outcome, the server is not asked', () async {
      // A member Supabase would confirm, were it asked.
      final backend = FakeBackend()
        ..user = 'their-account'
        ..identities = ['google'];
      var asked = 0;
      final s = service(_Counting(backend, () => asked++));
      final stored = await attempt();
      for (final link in _tokenLinks) {
        await s.handleLink(_u(link));
        expect(s.error, '', reason: link);
        expect(s.message, '', reason: link);
        expect(s.lastReturn, isNull, reason: link);
        expect(prefs.getString(SocialAttempt.prefKey), stored, reason: link);
      }
      expect(asked, 0);
    });

    test('?code=… is taken: the attempt is classified and ended', () async {
      final backend = FakeBackend()
        ..user = 'new-member'
        ..identities = ['google'];
      final s = service(backend);
      await attempt();
      await s.handleLink(_u('$_app?code=abc'));
      expect(s.lastReturn, SocialReturn.signedIn);
      expect(s.message, SocialAuthMessages.signedIn);
      expect(prefs.containsKey(SocialAttempt.prefKey), isFalse);
    });

    test(
      '?error=…&error_description=… is taken and shows the failure',
      () async {
        final s = service(FakeBackend());
        await attempt();
        await s.handleLink(
          _u('$_app?error=access_denied&error_description=The+user+denied'),
        );
        expect(s.lastReturn, SocialReturn.failed);
        expect(s.error, SocialAuthMessages.failed);
        expect(s.message, '');
        expect(prefs.containsKey(SocialAttempt.prefKey), isFalse);
      },
    );
  });

  test('the SDK behind the gate: a tapped link with tokens stores no '
      'session and asks Supabase nothing; an error return and a code '
      'still arrive', () async {
    // The link stream of the app_links plugin, fed by the test.
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const events = EventChannel('com.llfbandit.app_links/events');
    final listening = Completer<MockStreamHandlerEventSink>();
    messenger.setMockStreamHandler(
      events,
      MockStreamHandler.inline(
        onListen: (arguments, sink) {
          if (!listening.isCompleted) listening.complete(sink);
        },
      ),
    );
    addTearDown(() => messenger.setMockStreamHandler(events, null));

    final seen = <http.Request>[];
    final secrets = MemorySecretStorage();
    // The options of SupabaseBootstrap.initialize, over a fake Supabase
    // that would confirm the link's tokens.
    final supabase = await Supabase.initialize(
      url: ApiConfig.supabaseUrl,
      publishableKey: ApiConfig.supabasePublishableKey,
      httpClient: MockClient((request) async {
        seen.add(request);
        final path = request.url.path;
        if (path.endsWith('/auth/v1/user')) {
          return _json(sessionJson('their-account')['user'] as Object);
        }
        if (path.endsWith('/auth/v1/token')) {
          return _json(sessionJson('member-1'));
        }
        return _json({'msg': 'not found'}, 404);
      }),
      authOptions: FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
        localStorage: SecureSessionStorage(secrets),
        pkceAsyncStorage: SecurePkceStorage(secrets),
        detectSessionInUriPredicate: AuthRedirect.isCallback,
        autoRefreshToken: false,
      ),
      debug: false,
    );
    addTearDown(supabase.dispose);
    final client = supabase.client.auth;
    final auth = AuthController(client);
    addTearDown(auth.dispose);
    final sink = await listening.future.timeout(const Duration(seconds: 5));

    for (final link in _tokenLinks) {
      sink.success(link);
      await _wait(10);
      expect(client.currentSession, isNull, reason: link);
    }
    await _wait();
    expect(seen, isEmpty, reason: 'no link reached the SDK');
    expect(client.currentSession, isNull);
    expect(auth.userId, isNull);
    expect(auth.state.linkError, isFalse);
    expect(await secrets.read(SecureSessionStorage.key), isNull);

    // An error return reaches the SDK and the screen says so. The links
    // come in order, so by now the ones before it were looked at too.
    sink.success('$_app?error=access_denied&error_description=No');
    await _until(() => auth.state.linkError);
    expect(auth.state.linkError, isTrue, reason: 'shown by the account screen');
    expect(client.currentSession, isNull);
    expect(seen, isEmpty);
    expect(await secrets.read(SecureSessionStorage.key), isNull);

    // A code is exchanged with the verifier this device kept.
    await secrets.write('supabase.auth.token-code-verifier', 'verifier-1');
    sink.success('$_app?code=one-time-code');
    await _until(() => auth.userId != null);
    await _until(() => secrets.values.containsKey(SecureSessionStorage.key));
    final exchange = seen.single;
    expect(exchange.url.path, endsWith('/auth/v1/token'));
    expect(exchange.url.queryParameters['grant_type'], 'pkce');
    expect(jsonDecode(exchange.body), {
      'auth_code': 'one-time-code',
      'code_verifier': 'verifier-1',
    });
    expect(auth.userId, 'member-1');
    expect(auth.state.linkError, isFalse);
    expect(await secrets.read(SecureSessionStorage.key), isNotNull);

    // Signed in: a link with someone else's tokens changes nothing.
    sink.success('$_app#$_tokens');
    await _wait();
    expect(seen, hasLength(1));
    expect(auth.userId, 'member-1');
  });
}

/// Counts the calls that ask the server about the user.
class _Counting implements SocialAuthBackend {
  _Counting(this.inner, this.onAsk);
  final SocialAuthBackend inner;
  final void Function() onAsk;

  @override
  Future<SocialUser?> verifiedUser() {
    onAsk();
    return inner.verifiedUser();
  }

  @override
  Future<String?> sessionUserId() {
    onAsk();
    return inner.sessionUserId();
  }

  @override
  Future<String> signInUrl(
    SocialProvider provider, {
    required String redirectTo,
    required Map<String, String> queryParams,
  }) => inner.signInUrl(
    provider,
    redirectTo: redirectTo,
    queryParams: queryParams,
  );

  @override
  Future<String> linkUrl(
    SocialProvider provider, {
    required String redirectTo,
    required Map<String, String> queryParams,
  }) =>
      inner.linkUrl(provider, redirectTo: redirectTo, queryParams: queryParams);
}
