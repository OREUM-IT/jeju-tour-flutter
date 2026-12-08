// A shared link (https://www.oreumit.com/app/?…) is never an auth return.
//
// The web's Capacitor app strips code / error / access_token from such a
// link before its auth client can see them (client/lib/share-link.ts
// AUTH_KEYS · appLinkPath · installAppLinkOpen). Here the router ignores
// them (lib/app/locations.dart shareRoot) and the auth layer — the Supabase
// SDK's link listener (detectSessionInUriPredicate) and the social sign-in
// listener, both through AuthRedirect.isCallback — refuses the link.
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/auth/auth_controller.dart';
import 'package:jeju_tour_flutter/auth/social_auth.dart';
import 'package:jeju_tour_flutter/auth/social_auth_service.dart';
import 'package:jeju_tour_flutter/auth/supabase_bootstrap.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoBackend implements SocialAuthBackend {
  var asked = 0;
  @override
  Future<SocialUser?> verifiedUser() async {
    asked++;
    return null;
  }

  @override
  Future<String?> sessionUserId() async {
    asked++;
    return null;
  }

  @override
  Future<String> signInUrl(
    SocialProvider provider, {
    required String redirectTo,
    required Map<String, String> queryParams,
  }) => throw UnimplementedError();

  @override
  Future<String> linkUrl(
    SocialProvider provider, {
    required String redirectTo,
    required Map<String, String> queryParams,
  }) => throw UnimplementedError();
}

const _shareLinks = [
  'https://www.oreumit.com/app/?account=1&code=c',
  'https://www.oreumit.com/app/?account=1&error=x',
  'https://www.oreumit.com/app/?account=1&error=access_denied'
      '&error_code=400&error_description=d',
  'https://www.oreumit.com/app?account=1#access_token=t',
  'https://www.oreumit.com/app/?account=1#access_token=t&type=signup',
  'https://www.oreumit.com/app/x?account=1&code=c',
];

void main() {
  test('isCallback refuses a link on the share path, whatever it carries', () {
    for (final link in _shareLinks) {
      expect(AuthRedirect.isCallback(Uri.parse(link)), isFalse, reason: link);
    }
  });

  test('the site root with ?account and the app scheme stay auth returns', () {
    for (final link in [
      'https://www.oreumit.com/?account=1&code=c',
      'https://www.oreumit.com?account=1&code=c',
      'https://www.oreumit.com/?account=1&error=x',
      'kr.oreumit.app://auth-callback?code=c',
      'kr.oreumit.app://auth-callback#error=access_denied',
      // The app scheme has no share path: its path is not looked at.
      'kr.oreumit.app://auth-callback/app/?code=c',
    ]) {
      expect(AuthRedirect.isCallback(Uri.parse(link)), isTrue, reason: link);
    }
    // Only /app and /app/… are the share path (share-link.ts isSharePath).
    expect(
      AuthRedirect.isCallback(
        Uri.parse('https://www.oreumit.com/apple?account=1&code=c'),
      ),
      isTrue,
    );
    // Tokens in a link are not an auth return on a device, on any path
    // (callback_links_test.dart): the app signs in with PKCE.
    expect(
      AuthRedirect.isCallback(
        Uri.parse('https://www.oreumit.com/?account=1#access_token=t'),
      ),
      isFalse,
    );
    // As before: no ?account, or nothing to exchange, is not a callback.
    expect(
      AuthRedirect.isCallback(Uri.parse('https://www.oreumit.com/?code=c')),
      isFalse,
    );
    expect(
      AuthRedirect.isCallback(Uri.parse('https://www.oreumit.com/?account=1')),
      isFalse,
    );
  });

  test('the social sign-in listener leaves an attempt in flight alone and '
      'shows no error for a share link', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final backend = _NoBackend();
    final s = SocialAuthService(
      auth: AuthController(null),
      prefs: prefs,
      backend: backend,
      client: MockClient((req) async => http.Response('{}', 200)),
      open: (url, p) async => true,
      callbackWait: const Duration(milliseconds: 20),
    );
    addTearDown(s.dispose);
    final stored = SocialAttempt(
      provider: SocialProvider.google,
      owner: null,
      startedAt: DateTime.now().millisecondsSinceEpoch,
    ).encode();
    await prefs.setString(SocialAttempt.prefKey, stored);

    for (final link in _shareLinks) {
      await s.handleLink(Uri.parse(link));
      expect(s.error, '', reason: link);
      expect(s.lastReturn, isNull, reason: link);
      expect(prefs.getString(SocialAttempt.prefKey), stored, reason: link);
    }
    expect(backend.asked, 0);

    // The real error return still ends the attempt.
    await s.handleLink(
      Uri.parse('https://www.oreumit.com/?account=1&error=access_denied'),
    );
    expect(s.error, SocialAuthMessages.failed);
    expect(prefs.containsKey(SocialAttempt.prefKey), isFalse);
  });
}
