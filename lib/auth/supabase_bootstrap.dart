import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app/locations.dart' show isSharePath;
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

  /// The SDK's default rule: any of access_token / code / error / error_code /
  /// error_description in the query or fragment. On devices only links to
  /// the callback (or the site with ?account) are treated as auth returns so
  /// universal links for other routes are left to the router.
  ///
  /// A shared link (https://www.oreumit.com/app/?…) is never an auth return,
  /// whatever it carries: the web removes these values from such a link
  /// before its auth client can see them (client/lib/share-link.ts
  /// appLinkPath · AUTH_KEYS), and the router ignores them too
  /// (lib/app/locations.dart shareRoot).
  static bool isCallback(Uri uri) {
    final fragment = _splitFragment(uri.fragment);
    bool has(String k) =>
        uri.queryParameters.containsKey(k) || fragment.containsKey(k);
    final carries =
        has('access_token') ||
        has('code') ||
        has('error') ||
        has('error_code') ||
        has('error_description');
    if (!carries) return false;
    if (kIsWeb) return true;
    return (uri.scheme == scheme && uri.host == host) ||
        (uri.scheme == 'https' &&
            uri.host == 'www.oreumit.com' &&
            !isSharePath(uri.path) &&
            uri.queryParameters.containsKey('account'));
  }

  /// An error return (`#error=…` or `?error=…`).
  static bool isFailure(Uri uri) =>
      uri.queryParameters.containsKey('error') ||
      _splitFragment(uri.fragment).containsKey('error');

  /// The e-mail confirmation / magic link type (`#type=signup|magiclink`).
  static bool isEmailSignIn(Uri uri) => const {
    'signup',
    'magiclink',
  }.contains(_splitFragment(uri.fragment)['type']);

  static Map<String, String> _splitFragment(String f) {
    try {
      return Uri.splitQueryString(f);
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
