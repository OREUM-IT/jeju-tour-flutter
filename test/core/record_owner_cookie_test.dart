// ApiClient and the record-owner cookie on native: the server mints
// oreum_record_owner_v1 (Path=/api) in the response to a request that came
// without it and recognises the author of a nickname record by it
// (src/record-access.ts ownerToken / ensureOwnerCookie).
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';

const ownerName = 'oreum_record_owner_v1';
const communityName = 'oreum_community_guest_v1';
final ownerToken = 'kZ3_x-${'A' * 37}';
final otherToken = 'B' * 43;
final communityToken = 'C' * 43;

String setCookie(String name, String value, String path) =>
    '$name=$value; Max-Age=31536000; Path=$path; '
    'Expires=Wed, 08 Dec 2027 03:00:00 GMT; HttpOnly; Secure; SameSite=Lax';

http.Response ok([Map<String, String>? headers]) => http.Response.bytes(
  utf8.encode(jsonEncode({'success': true, 'data': null})),
  200,
  headers: {'content-type': 'application/json', ...?headers},
);

/// What the server does: a cookie for a request that came without a valid one.
String? sentOwner(http.BaseRequest r) {
  final part = (r.headers['cookie'] ?? '')
      .split(';')
      .map((v) => v.trim())
      .where((v) => v.startsWith('$ownerName='))
      .firstOrNull;
  return part?.substring(ownerName.length + 1);
}

ApiClient client(
  MockClientHandler handler, {
  MemorySecretStorage? storage,
  BearerProvider? bearer,
}) {
  final s = storage ?? MemorySecretStorage();
  return ApiClient(
    client: MockClient(handler),
    baseUri: Uri.parse('https://www.oreumit.com/api/'),
    bearer: bearer,
    cookies: CommunityCookieJar(storage: s),
    recordOwner: RecordOwnerCookieJar(storage: s),
    defaultTimeout: const Duration(seconds: 5),
  );
}

void main() {
  test(
    'the cookie minted by one response is replayed on the next requests, community or not',
    () async {
      final storage = MemorySecretStorage();
      final seen = <String, String?>{};
      var minted = 0;
      final api = client((r) async {
        seen['${r.method} ${r.url.path}'] = r.headers['cookie'];
        if (sentOwner(r) != null) return ok();
        minted++;
        return ok({'set-cookie': setCookie(ownerName, ownerToken, '/api')});
      }, storage: storage);

      expect(await api.recordOwner!.hasToken(), isFalse);
      await api.post('/challenge/start', {'nickname': '한라'});
      expect(seen['POST /api/challenge/start'], isNull);
      expect(await api.recordOwner!.hasToken(), isTrue);
      expect(storage.values, {'oreum-record-owner-cookie': ownerToken});

      await api.post('/challenge/sessions/7/finish', {});
      await api.get('/records/access', auth: ApiAuth.none);
      await api.get('/meta');
      await api.post('/translate', {'q': []}, auth: ApiAuth.none);
      await api.getBytes('/hike/records/1/certificate');
      await api.requestRaw('POST', '/plan/explain', body: {});
      for (final call in [
        'POST /api/challenge/sessions/7/finish',
        'GET /api/records/access',
        'GET /api/meta',
        'POST /api/translate',
        'GET /api/hike/records/1/certificate',
        'POST /api/plan/explain',
      ]) {
        expect(seen[call], '$ownerName=$ownerToken', reason: call);
      }
      expect(minted, 1);

      // The next app start still has it.
      final restarted = client((r) async {
        seen['restart'] = r.headers['cookie'];
        return ok();
      }, storage: storage);
      await restarted.get('/weather');
      expect(seen['restart'], '$ownerName=$ownerToken');
    },
  );

  test('both cookies go in one Cookie header on a community path', () async {
    final seen = <String, String?>{};
    final api = client((r) async {
      seen[r.url.path] = r.headers['cookie'];
      // One response sets both — package:http joins them with a comma.
      return ok({
        if (r.url.path == '/api/community/posts' && r.method == 'POST')
          'set-cookie':
              '${setCookie(communityName, communityToken, '/api/community')},'
              '${setCookie(ownerName, ownerToken, '/api')}',
      });
    });
    await api.post('/community/posts', {'body': '안녕하세요'});
    expect(seen['/api/community/posts'], isNull);
    expect(await api.cookies!.token(), communityToken);
    expect(await api.recordOwner!.token(), ownerToken);

    await api.post('/community/posts/1/like', {});
    expect(
      seen['/api/community/posts/1/like'],
      '$communityName=$communityToken; $ownerName=$ownerToken',
    );
    // Outside /community only the record-owner cookie.
    await api.get('/certs');
    expect(seen['/api/certs'], '$ownerName=$ownerToken');
  });

  test('the community cookie alone still goes on /community only', () async {
    final seen = <String, String?>{};
    final api = client((r) async {
      seen[r.url.path] = r.headers['cookie'];
      return ok();
    });
    await api.cookies!.absorb(
      setCookie(communityName, communityToken, '/api/community'),
    );
    await api.get('/community/posts');
    await api.get('/meta');
    expect(seen['/api/community/posts'], '$communityName=$communityToken');
    expect(seen['/api/meta'], isNull);
  });

  test(
    'Max-Age=0 from the server clears the cookie; the next one is kept',
    () async {
      final storage = MemorySecretStorage();
      final seen = <String?>[];
      var answer = <String, String>{};
      final api = client((r) async {
        seen.add(r.headers['cookie']);
        return ok(answer);
      }, storage: storage);
      answer = {'set-cookie': setCookie(ownerName, ownerToken, '/api')};
      await api.get('/records/access');
      answer = {'set-cookie': '$ownerName=; Max-Age=0; Path=/api'};
      await api.get('/meta');
      expect(storage.values, isEmpty);
      answer = {'set-cookie': setCookie(ownerName, otherToken, '/api')};
      await api.get('/meta');
      answer = {};
      await api.get('/meta');
      expect(seen, [
        null,
        '$ownerName=$ownerToken',
        null,
        '$ownerName=$otherToken',
      ]);
    },
  );

  test('an invalid token in Set-Cookie is not stored or sent', () async {
    final storage = MemorySecretStorage();
    final seen = <String?>[];
    final api = client((r) async {
      seen.add(r.headers['cookie']);
      return ok({'set-cookie': setCookie(ownerName, 'not-a-token', '/api')});
    }, storage: storage);
    await api.get('/records/access');
    await api.get('/records/access');
    expect(seen, [null, null]);
    expect(storage.values, isEmpty);
  });

  test(
    'answers to requests sent before the first cookie arrived do not replace it',
    () async {
      // Three calls leave together without a cookie; the server mints a
      // different one for each (src/record-access.ts ensureOwnerCookie).
      final tokens = [ownerToken, otherToken, 'D' * 43];
      var n = 0;
      final seen = <String?>[];
      final api = client((r) async {
        final own = sentOwner(r);
        seen.add(own);
        if (own != null) return ok();
        return ok({'set-cookie': setCookie(ownerName, tokens[n++], '/api')});
      });
      await Future.wait([
        api.post('/challenge/start', {}),
        api.post('/translate', {}, auth: ApiAuth.none),
        api.post('/translate', {}, auth: ApiAuth.none),
      ]);
      expect(seen, [null, null, null]);
      final held = await api.recordOwner!.token();
      expect(held, ownerToken);
      await api.post('/challenge/sessions/1/finish', {});
      expect(seen.last, held);
    },
  );

  test(
    'a caller-supplied Cookie header is kept and joined with the jar',
    () async {
      final seen = <String?>[];
      final api = client((r) async {
        seen.add(r.headers['cookie']);
        return ok();
      });
      await api.get('/meta', headers: {'Cookie': 'a=1'});
      await api.recordOwner!.absorb(setCookie(ownerName, ownerToken, '/api'));
      await api.cookies!.absorb(
        setCookie(communityName, communityToken, '/api/community'),
      );
      await api.get('/meta', headers: {'cookie': 'a=1; b=2;'});
      // A cookie the caller names itself is not sent twice.
      await api.get(
        '/community/posts',
        headers: {'Cookie': '$ownerName=$otherToken'},
      );
      expect(seen, [
        'a=1',
        'a=1; b=2; $ownerName=$ownerToken',
        '$ownerName=$otherToken; $communityName=$communityToken',
      ]);
    },
  );

  test(
    'the cookie identifies the device, with or without a member token',
    () async {
      final seen = <(String?, String?)>[];
      final api = client((r) async {
        seen.add((r.headers['authorization'], r.headers['cookie']));
        return ok();
      }, bearer: () async => 'token-1');
      await api.recordOwner!.absorb(setCookie(ownerName, ownerToken, '/api'));
      await api.post('/certs', {});
      await api.post('/certs', {}, auth: ApiAuth.none);
      expect(seen, [
        ('Bearer token-1', '$ownerName=$ownerToken'),
        (null, '$ownerName=$ownerToken'),
      ]);
      // No app-origin header: the server reads X-Record-Owner only from the
      // Capacitor app (src/app-origins.ts).
    },
  );

  test('never sends X-Record-Owner or an Origin', () async {
    final headers = <Map<String, String>>[];
    final api = client((r) async {
      headers.add(r.headers);
      return ok();
    });
    await api.recordOwner!.absorb(setCookie(ownerName, ownerToken, '/api'));
    await api.post('/challenge/start', {});
    final names = headers.single.keys.map((k) => k.toLowerCase()).toSet();
    expect(names, isNot(contains('x-record-owner')));
    expect(names, isNot(contains('x-community-guest')));
    expect(names, isNot(contains('origin')));
    expect(names, contains('cookie'));
  });

  test('the cookie stays inside the API base (Path=/api)', () async {
    final seen = <String, String?>{};
    final api = client((r) async {
      seen[r.url.toString()] = r.headers['cookie'];
      // Nothing outside the API base can plant or clear the cookie either.
      return ok({
        if (r.url.host != 'www.oreumit.com')
          'set-cookie': '$ownerName=; Max-Age=0; Path=/',
      });
    });
    await api.recordOwner!.absorb(setCookie(ownerName, ownerToken, '/api'));
    await api.get('https://elsewhere.example/api/meta');
    await api.get('http://www.oreumit.com/api/meta');
    await api.get('/meta');
    expect(seen, {
      'https://elsewhere.example/api/meta': null,
      'http://www.oreumit.com/api/meta': null,
      'https://www.oreumit.com/api/meta': '$ownerName=$ownerToken',
    });
    expect(
      ApiConfig.isUnderBase(
        Uri.parse('https://www.oreumit.com/api/'),
        Uri.parse('https://www.oreumit.com/assets/i18n/en.json'),
      ),
      isFalse,
    );
  });

  test(
    'native default: a real record-owner jar in secure storage next to the community jar',
    () async {
      String? second;
      var calls = 0;
      final api = ApiClient(
        client: MockClient((r) async {
          if (++calls == 2) second = r.headers['cookie'];
          return ok({
            if (calls == 1)
              'set-cookie': setCookie(ownerName, ownerToken, '/api'),
          });
        }),
        baseUri: Uri.parse('https://www.oreumit.com/api/'),
      );
      expect(api.cookies, isNotNull);
      expect(api.recordOwner, isNotNull);
      await api.get('/records/access');
      await api.get('/meta');
      expect(second, '$ownerName=$ownerToken');
      // flutter_test_config.dart backs the plugin with an in-memory map.
      expect(
        await SecureSecretStorage().read('oreum-record-owner-cookie'),
        ownerToken,
      );
    },
  );
}
