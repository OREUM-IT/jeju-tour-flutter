import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app/locations.dart' show isSharePath, queryOf;
import '../core/api/api_config.dart';
import '../core/api/cookie_jar.dart';

/// Deep-link callback for native OAuth, e-mail confirmation and password
/// reset. Must be in the Supabase Auth redirect allow-list (admin task):
/// `kr.oreumit.app://auth-callback`. Registered in AndroidManifest.xml
/// (intent filter) and ios/Runner/Info.plist (CFBundleURLTypes).
abstract final class AuthRedirect {
  static const scheme = 'kr.oreumit.app';
  static const host = 'auth-callback';
  static const native = '$scheme://$host';

  /// Where Supabase sends the browser back: the web's `/?account=1` on
  /// Flutter web, the app scheme on devices.
  static String get url => kIsWeb ? '${Uri.base.origin}/?account=1' : native;

  /// Whether [uri] is an auth return the SDK may act on — the one gate
  /// between a received link and the SDK: supabase_flutter hands a link to
  /// `getSessionFromUrl` only when this says yes
  /// (`detectSessionInUriPredicate`), and the social sign-in listener asks
  /// it too.
  ///
  /// **On devices** a link is an auth return only when
  /// - it is the app's callback (`kr.oreumit.app://auth-callback`) or the
  ///   site with `?account`, never a shared link
  ///   (https://www.oreumit.com/app/?…: the web removes the auth values from
  ///   such a link before its auth client can see them —
  ///   client/lib/share-link.ts appLinkPath · AUTH_KEYS — and the router
  ///   ignores them too, lib/app/locations.dart shareRoot);
  /// - it carries `code`, or `error` / `error_code` / `error_description`;
  /// - and it carries neither `access_token` nor `refresh_token`, in the
  ///   query or the fragment.
  ///
  /// The app signs in with PKCE, so what comes back is a one-time code that
  /// only this device's stored verifier can turn into a session. The SDK
  /// would also store a session from tokens written into a link, whatever
  /// the flow — anyone could then sign the app into their own account with
  /// a link to tap. The web's Capacitor app passes on `code` and the error
  /// values only (client/lib/app-auth.ts appReturnPath: 토큰은 넘기지
  /// 않는다); a link with tokens is refused whole, also when it carries a
  /// code as well.
  ///
  /// **On the web build** the page's own address is the return and the
  /// SDK's default rule stays (any of access_token / code / error /
  /// error_code / error_description), as the web site's own auth client
  /// takes it: the e-mail confirmation return this build handles
  /// ([isEmailSignIn], `#…&type=signup`) has its tokens in the fragment.
  ///
  /// Never throws: the query is read with [queryOf] and the fragment the
  /// same way, so a broken percent-escape (`/?%FF=1`) neither stops the
  /// start nor hides the other values.
  static bool isCallback(Uri uri) => callbackOn(uri, web: kIsWeb);

  /// [isCallback] for the web build ([web]) or for devices.
  @visibleForTesting
  static bool callbackOn(Uri uri, {required bool web}) {
    final query = queryOf(uri);
    final fragment = _fragmentOf(uri);
    bool has(String k) => query.containsKey(k) || fragment.containsKey(k);
    final returns =
        has('code') ||
        has('error') ||
        has('error_code') ||
        has('error_description');
    if (web) return returns || has('access_token');
    if (!returns || has('access_token') || has('refresh_token')) return false;
    return (uri.scheme == scheme && uri.host == host) ||
        (uri.scheme == 'https' &&
            uri.host == 'www.oreumit.com' &&
            !isSharePath(uri.path) &&
            query.containsKey('account'));
  }

  /// An error return (`#error=…` or `?error=…`).
  static bool isFailure(Uri uri) =>
      queryOf(uri).containsKey('error') ||
      _fragmentOf(uri).containsKey('error');

  /// The e-mail confirmation / magic link type (`#type=signup|magiclink`).
  static bool isEmailSignIn(Uri uri) =>
      const {'signup', 'magiclink'}.contains(_fragmentOf(uri)['type']);

  /// The fragment's `key=value` pairs, read as [queryOf] reads a query: a
  /// pair that cannot be decoded is kept as written and does not hide the
  /// others.
  static Map<String, String> _fragmentOf(Uri uri) {
    try {
      return queryOf(Uri(query: uri.fragment));
    } catch (_) {
      return const {};
    }
  }
}

/// The page address the web app was opened with, captured before the SDK
/// strips the auth parameters from it (auth.ts reads it at module load).
abstract final class AuthRedirectStartup {
  static Uri? _initial;
  static bool _consumed = false;

  /// Call first thing in main() (web).
  static void capture() => _initial ??= kIsWeb ? Uri.base : null;

  static Uri? get initial {
    capture();
    return _initial;
  }

  /// The start-up auth return, once per process (null otherwise).
  static Uri? consume() {
    final uri = initial;
    if (_consumed || uri == null || !AuthRedirect.isCallback(uri)) return null;
    _consumed = true;
    return uri;
  }
}

/// Session persistence in the Keychain / Keystore (native). The session holds
/// a refresh token, so it is a credential.
class SecureSessionStorage extends LocalStorage {
  SecureSessionStorage([SecretStorage? storage])
    : _storage = storage ?? SecureSecretStorage();

  static final key =
      'sb-${Uri.parse(ApiConfig.supabaseUrl).host.split('.').first}-auth-token';

  final SecretStorage _storage;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async => (await _storage.read(key)) != null;

  @override
  Future<String?> accessToken() => _storage.read(key);

  @override
  Future<void> removePersistedSession() => _storage.delete(key);

  @override
  Future<void> persistSession(String persistSessionString) =>
      _storage.write(key, persistSessionString);
}

/// PKCE code-verifier storage in secure storage (native).
class SecurePkceStorage extends GotrueAsyncStorage {
  SecurePkceStorage([SecretStorage? storage])
    : _storage = storage ?? SecureSecretStorage();
  final SecretStorage _storage;

  @override
  Future<String?> getItem({required String key}) => _storage.read(key);

  @override
  Future<void> setItem({required String key, required String value}) =>
      _storage.write(key, value);

  @override
  Future<void> removeItem({required String key}) => _storage.delete(key);
}

/// Initialises supabase_flutter once with the public project URL and
/// publishable key (src/shared/supabase.ts). PKCE flow; the SDK watches deep
/// links ([AuthRedirect.isCallback]) and exchanges the code itself.
abstract final class SupabaseBootstrap {
  static Future<SupabaseClient>? _init;
  static SupabaseClient? _client;

  /// The client once [initialize] finished (null before, and in tests).
  static SupabaseClient? get client => _client;

  static Future<SupabaseClient> initialize() => _init ??= () async {
    final s = await Supabase.initialize(
      url: ApiConfig.supabaseUrl,
      publishableKey: ApiConfig.supabasePublishableKey,
      authOptions: FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
        localStorage: kIsWeb ? null : SecureSessionStorage(),
        pkceAsyncStorage: kIsWeb ? null : SecurePkceStorage(),
        detectSessionInUriPredicate: AuthRedirect.isCallback,
      ),
      debug: false,
    );
    return _client = s.client;
  }();
}
