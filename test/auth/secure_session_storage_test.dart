// SecureSessionStorage — where supabase_flutter keeps the member's session on
// Android and iOS (lib/auth/supabase_bootstrap.dart), so a member is still
// signed in at the next app start. The values go through the secure-storage
// plugin; test/flutter_test_config.dart backs it with a fresh in-memory map
// for every test.
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/auth/supabase_bootstrap.dart';
import 'package:jeju_tour_flutter/core/api/cookie_jar.dart';

/// The record-owner jar's key (lib/core/api/cookie_jar.dart): another
/// credential in the same storage.
const _cookieKey = 'oreum-record-owner-cookie';
final _cookie = 'A' * 43;

void main() {
  test(
    'the session is written to, read from and removed from the secure '
    'storage plugin under its own key; the cookie next to it stays',
    () async {
      final plugin = SecureSecretStorage();
      await plugin.write(_cookieKey, _cookie);

      // Nothing stored yet: another key in the storage is not a session.
      expect(await SecureSessionStorage().hasAccessToken(), isFalse);
      expect(await SecureSessionStorage().accessToken(), isNull);

      await SecureSessionStorage().persistSession('s');
      expect(await plugin.read(SecureSessionStorage.key), 's');
      // A new object (the next app start) reads what the last one stored.
      expect(await SecureSessionStorage().hasAccessToken(), isTrue);
      expect(await SecureSessionStorage().accessToken(), 's');
      expect(await plugin.read(_cookieKey), _cookie);

      // A refreshed session replaces the stored one.
      await SecureSessionStorage().persistSession('s2');
      expect(await SecureSessionStorage().accessToken(), 's2');

      await SecureSessionStorage().removePersistedSession();
      expect(await SecureSessionStorage().accessToken(), isNull);
      expect(await SecureSessionStorage().hasAccessToken(), isFalse);
      expect(await plugin.read(SecureSessionStorage.key), isNull);
      expect(await plugin.read(_cookieKey), _cookie);
    },
  );

  test('the record-owner jar and the session do not share a key', () async {
    final token = await RecordOwnerCookieJar().token();
    await SecureSessionStorage().persistSession('s');
    expect(await SecureSecretStorage().read(_cookieKey), token);
    await SecureSessionStorage().removePersistedSession();
    // The next start still reads the device's token.
    expect(await RecordOwnerCookieJar().token(), token);
  });
}
