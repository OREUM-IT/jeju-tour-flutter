// After the move to the Seoul project (2026-11-30) the session an earlier
// build stored under the Sydney project's key is never read again;
// SupabaseBootstrap.initialize removes it on native
// (SecureSessionStorage.dropOtherProjects).
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/auth/supabase_bootstrap.dart';
import 'package:jeju_tour_flutter/core/api/cookie_jar.dart';

const _legacy = 'sb-ihxusatutbcivgpcnjmt-auth-token';

class _BrokenStorage implements ListableSecretStorage {
  @override
  Future<Set<String>> keys() async => throw PlatformException(code: 'locked');
  @override
  Future<String?> read(String key) async => null;
  @override
  Future<void> write(String key, String value) async {}
  @override
  Future<void> delete(String key) async {}
}

void main() {
  test("only another project's stored session is deleted", () async {
    final storage = MemorySecretStorage()
      ..values.addAll({
        _legacy: '{"refresh_token":"old"}',
        SecureSessionStorage.key: '{"refresh_token":"current"}',
        'supabase.auth.token-code-verifier': 'verifier',
        'oreum-community-guest-cookie': 'C' * 43,
        'oreum-record-owner-cookie': 'A' * 43,
        'sb-notes': 'kept',
        'x-sb-abc-auth-token': 'kept',
        'sb-abc-auth-token-extra': 'kept',
      });
    expect(await SecureSessionStorage.dropOtherProjects(storage), 1);
    expect(storage.values.keys, isNot(contains(_legacy)));
    expect(storage.values.keys.toSet(), {
      SecureSessionStorage.key,
      'supabase.auth.token-code-verifier',
      'oreum-community-guest-cookie',
      'oreum-record-owner-cookie',
      'sb-notes',
      'x-sb-abc-auth-token',
      'sb-abc-auth-token-extra',
    });
    // Nothing left to do the next time.
    expect(await SecureSessionStorage.dropOtherProjects(storage), 0);
  });

  test(
    'works on the secure storage plugin and keeps the current session',
    () async {
      // flutter_test_config.dart backs the plugin with an in-memory map.
      final secure = SecureSecretStorage();
      await secure.write(_legacy, 'old');
      await SecureSessionStorage().persistSession('current');
      expect(await SecureSessionStorage.dropOtherProjects(), 1);
      expect(await secure.read(_legacy), isNull);
      expect(await SecureSessionStorage().accessToken(), 'current');
    },
  );

  test('never throws when the storage cannot be read', () async {
    expect(await SecureSessionStorage.dropOtherProjects(_BrokenStorage()), 0);
    // A plugin that fails on every call (Keychain locked, no plugin).
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => throw PlatformException(code: 'unavailable'),
        );
    expect(await SecureSessionStorage.dropOtherProjects(), 0);
  });
}
