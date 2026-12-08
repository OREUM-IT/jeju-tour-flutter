import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Minimal async key/value storage for credentials.
abstract interface class SecretStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// A [SecretStorage] that can tell "nothing stored" from "could not read".
///
/// [SecretStorage.read] answers null for both. A guest-token jar must not
/// take a read that failed (Keychain locked, Keystore not ready) for an
/// empty storage: it would replace the identity that is still stored.
abstract interface class CheckedSecretStorage implements SecretStorage {
  /// The stored value, or null when nothing is stored. Throws when the
  /// storage could not be read.
  Future<String?> readOrThrow(String key);
}

/// Secure storage (Keychain / Keystore) — the guest cookie is a credential.
class SecureSecretStorage implements CheckedSecretStorage {
  SecureSecretStorage([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _storage;
  @override
  Future<String?> readOrThrow(String key) => _storage.read(key: key);

  @override
  Future<String?> read(String key) async {
    try {
      return await readOrThrow(key);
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

/// Native jar for one guest token cookie.
///
/// The server identifies an anonymous author by an HttpOnly cookie holding 32
/// random bytes as 43 base64url characters and stores only its SHA-256
/// (src/community.ts, src/record-access.ts). Browsers keep such a cookie on
/// their own; native Dart HTTP does not, so the app parses `Set-Cookie`,
/// keeps the token in secure storage and sends it back in `Cookie`.
///
/// When the storage cannot be read (as opposed to: holds nothing), the read
/// is tried [readTries] times, [readPause] apart, before anything is handed
/// out — a Keychain or Keystore that is not ready for a moment at start-up
/// must not cost this run the device's identity. Every request to the API
/// waits for that one load, so at worst the first request leaves
/// (readTries − 1) × readPause = 400 ms plus the time of the three reads
/// later; a read that succeeds at once is one read and no pause.
///
/// When every try failed, the jar works in memory for this run and neither
/// writes nor deletes the stored value — the token that may still be there is
/// the device's identity, and the next start can read it again. The web's
/// Capacitor app has the same rule (client/lib/app-guest.ts guestToken: 저장소를
/// 못 쓰면 앱을 켜 둔 동안만 같은 값을 쓴다). While it works in memory, a later
/// [token] call asks the storage again in the background, at most once in
/// [rereadEvery] and never awaited by the caller: when that read succeeds and
/// nothing valid is stored, the token this run uses is written, so the next
/// start is the same author; when a token is stored, this run keeps its own
/// to the end and writes nothing (one identity per run — a second one in the
/// middle would orphan what was written with the first).
abstract class GuestTokenCookieJar {
  /// [pause] replaces the wait between two tries of the first read and
  /// [clock] the time the later reads are spaced by (tests).
  GuestTokenCookieJar({
    required this.name,
    required String storageKey,
    SecretStorage? storage,
    Future<void> Function(Duration)? pause,
    DateTime Function()? clock,
  }) : _storageKey = storageKey,
       _storage = storage ?? SecureSecretStorage(),
       _pause = pause ?? Future<void>.delayed,
       _now = clock ?? DateTime.now;

  /// How often the first read is tried before the jar works in memory.
  static const readTries = 3;

  /// The wait between two tries of the first read.
  static const readPause = Duration(milliseconds: 200);

  /// While the jar works in memory: the shortest time between two later
  /// reads.
  static const rereadEvery = Duration(seconds: 30);

  /// The cookie's name.
  final String name;
  final String _storageKey;
  final SecretStorage _storage;
  final Future<void> Function(Duration) _pause;
  final DateTime Function() _now;
  String? _value;

  /// The storage could not be read: nothing is written to or deleted from it
  /// until a later read has shown that it holds no token.
  bool _memoryOnly = false;
  Future<void>? _loading;

  /// While [_memoryOnly]: when the storage was last asked, whether it is
  /// being asked now, and whether a later read found a stored token (then
  /// this run keeps its own and the storage is not asked again).
  DateTime? _readAt;
  bool _rereading = false;
  bool _storedFound = false;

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
    await _ensureLoaded();
    _rereadWhenDue();
    return _value;
  }

  /// One load per jar, shared by everyone who asks before it ends. Nothing
  /// is held, written or deleted before it has ended.
  Future<void> _ensureLoaded() => _loading ??= _load();

  /// The stored token, or null when nothing (or something that is not a
  /// token) is stored. Throws when the storage could not be read.
  Future<String?> _readStored() async {
    final storage = _storage;
    final stored = storage is CheckedSecretStorage
        ? await storage.readOrThrow(_storageKey)
        : await storage.read(_storageKey);
    return stored != null && _token.hasMatch(stored) ? stored : null;
  }

  Future<void> _load() async {
    for (var tried = 1; ; tried++) {
      try {
        _value = await _readStored();
        return;
      } catch (_) {
        if (tried >= readTries) break;
      }
      await _pause(readPause);
    }
    _memoryOnly = true;
    _readAt = _now();
  }

  /// While the jar works in memory: asks the storage again when the last
  /// read is [rereadEvery] old. Starts the read and returns — no caller
  /// waits for it.
  void _rereadWhenDue() {
    if (!_memoryOnly || _storedFound || _rereading) return;
    final now = _now();
    final since = now.difference(_readAt ?? now);
    // A clock that was set back counts as due.
    if (since >= Duration.zero && since < rereadEvery) return;
    _readAt = now;
    _rereading = true;
    unawaited(_reread());
  }

  Future<void> _reread() async {
    try {
      if (await _readStored() != null) {
        _storedFound = true;
        return;
      }
      // Nothing to overwrite: from here on the jar writes as usual, starting
      // with the token this run already uses. Read and switched without an
      // await in between, so a token taken meanwhile is the one written.
      _memoryOnly = false;
      final held = _value;
      if (held != null) await _storage.write(_storageKey, held);
    } catch (_) {
      // Still not readable: asked again later. A write that failed leaves
      // the token in memory for this run.
    } finally {
      _rereading = false;
    }
  }

  /// `Cookie` header value (`name=token`) for a request, or null.
  Future<String?> cookieHeader() async {
    final v = await token();
    return v == null ? null : '$name=$v';
  }

  /// Reads `Set-Cookie` and stores the token. `Max-Age=0` / an empty value
  /// clears it.
  Future<void> absorb(String? setCookie) async {
    final change = parse(name, setCookie);
    if (change == null) return;
    await _ensureLoaded();
    await _hold(change.token);
  }

  Future<void> clear() async {
    await _ensureLoaded();
    await _hold(null);
  }

  /// Holds [token] from now on (null: none): in memory before the first
  /// await, then in storage. A storage that could not be read is left as it
  /// is, and one that cannot be written leaves the token in memory for this
  /// run.
  Future<void> _hold(String? token) async {
    _value = token;
    if (_memoryOnly) return;
    try {
      await (token == null
          ? _storage.delete(_storageKey)
          : _storage.write(_storageKey, token));
    } catch (_) {
      // Kept in memory for this run.
    }
  }
}

/// Native cookie jar for the community guest identity.
///
/// The server sets `oreum_community_guest_v1=<43 base64url chars>; HttpOnly;
/// Path=/api/community; Max-Age=1 year` (src/community.ts). The app sends it
/// on every /api/community call.
class CommunityCookieJar extends GuestTokenCookieJar {
  CommunityCookieJar({super.storage, super.pause, super.clock})
    : super(name: cookieName, storageKey: 'oreum-community-guest-cookie');

  static const cookieName = 'oreum_community_guest_v1';
}

/// Native cookie jar for the author of nickname records (0 to 1947 challenge,
/// 정상 인증, bike stamps) and, from 2026-12-09, the person AI / translation
/// usage is counted for (src/ai-limits.ts aiWho).
///
/// The token is made on the device, as the web's Capacitor app makes its
/// guest token (client/lib/app-guest.ts newGuestToken · guestToken): 32
/// random bytes as 43 base64url characters, kept in secure storage and sent
/// as the cookie `oreum_record_owner_v1` on every call to the API base, from
/// the first one. The server takes any value of that shape for the author
/// and stores only its SHA-256 (src/record-access.ts ownerToken), so it
/// never has to mint a cookie for this device — an answer that is lost, or
/// that arrives after another one, can no longer leave a record with an
/// author the device does not hold (403 at the challenge finish).
///
/// The Capacitor app sends the same kind of token as `X-Record-Owner`; the
/// server reads that header only for that app's origins
/// (src/app-origins.ts) and reads the cookie from anyone, so here it stays
/// the cookie.
class RecordOwnerCookieJar extends GuestTokenCookieJar {
  /// [random] replaces `Random.secure()` (tests).
  RecordOwnerCookieJar({
    super.storage,
    super.pause,
    super.clock,
    Random? random,
  }) : _random = random,
       super(name: cookieName, storageKey: 'oreum-record-owner-cookie');

  static const cookieName = 'oreum_record_owner_v1';
  final Random? _random;

  /// client/lib/app-guest.ts newGuestToken — 32 random bytes as base64url
  /// without padding: 43 characters, the form of the server's cookie value.
  static String newToken([Random? random]) {
    final r = random ?? Random.secure();
    final bytes = [for (var i = 0; i < 32; i++) r.nextInt(256)];
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  /// client/lib/app-guest.ts guestToken — the token stored on this device;
  /// when none is stored (or the stored value is not a token) one is made,
  /// held and stored. When the storage could not be read, the one made is
  /// used for this run and the stored one is left alone; it is written later
  /// only when the storage turns out to hold none (see
  /// [GuestTokenCookieJar]).
  @override
  Future<String> token() async {
    await _ensureLoaded();
    _rereadWhenDue();
    // Decided and held without an await in between: callers that asked
    // together all get the token the first of them made.
    final held = _value;
    if (held != null) return held;
    final made = newToken(_random);
    await _hold(made);
    return made;
  }

  /// Like [GuestTokenCookieJar.absorb], for the response to a request that
  /// carried [sent] (null: none) — the fallback for a server that does send
  /// a cookie; the server at hand never does for a request that carried a
  /// token (src/record-access.ts ensureOwnerCookie).
  ///
  /// A token from the server is kept only when none is held, or when the
  /// request carried the held one: an answer to a request that left with
  /// another token must not replace the token the records were written with.
  @override
  Future<void> absorb(String? setCookie, {String? sent}) async {
    final change = GuestTokenCookieJar.parse(name, setCookie);
    if (change == null) return;
    await _ensureLoaded();
    // Judged and held without an await in between: answers that arrive
    // together are taken one after another.
    final minted = change.token;
    if (minted != null && _value != null && _value != sent) return;
    await _hold(minted);
  }
}
