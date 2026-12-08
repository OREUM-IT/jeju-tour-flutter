import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Minimal async key/value storage for credentials.
abstract interface class SecretStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// A [SecretStorage] that can also list its keys (one-off clean-ups, see
/// `SecureSessionStorage.dropOtherProjects`).
abstract interface class ListableSecretStorage implements SecretStorage {
  Future<Set<String>> keys();
}

/// Secure storage (Keychain / Keystore) — the guest cookie is a credential.
class SecureSecretStorage implements ListableSecretStorage {
  SecureSecretStorage([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _storage;
  @override
  Future<String?> read(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } catch (_) {
      // Keychain unavailable — keep the in-memory copy for this run.
    }
  }

  @override
  Future<void> delete(String key) async {
    try {
      await _storage.delete(key: key);
    } catch (_) {}
  }

  @override
  Future<Set<String>> keys() async {
    try {
      return (await _storage.readAll()).keys.toSet();
    } catch (_) {
      return const {};
    }
  }
}

/// In-memory storage for tests and Flutter web (where the browser keeps the
/// HttpOnly cookie itself).
class MemorySecretStorage implements ListableSecretStorage {
  final Map<String, String> values = {};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
  @override
  Future<Set<String>> keys() async => values.keys.toSet();
}

/// Native jar for one server-issued guest token cookie.
///
/// The server identifies an anonymous author by an HttpOnly cookie holding 32
/// random bytes as 43 base64url characters and stores only its SHA-256
/// (src/community.ts, src/record-access.ts). Browsers keep such a cookie on
/// their own; native Dart HTTP does not, so the app parses `Set-Cookie`,
/// keeps the token in secure storage and sends it back in `Cookie`.
abstract class GuestTokenCookieJar {
  GuestTokenCookieJar({
    required this.name,
    required String storageKey,
    SecretStorage? storage,
  }) : _storageKey = storageKey,
       _storage = storage ?? SecureSecretStorage();

  /// The cookie's name.
  final String name;
  final String _storageKey;
  final SecretStorage _storage;
  String? _value;
  bool _loaded = false;
  Future<void>? _loading;

  /// The server's `TOKEN` rule: anything else is not a token it would read.
  static final _token = RegExp(r'^[A-Za-z0-9_-]{43}$');

  /// What a `Set-Cookie` header (comma-joined by package:http when a response
  /// sets several cookies) says about the cookie [name]: `null` when it does
  /// not mention it or carries a value that is not a token, `(token: null)`
  /// when it clears it (`Max-Age=0` / an empty value), else the new token.
  static ({String? token})? parse(String name, String? setCookie) {
    if (setCookie == null || !setCookie.contains(name)) return null;
    final match = RegExp(
      '(?:^|[,;]\\s*)${RegExp.escape(name)}=([^;,]*)([^,]*)',
    ).firstMatch(setCookie);
    if (match == null) return null;
    final value = match.group(1)!.trim();
    final attrs = match.group(2) ?? '';
    final expired = RegExp(r'max-age=0', caseSensitive: false).hasMatch(attrs);
    if (expired || value.isEmpty) return (token: null);
    return _token.hasMatch(value) ? (token: value) : null;
  }

  /// The token held on this device, or null.
  Future<String?> token() async {
    if (!_loaded) await (_loading ??= _load());
    return _value;
  }

  /// One storage read per jar; a token taken or cleared while it runs wins.
  Future<void> _load() async {
    final stored = await _storage.read(_storageKey);
    if (_loaded) return;
    _value = stored != null && _token.hasMatch(stored) ? stored : null;
    _loaded = true;
  }

  /// Whether a token is already held (the server mints one in its response
  /// only for a request that came without it).
  Future<bool> hasToken() async => await token() != null;

  /// `Cookie` header value (`name=token`) for a request, or null.
  Future<String?> cookieHeader() async {
    final v = await token();
    return v == null ? null : '$name=$v';
  }

  /// Reads `Set-Cookie` and stores the token. `Max-Age=0` / an empty value
  /// clears it.
  Future<void> absorb(String? setCookie) async {
    final change = parse(name, setCookie);
    if (change != null) await _hold(change.token);
  }

  Future<void> clear() => _hold(null);

  /// Holds [token] from now on (null: none): in memory before this returns,
  /// then in storage.
  Future<void> _hold(String? token) {
    _value = token;
    _loaded = true;
    return token == null
        ? _storage.delete(_storageKey)
        : _storage.write(_storageKey, token);
  }
}

/// Native cookie jar for the community guest identity.
///
/// The server sets `oreum_community_guest_v1=<43 base64url chars>; HttpOnly;
/// Path=/api/community; Max-Age=1 year` (src/community.ts). The app sends it
/// on every /api/community call.
class CommunityCookieJar extends GuestTokenCookieJar {
  CommunityCookieJar({super.storage})
    : super(name: cookieName, storageKey: 'oreum-community-guest-cookie');

  static const cookieName = 'oreum_community_guest_v1';
}

/// Native cookie jar for the author of nickname records (0 to 1947 challenge,
/// 정상 인증, bike stamps) and, from 2026-12-09, the person AI / translation
/// usage is counted for (src/ai-limits.ts aiWho).
///
/// The server sets `oreum_record_owner_v1=<43 base64url chars>; HttpOnly;
/// Path=/api; Max-Age=1 year` in the response to a request that came without
/// it: a record write, GET /api/records/access, an AI call
/// (src/record-access.ts ensureOwnerCookie). The app sends it on every call
/// to the API base. The Capacitor app's `X-Record-Owner` header is not used:
/// the server reads it only for that app's origins (src/app-origins.ts).
class RecordOwnerCookieJar extends GuestTokenCookieJar {
  RecordOwnerCookieJar({super.storage})
    : super(name: cookieName, storageKey: 'oreum-record-owner-cookie');

  static const cookieName = 'oreum_record_owner_v1';

  /// Like [GuestTokenCookieJar.absorb], for the response to a request that
  /// carried [sent] (null: none).
  ///
  /// The server mints a different token for every request that arrives
  /// without one, so requests in flight before the first token was stored
  /// come back with tokens of their own. Such a late answer must not replace
  /// the token already held — the records written with the held token would
  /// lose their author (403 at the challenge finish). A new token is kept
  /// only when none is held, or when the request carried the held one.
  @override
  Future<void> absorb(String? setCookie, {String? sent}) async {
    final change = GuestTokenCookieJar.parse(name, setCookie);
    if (change == null) return;
    await token();
    // Judged and held without an await in between: answers that arrive
    // together are taken one after another.
    final minted = change.token;
    if (minted != null && _value != null && _value != sent) return;
    await _hold(minted);
  }
}
