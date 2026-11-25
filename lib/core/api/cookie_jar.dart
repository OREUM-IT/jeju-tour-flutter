import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Minimal async key/value storage for credentials.
abstract interface class SecretStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Secure storage (Keychain / Keystore) — the guest cookie is a credential.
class SecureSecretStorage implements SecretStorage {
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
}

/// In-memory storage for tests and Flutter web (where the browser keeps the
/// HttpOnly cookie itself).
class MemorySecretStorage implements SecretStorage {
  final Map<String, String> values = {};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

/// Native cookie jar for the community guest identity.
///
/// The server sets `oreum_community_guest_v1=<43 base64url chars>; HttpOnly;
/// Path=/api/community; Max-Age=1 year` (src/community.ts). Browsers keep it on
/// their own; native Dart HTTP does not, so the app parses Set-Cookie, keeps the
/// token in secure storage and sends it on every /api/community call.
class CommunityCookieJar {
  CommunityCookieJar({SecretStorage? storage})
    : _storage = storage ?? SecureSecretStorage();

  static const cookieName = 'oreum_community_guest_v1';
  static const _storageKey = 'oreum-community-guest-cookie';
  static final _token = RegExp(r'^[A-Za-z0-9_-]{43}$');

  final SecretStorage _storage;
  String? _value;
  bool _loaded = false;

  Future<String?> _read() async {
    if (!_loaded) {
      final stored = await _storage.read(_storageKey);
      _value ??= stored != null && _token.hasMatch(stored) ? stored : null;
      _loaded = true;
    }
    return _value;
  }

  /// `Cookie` header value for a community request, or null.
  Future<String?> cookieHeader() async {
    final v = await _read();
    return v == null ? null : '$cookieName=$v';
  }

  /// Reads `Set-Cookie` (a comma-joined header in package:http) and stores the
  /// guest token. `Max-Age=0` / an empty value clears it.
  Future<void> absorb(String? setCookie) async {
    if (setCookie == null || !setCookie.contains(cookieName)) return;
    final match = RegExp(
      '(?:^|[,;]\\s*)$cookieName=([^;,]*)([^,]*)',
    ).firstMatch(setCookie);
    if (match == null) return;
    final value = match.group(1)!.trim();
    final attrs = match.group(2) ?? '';
    final expired = RegExp(r'max-age=0', caseSensitive: false).hasMatch(attrs);
    if (expired || value.isEmpty) {
      _value = null;
      _loaded = true;
      await _storage.delete(_storageKey);
      return;
    }
    if (!_token.hasMatch(value)) return;
    _value = value;
    _loaded = true;
    await _storage.write(_storageKey, value);
  }

  Future<void> clear() async {
    _value = null;
    _loaded = true;
    await _storage.delete(_storageKey);
  }
}
