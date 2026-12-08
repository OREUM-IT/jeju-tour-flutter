// The native jars for the two guest cookies the server issues:
// oreum_community_guest_v1 (src/community.ts) and oreum_record_owner_v1
// (src/record-access.ts). Set-Cookie strings are written the way Express
// serialises them (Max-Age, Path, Expires with its comma, HttpOnly, Secure,
// SameSite) and the way package:http joins several of them (a comma).
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/core/api/cookie_jar.dart';

String setCookie(String name, String value, {String path = '/api'}) =>
    '$name=$value; Max-Age=31536000; Path=$path; '
    'Expires=Wed, 08 Dec 2027 03:00:00 GMT; HttpOnly; Secure; SameSite=Lax';

String ownerCookie(String token) =>
    setCookie(RecordOwnerCookieJar.cookieName, token);
String communityCookie(String token) =>
    setCookie(CommunityCookieJar.cookieName, token, path: '/api/community');

/// 32 random bytes as base64url are 43 characters of [A-Za-z0-9_-].
final tokenA = 'kZ3_x-${'A' * 37}';
final tokenB = 'B' * 43;

void main() {
  test('the record-owner cookie is the one the server names', () {
    expect(RecordOwnerCookieJar.cookieName, 'oreum_record_owner_v1');
    expect(RecordOwnerCookieJar().name, 'oreum_record_owner_v1');
    expect(CommunityCookieJar.cookieName, 'oreum_community_guest_v1');
  });

  test(
    'record-owner jar keeps the minted token and reads it back from storage',
    () async {
      final storage = MemorySecretStorage();
      final jar = RecordOwnerCookieJar(storage: storage);
      expect(await jar.hasToken(), isFalse);
      expect(await jar.token(), isNull);
      expect(await jar.cookieHeader(), isNull);

      await jar.absorb(ownerCookie(tokenA));
      expect(await jar.hasToken(), isTrue);
      expect(await jar.token(), tokenA);
      expect(await jar.cookieHeader(), 'oreum_record_owner_v1=$tokenA');
      expect(storage.values, {'oreum-record-owner-cookie': tokenA});

      // A new jar (the next app start) reads the stored token.
      final next = RecordOwnerCookieJar(storage: storage);
      expect(await next.hasToken(), isTrue);
      expect(await next.cookieHeader(), 'oreum_record_owner_v1=$tokenA');
    },
  );

  test('Max-Age=0 or an empty value clears the record-owner token', () async {
    for (final clearing in [
      'oreum_record_owner_v1=$tokenA; Max-Age=0; Path=/api',
      'oreum_record_owner_v1=; Path=/api; Expires=Thu, 01 Jan 1970 00:00:00 GMT',
    ]) {
      final storage = MemorySecretStorage();
      final jar = RecordOwnerCookieJar(storage: storage);
      await jar.absorb(ownerCookie(tokenA));
      expect(storage.values, isNotEmpty);
      await jar.absorb(clearing, sent: tokenA);
      expect(await jar.hasToken(), isFalse, reason: clearing);
      expect(await jar.cookieHeader(), isNull, reason: clearing);
      expect(storage.values, isEmpty, reason: clearing);
    }
  });

  test(
    'a value that is not a 43-character base64url token is ignored',
    () async {
      final storage = MemorySecretStorage();
      final jar = RecordOwnerCookieJar(storage: storage);
      for (final bad in [
        'A' * 42,
        'A' * 44,
        '${'A' * 42}+',
        '${'A' * 42}/',
        '${'A' * 21} ${'A' * 21}',
      ]) {
        await jar.absorb(ownerCookie(bad));
        expect(await jar.hasToken(), isFalse, reason: bad);
      }
      expect(storage.values, isEmpty);
      // … and does not disturb a token already held.
      await jar.absorb(ownerCookie(tokenA));
      await jar.absorb(ownerCookie('short'), sent: tokenA);
      expect(await jar.token(), tokenA);
      // A stored value that is not a token is not sent either.
      final tampered = MemorySecretStorage()
        ..values['oreum-record-owner-cookie'] = 'not-a-token';
      expect(await RecordOwnerCookieJar(storage: tampered).hasToken(), isFalse);
    },
  );

  test(
    'headers without the cookie, or for another cookie, change nothing',
    () async {
      final storage = MemorySecretStorage();
      final jar = RecordOwnerCookieJar(storage: storage);
      await jar.absorb(null);
      await jar.absorb('');
      await jar.absorb(communityCookie(tokenB));
      // The name inside another cookie's value is not this cookie.
      await jar.absorb('other=oreum_record_owner_v1=$tokenB; Path=/api');
      await jar.absorb('x_oreum_record_owner_v1=$tokenB; Path=/api');
      expect(await jar.hasToken(), isFalse);
      expect(storage.values, isEmpty);
    },
  );

  test(
    'one comma-joined Set-Cookie with both cookies fills both jars, either order',
    () async {
      for (final joined in [
        '${communityCookie(tokenB)},${ownerCookie(tokenA)}',
        '${ownerCookie(tokenA)}, ${communityCookie(tokenB)}',
      ]) {
        final storage = MemorySecretStorage();
        final owner = RecordOwnerCookieJar(storage: storage);
        final community = CommunityCookieJar(storage: storage);
        await owner.absorb(joined);
        await community.absorb(joined);
        expect(await owner.token(), tokenA, reason: joined);
        expect(await community.token(), tokenB, reason: joined);
        // Each under its own storage key.
        expect(storage.values, {
          'oreum-record-owner-cookie': tokenA,
          'oreum-community-guest-cookie': tokenB,
        });
      }
    },
  );

  test(
    'clearing one cookie in a joined header leaves the other one alone',
    () async {
      final storage = MemorySecretStorage();
      final owner = RecordOwnerCookieJar(storage: storage);
      final community = CommunityCookieJar(storage: storage);
      await owner.absorb(ownerCookie(tokenA));
      await community.absorb(communityCookie(tokenB));
      final joined =
          'oreum_community_guest_v1=; Max-Age=0; Path=/api/community,'
          '${ownerCookie(tokenA)}';
      await owner.absorb(joined, sent: tokenA);
      await community.absorb(joined);
      expect(await owner.token(), tokenA);
      expect(await community.hasToken(), isFalse);
    },
  );

  test(
    'a late answer to a request sent without a token does not replace the held one',
    () async {
      final jar = RecordOwnerCookieJar(storage: MemorySecretStorage());
      // Two requests left without a cookie; the server minted one for each.
      await jar.absorb(ownerCookie(tokenA));
      await jar.absorb(ownerCookie(tokenB));
      expect(await jar.token(), tokenA);
      // The server answering a request that carried the held token may
      // replace it.
      await jar.absorb(ownerCookie(tokenB), sent: tokenA);
      expect(await jar.token(), tokenB);
      // After a clear the next minted token is taken again.
      await jar.clear();
      expect(await jar.hasToken(), isFalse);
      await jar.absorb(ownerCookie(tokenA), sent: tokenB);
      expect(await jar.token(), tokenA);
    },
  );

  test('the community jar still takes the newest token it is given', () async {
    final storage = MemorySecretStorage();
    final jar = CommunityCookieJar(storage: storage);
    await jar.absorb(communityCookie(tokenA));
    await jar.absorb(communityCookie(tokenB));
    expect(await jar.cookieHeader(), 'oreum_community_guest_v1=$tokenB');
    expect(storage.values, {'oreum-community-guest-cookie': tokenB});
    await jar.clear();
    expect(storage.values, isEmpty);
  });

  test(
    'without a storage argument the jar keeps its token in secure storage',
    () async {
      // flutter_test_config.dart backs the plugin with an in-memory map.
      await RecordOwnerCookieJar().absorb(ownerCookie(tokenA));
      expect(await RecordOwnerCookieJar().token(), tokenA);
      expect(
        await SecureSecretStorage().read('oreum-record-owner-cookie'),
        tokenA,
      );
      expect(await SecureSecretStorage().keys(), {'oreum-record-owner-cookie'});
      expect(await CommunityCookieJar().hasToken(), isFalse);
    },
  );
}
