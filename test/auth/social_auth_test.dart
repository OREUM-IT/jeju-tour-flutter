import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/auth/auth_controller.dart';
import 'package:jeju_tour_flutter/auth/member_headers.dart';
import 'package:jeju_tour_flutter/auth/member_nickname.dart';
import 'package:jeju_tour_flutter/auth/naver_profile_sync.dart';
import 'package:jeju_tour_flutter/auth/social_auth.dart';
import 'package:jeju_tour_flutter/auth/social_auth_service.dart';
import 'package:jeju_tour_flutter/auth/supabase_bootstrap.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/models/meta.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The web's scripts/test-social-auth.ts fake: records which call was made.
class FakeBackend implements SocialAuthBackend {
  String? user = 'existing-member';
  List<String> identities = [];
  String? session;
  Object? linkError;
  final calls = <(String, SocialProvider, String, Map<String, String>)>[];

  @override
  Future<SocialUser?> verifiedUser() async =>
      user == null ? null : (id: user!, identities: identities);

  @override
  Future<String?> sessionUserId() async => session;

  @override
  Future<String> signInUrl(
    SocialProvider provider, {
    required String redirectTo,
    required Map<String, String> queryParams,
  }) async {
    calls.add(('signin', provider, redirectTo, queryParams));
    return 'https://auth.example/login';
  }

  @override
  Future<String> linkUrl(
    SocialProvider provider, {
    required String redirectTo,
    required Map<String, String> queryParams,
  }) async {
    if (linkError != null) throw linkError!;
    calls.add(('link', provider, redirectTo, queryParams));
    return 'https://auth.example/link';
  }
}

Map<String, dynamic> sessionJson(
  String id, {
  List<String> providers = const [],
}) => {
  'access_token': 'token-$id',
  'token_type': 'bearer',
  'expires_in': 3600,
  'expires_at':
      DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
      1000,
  'refresh_token': 'refresh-$id',
  'provider_token': 'naver-token',
  'user': {
    'id': id,
    'aud': 'authenticated',
    'created_at': '2026-11-01T00:00:00Z',
    'last_sign_in_at': '2026-11-25T01:00:00Z',
    'app_metadata': {'providers': providers},
    'user_metadata': {},
    'identities': [
      for (final p in providers)
        {
          'id': '$p-$id',
          'identity_id': '$p-$id',
          'user_id': id,
          'provider': p,
          'identity_data': {},
          'created_at': '2026-11-01T00:00:00Z',
          'last_sign_in_at': '2026-11-25T01:00:00Z',
          'updated_at': '2026-11-25T01:00:00Z',
        },
    ],
  },
};

GoTrueClient gotrue(MockClientHandler handler) => GoTrueClient(
  url: '${ApiConfig.supabaseUrl}/auth/v1',
  headers: {'apikey': ApiConfig.supabasePublishableKey},
  httpClient: MockClient(handler),
  asyncStorage: SecurePkceStorage(MemorySecretStorage()),
  autoRefreshToken: false,
);

ApiClient api(MockClientHandler handler) => ApiClient(
  client: MockClient(handler),
  baseUri: Uri.parse('https://www.oreumit.com/api/'),
  cookies: CommunityCookieJar(storage: MemorySecretStorage()),
);

http.Response json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json'},
);

void main() {
  const redirect = 'https://www.oreumit.com/?account=1';

  test(
    'sign-in vs linking per provider, owner checks, query parameters',
    () async {
      for (final provider in SocialProvider.values) {
        final auth = FakeBackend();
        expect(
          await beginSocialAuth(auth, provider, 'existing-member', redirect),
          'https://auth.example/link',
        );
        expect(auth.calls.single.$1, 'link');
        expect(auth.calls.single.$2, provider);
        expect(auth.calls.single.$3, redirect);
        expect(
          auth.calls.single.$4,
          provider == SocialProvider.kakao
              ? {'scope': '', 'prompt': 'login'}
              : provider == SocialProvider.google
              ? {'prompt': 'select_account'}
              : <String, String>{},
        );
        auth.calls.clear();
        await beginSocialAuth(auth, provider, null, redirect);
        expect(auth.calls.single.$1, 'signin');
        auth.calls.clear();
        await expectLater(
          beginSocialAuth(auth, provider, 'other-member', redirect),
          throwsA(
            isA<SocialAuthException>().having(
              (e) => e.code,
              'code',
              'account_changed',
            ),
          ),
        );
        expect(auth.calls, isEmpty);
        auth.session = 'existing-member';
        await expectLater(
          beginSocialAuth(auth, provider, null, redirect),
          throwsA(
            isA<SocialAuthException>().having(
              (e) => e.code,
              'code',
              'account_changed',
            ),
          ),
        );
        auth.linkError = const SocialAuthException('identity_already_exists');
        await expectLater(
          beginSocialAuth(auth, provider, 'existing-member', redirect),
          throwsA(
            isA<SocialAuthException>().having(
              (e) => e.code,
              'code',
              'identity_already_exists',
            ),
          ),
        );

        final attempt = SocialAttempt(
          provider: provider,
          owner: 'existing-member',
          startedAt: DateTime.now().millisecondsSinceEpoch,
        );
        expect(
          socialReturnResult(attempt, 'existing-member', [provider.id]),
          SocialReturn.linked,
        );
        expect(
          socialReturnResult(attempt, 'other-member', [provider.id]),
          SocialReturn.mismatch,
        );
        expect(
          socialReturnResult(attempt, 'existing-member', []),
          SocialReturn.failed,
        );
        expect(socialReturnResult(attempt, null, null), SocialReturn.failed);
        final signIn = SocialAttempt(
          provider: provider,
          owner: null,
          startedAt: attempt.startedAt,
        );
        expect(
          socialReturnResult(signIn, 'new-member', [provider.id]),
          SocialReturn.signedIn,
        );
      }
    },
  );

  test(
    'the real SDK keeps scope="" for Kakao and custom: identifiers unchanged',
    () async {
      final backend = GoTrueSocialBackend(gotrue((_) async => json({})));
      final kakao = Uri.parse(
        await beginSocialAuth(backend, SocialProvider.kakao, null, redirect),
      );
      expect(kakao.path, '/auth/v1/authorize');
      expect(kakao.queryParameters['provider'], 'kakao');
      expect(kakao.queryParameters.containsKey('scope'), isTrue);
      expect(kakao.queryParameters['scope'], '');
      expect(kakao.queryParameters.containsKey('scopes'), isFalse);
      expect(kakao.queryParameters['prompt'], 'login');
      expect(kakao.queryParameters['redirect_to'], redirect);
      expect(kakao.queryParameters['code_challenge_method'], 's256');
      final naver = Uri.parse(
        await beginSocialAuth(backend, SocialProvider.naver, null, redirect),
      );
      expect(naver.queryParameters['provider'], 'custom:naver');
      expect(naver.queryParameters.containsKey('scope'), isFalse);
      for (final p in [
        SocialProvider.line,
        SocialProvider.lineTw,
        SocialProvider.lineTh,
      ]) {
        final u = Uri.parse(
          await beginSocialAuth(backend, p, null, AuthRedirect.native),
        );
        expect(u.queryParameters['provider'], p.id);
        expect(
          u.queryParameters['redirect_to'],
          'kr.oreumit.app://auth-callback',
        );
      }
      final google = Uri.parse(
        await beginSocialAuth(backend, SocialProvider.google, null, redirect),
      );
      expect(google.queryParameters['prompt'], 'select_account');
    },
  );

  test(
    'linking with the SDK asks /user/identities/authorize with the member token',
    () async {
      final seen = <http.Request>[];
      final auth = gotrue((req) async {
        seen.add(req);
        if (req.url.path.endsWith('/user')) {
          return json(sessionJson('m1')['user']);
        }
        return json({'url': 'https://nid.naver.com/oauth?x=1'});
      });
      await auth.setInitialSession(jsonEncode(sessionJson('m1')));
      final url = await beginSocialAuth(
        GoTrueSocialBackend(auth),
        SocialProvider.naver,
        'm1',
        redirect,
      );
      expect(url, 'https://nid.naver.com/oauth?x=1');
      final link = seen.last;
      expect(link.url.path, '/auth/v1/user/identities/authorize');
      expect(link.url.queryParameters['provider'], 'custom:naver');
      expect(link.url.queryParameters['skip_http_redirect'], 'true');
      expect(link.headers['Authorization'], 'Bearer token-m1');
    },
  );

  test(
    'provider switches: Supabase settings OR /api/config for custom providers',
    () {
      final cfg = AppConfig.fromJson({
        'naverLogin': true,
        'lineLogin': true,
        'lineProviders': ['custom:line', 'custom:line-tw'],
      });
      // Both sources have answered (SocialAuth.tsx on()).
      Map<SocialProvider, bool> answered(Object? settings, AppConfig? config) =>
          const SocialSwitches()
              .withSettings(settings)
              .withConfig(config)
              .enabled;
      final on = answered({
        'external': {'google': true, 'kakao': false, 'custom:line-th': true},
      }, cfg);
      expect(on[SocialProvider.google], isTrue);
      expect(on[SocialProvider.kakao], isFalse);
      expect(on[SocialProvider.naver], isTrue);
      expect(on[SocialProvider.line], isTrue);
      expect(on[SocialProvider.lineTw], isTrue);
      expect(on[SocialProvider.lineTh], isTrue);
      final legacy = answered({}, AppConfig.fromJson({'lineLogin': true}));
      expect(legacy[SocialProvider.line], isTrue);
      expect(legacy[SocialProvider.lineTw], isFalse);
      expect(answered(null, null).values.every((v) => !v), isTrue);
      expect(LineRegion.ordered(on, 'zh-TW').map((r) => r.id), [
        'tw',
        'jp',
        'th',
      ]);
      expect(LineRegion.ordered(on, 'ko').map((r) => r.id), ['jp', 'tw', 'th']);
    },
  );

  test('callback links: scheme, failure and e-mail types', () {
    expect(
      AuthRedirect.isCallback(
        Uri.parse('kr.oreumit.app://auth-callback?code=abc'),
      ),
      isTrue,
    );
    // Tokens in a link are not an auth return on a device: the app signs
    // in with PKCE (callback_links_test.dart).
    expect(
      AuthRedirect.isCallback(
        Uri.parse('kr.oreumit.app://auth-callback#access_token=x'),
      ),
      isFalse,
    );
    expect(
      AuthRedirect.isCallback(Uri.parse('kr.oreumit.app://other?code=abc')),
      isFalse,
    );
    expect(
      AuthRedirect.isCallback(Uri.parse('kr.oreumit.app://auth-callback')),
      isFalse,
    );
    expect(
      AuthRedirect.isCallback(
        Uri.parse('https://www.oreumit.com/?account=1&code=x'),
      ),
      isTrue,
    );
    expect(
      AuthRedirect.isCallback(Uri.parse('https://www.oreumit.com/?code=x')),
      isFalse,
    );
    expect(
      AuthRedirect.isFailure(
        Uri.parse('kr.oreumit.app://auth-callback#error=access_denied'),
      ),
      isTrue,
    );
    expect(
      AuthRedirect.isEmailSignIn(
        Uri.parse('kr.oreumit.app://auth-callback#access_token=x&type=signup'),
      ),
      isTrue,
    );
  });

  group('service', () {
    late SharedPreferences prefs;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
    });

    SocialAuthService service(
      FakeBackend backend, {
      List<Uri>? opened,
      String? settings,
    }) => SocialAuthService(
      auth: AuthController(null),
      prefs: prefs,
      backend: backend,
      client: MockClient((req) async {
        expect(req.url.toString(), '${ApiConfig.supabaseUrl}/auth/v1/settings');
        expect(req.headers['apikey'], ApiConfig.supabasePublishableKey);
        return http.Response(
          settings ?? '{"external":{"google":true,"kakao":true}}',
          200,
        );
      }),
      open: (url, p) async {
        opened?.add(url);
        return true;
      },
      callbackWait: const Duration(milliseconds: 20),
    );

    test(
      'start persists the attempt, opens the URL; the callback classifies it',
      () async {
        final backend = FakeBackend()..user = null;
        final opened = <Uri>[];
        final s = service(backend, opened: opened);
        await s.start(SocialProvider.naver);
        expect(opened, isEmpty, reason: 'naver needs an answer that it is on');
        await s.loadProviders();
        expect(s.providers[SocialProvider.google], isTrue);
        expect(s.providers[SocialProvider.naver], isFalse);
        await s.start(SocialProvider.naver);
        expect(opened, isEmpty, reason: 'naver is off');
        await s.start(SocialProvider.google);
        expect(opened.single.toString(), 'https://auth.example/login');
        expect(backend.calls.single.$3, AuthRedirect.native);
        final attempt = s.readAttempt();
        expect(attempt?.provider, SocialProvider.google);
        expect(attempt?.owner, isNull);
        // Back from the browser as a new member with a Google identity.
        backend.user = 'new-member';
        backend.identities = ['google'];
        await s.handleLink(
          Uri.parse('kr.oreumit.app://auth-callback?code=abc'),
        );
        expect(s.lastReturn, SocialReturn.signedIn);
        expect(s.message, SocialAuthMessages.signedIn);
        expect(s.readAttempt(), isNull);
      },
    );

    test('an error return or a missing attempt reports failure', () async {
      final backend = FakeBackend();
      final s = service(backend);
      await s.handleLink(
        Uri.parse('kr.oreumit.app://auth-callback#error=access_denied'),
      );
      expect(s.error, SocialAuthMessages.failed);
      await prefs.setString(
        SocialAttempt.prefKey,
        SocialAttempt(
          provider: SocialProvider.kakao,
          owner: 'm1',
          startedAt: DateTime.now().millisecondsSinceEpoch,
        ).encode(),
      );
      backend.user = 'm2';
      backend.identities = ['kakao'];
      expect(await s.finishCallback(), SocialReturn.mismatch);
      expect(s.error, SocialAuthMessages.mismatch);
    });

    test('settings failure is reported for a retry button', () async {
      final s = SocialAuthService(
        auth: AuthController(null),
        prefs: prefs,
        backend: FakeBackend(),
        client: MockClient((_) async => http.Response('nope', 500)),
      );
      await s.loadProviders();
      expect(s.settingsError, isTrue);
      // 답을 받지 못하면 Google · 카카오를 끈다 (no config source here either).
      expect(s.providers.values.every((v) => !v), isTrue);
      expect(s.switches.external, isNull);
    });

    test(
      'start errors map to the web messages and clear the attempt',
      () async {
        final backend = FakeBackend()
          ..linkError = const SocialAuthException('identity_already_exists');
        expect(
          SocialAuthMessages.forStartError('manual_linking_disabled'),
          SocialAuthMessages.linkingDisabled,
        );
        expect(
          SocialAuthMessages.forStartError('x'),
          SocialAuthMessages.failed,
        );
        final s = service(backend);
        await s.loadProviders();
        // Signed out with a FakeBackend session → account_changed.
        backend.session = 'someone';
        await s.start(SocialProvider.kakao);
        expect(s.error, SocialAuthMessages.mismatch);
        expect(prefs.containsKey(SocialAttempt.prefKey), isFalse);
        expect(s.busy, isNull);
      },
    );
  });

  group('session', () {
    test(
      'memberHeaders: Bearer for the expected member, else the sign-in message',
      () async {
        final auth = gotrue((_) async => json({}));
        final c = AuthController(auth);
        await expectLater(
          memberHeaders(c),
          throwsA(
            isA<ApiException>().having(
              (e) => e.message,
              'message',
              '로그인 후 이용해 주세요.',
            ),
          ),
        );
        await auth.setInitialSession(jsonEncode(sessionJson('m1')));
        await Future<void>.delayed(Duration.zero);
        expect(c.userId, 'm1');
        expect(await memberHeaders(c), {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer token-m1',
        });
        expect(await memberHeaders(c, 'm1'), contains('Authorization'));
        await expectLater(memberHeaders(c, 'm2'), throwsA(isA<ApiException>()));
        expect(await c.accessToken(), 'token-m1');
      },
    );

    test('the account-change bus reports previous and next members', () async {
      final auth = gotrue((_) async => json({}));
      final c = AuthController(auth);
      final changes = <(String?, String?)>[];
      final off = c.onUserChanged((a, b) => changes.add((a, b)));
      await auth.setInitialSession(jsonEncode(sessionJson('m1')));
      await Future<void>.delayed(Duration.zero);
      await auth.setInitialSession(jsonEncode(sessionJson('m1')));
      await Future<void>.delayed(Duration.zero);
      await auth.setInitialSession(jsonEncode(sessionJson('m2')));
      await Future<void>.delayed(Duration.zero);
      expect(changes, [(null, 'm1'), ('m1', 'm2')]);
      off();
      expect(c.state.loading, isFalse);
      expect(AuthController(null).state.signedIn, isFalse);
    });

    test('account error copy matches the web', () {
      expect(
        accountErrorMessage('invalid_credentials', AccountMode.login),
        '이메일 또는 비밀번호를 확인해 주세요.',
      );
      expect(
        accountErrorMessage(null, AccountMode.signup),
        '메일 발송 또는 회원가입을 완료하지 못했습니다. 잠시 후 다시 시도해 주세요.',
      );
      expect(
        accountErrorMessage(null, AccountMode.login),
        '요청을 완료하지 못했습니다. 다시 시도해 주세요.',
      );
    });

    test(
      'Naver sync: once per sign-in, only for Naver members with a token',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final bodies = <Map<String, dynamic>>[];
        final published = <(String, String)>[];
        final sync = NaverProfileSync(
          api((req) async {
            expect(req.url.path, '/api/member/profile/naver');
            expect(req.headers['Authorization'], 'Bearer token-m1');
            bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
            return json({
              'success': true,
              'updated': true,
              'data': {'nickname': '한라봉'},
            });
          }),
          prefs: prefs,
          onNickname: (u, n) => published.add((u, n)),
        );
        final auth = gotrue((_) async => json({}));
        await auth.setInitialSession(
          jsonEncode(sessionJson('m1', providers: ['custom:naver'])),
        );
        final s = NaverProfileSync.fromSession(auth.currentSession!);
        expect(await sync.sync(s), isTrue);
        expect(bodies.single, {'providerToken': 'naver-token'});
        expect(published, [('m1', '한라봉')]);
        expect(await sync.sync(s), isFalse, reason: 'same sign-in');
        final other = (
          userId: 'm1',
          accessToken: 'token-m1',
          providerToken: 'naver-token',
          lastSignInAt: '2026-11-25T01:00:00Z',
          identityProviders: <String>['kakao'],
          appProviders: <String>[],
        );
        expect(
          await NaverProfileSync(api((_) async => json({}))).sync(other),
          isFalse,
        );
      },
    );

    test('nickname: fetched for the member, a published one wins', () async {
      final auth = gotrue((_) async => json({}));
      final c = AuthController(auth);
      final release = Completer<void>();
      final n = MemberNicknameService(
        api((req) async {
          expect(req.url.path, '/api/member/profile');
          expect(req.headers['Authorization'], 'Bearer token-m1');
          await release.future;
          return json({
            'success': true,
            'data': {'nickname': '서버 별명', 'phone': '010'},
          });
        }),
        c,
      );
      expect(n.nickname, '');
      await auth.setInitialSession(jsonEncode(sessionJson('m1')));
      await Future<void>.delayed(Duration.zero);
      n.publish('m1', '방금 저장');
      release.complete();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(n.nickname, '방금 저장');
      n.publish('m2', '남의 별명');
      expect(n.nickname, '방금 저장');
    });
  });
}
