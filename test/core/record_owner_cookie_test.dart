// ApiClient and the record-owner cookie on native: the server recognises the
// author of a nickname record by oreum_record_owner_v1 (Path=/api) and mints
// one in the response to a request that came without it
// (src/record-access.ts ownerToken / ensureOwnerCookie). The app makes the
// token on the device, as the web's Capacitor app does (client/lib/
// app-guest.ts), so every request carries it from the first one and the
// server never mints for this device.
import 'dart:async';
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
const ownerKey = 'oreum-record-owner-cookie';

/// The server's TOKEN rule (src/record-access.ts).
final tokenRule = RegExp(r'^[A-Za-z0-9_-]{43}$');

String setCookie(String name, String value, String path) =>
    '$name=$value; Max-Age=31536000; Path=$path; '
    'Expires=Wed, 08 Dec 2027 03:00:00 GMT; HttpOnly; Secure; SameSite=Lax';

http.Response ok([Map<String, String>? headers]) => http.Response.bytes(
  utf8.encode(jsonEncode({'success': true, 'data': null})),
  200,
  headers: {'content-type': 'application/json', ...?headers},
);

/// The owner token a request carries, as the server reads it (ownerToken).
String? sentOwner(http.BaseRequest r) {
  final part = (r.headers['cookie'] ?? '')
      .split(';')
      .map((v) => v.trim())
      .where((v) => v.startsWith('$ownerName='))
      .firstOrNull;
  final token = part?.substring(ownerName.length + 1);
  return token != null && tokenRule.hasMatch(token) ? token : null;
}

/// What the server does (ensureOwnerCookie): a new cookie for each request
/// that came without a valid one. [minted] collects them.
http.Response serverAnswer(http.BaseRequest r, List<String> minted) {
  if (sentOwner(r) != null) return ok();
  final token = String.fromCharCode(0x61 + minted.length) * 43;
  minted.add(token);
  return ok({'set-cookie': setCookie(ownerName, token, '/api')});
}

/// [held]: the token this device already stores.
ApiClient client(
  MockClientHandler handler, {
  MemorySecretStorage? storage,
  BearerProvider? bearer,
  String? held,
  Duration timeout = const Duration(seconds: 5),
}) {
  final s = storage ?? MemorySecretStorage();
  if (held != null) s.values[ownerKey] = held;
  return ApiClient(
    client: MockClient(handler),
    baseUri: Uri.parse('https://www.oreumit.com/api/'),
    bearer: bearer,
    cookies: CommunityCookieJar(storage: s),
    recordOwner: RecordOwnerCookieJar(storage: s),
    defaultTimeout: timeout,
  );
}

void main() {
  test('a device with empty storage: the first request already carries a '
      '43-character cookie, every later one the same, and the server mints '
      'nothing', () async {
    final storage = MemorySecretStorage();
    final seen = <String, String?>{};
    final minted = <String>[];
    final api = client((r) async {
      seen['${r.method} ${r.url.path}'] = r.headers['cookie'];
      return serverAnswer(r, minted);
    }, storage: storage);

    expect(storage.values, isEmpty);
    await api.post('/challenge/start', {'nickname': '한라'});
    final first = seen['POST /api/challenge/start']!;
    expect(first, startsWith('$ownerName='));
    final token = first.substring(ownerName.length + 1);
    expect(token, matches(tokenRule));
    expect(storage.values, {ownerKey: token});

    await api.post('/challenge/sessions/7/finish', {});
    await api.get('/records/access', auth: ApiAuth.none);
    await api.get('/meta');
    await api.post('/translate', {'q': []}, auth: ApiAuth.none);
    await api.getBytes('/hike/records/1/certificate');
    await api.requestRaw('POST', '/plan/explain', body: {});
    await api.sendBytes(
      'POST',
      '/hike/records/1/certificate',
      utf8.encode('pdf'),
      contentType: 'application/pdf',
    );
    for (final call in [
      'POST /api/challenge/sessions/7/finish',
      'GET /api/records/access',
      'GET /api/meta',
      'POST /api/translate',
      'GET /api/hike/records/1/certificate',
      'POST /api/plan/explain',
      'POST /api/hike/records/1/certificate',
    ]) {
      expect(seen[call], '$ownerName=$token', reason: call);
    }
    expect(minted, isEmpty);
    expect(storage.values, {ownerKey: token});

    // The next app start still has it.
    final restarted = client((r) async {
      seen['restart'] = r.headers['cookie'];
      return serverAnswer(r, minted);
    }, storage: storage);
    await restarted.get('/weather');
    expect(seen['restart'], '$ownerName=$token');
    expect(minted, isEmpty);
  });

  test('a token already stored on the device is the one sent', () async {
    final seen = <String?>[];
    final api = client((r) async {
      seen.add(r.headers['cookie']);
      return ok();
    }, held: ownerToken);
    await api.post('/challenge/start', {});
    await api.get('/records/access', auth: ApiAuth.none);
    expect(seen, ['$ownerName=$ownerToken', '$ownerName=$ownerToken']);
  });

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
    // The device-made owner cookie; no community cookie before the server
    // issued one.
    final first = seen['/api/community/posts']!;
    expect(first, matches(RegExp('^$ownerName=[A-Za-z0-9_-]{43}\$')));
    expect(await api.cookies!.token(), communityToken);
    // A server that answers a request carrying the held token with a token
    // of its own is followed (the server at hand never does).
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

  test('the community cookie goes on /community only, the record-owner '
      'cookie everywhere', () async {
    final seen = <String, String?>{};
    final api = client((r) async {
      seen[r.url.path] = r.headers['cookie'];
      return ok();
    }, held: ownerToken);
    await api.cookies!.absorb(
      setCookie(communityName, communityToken, '/api/community'),
    );
    await api.get('/community/posts');
    await api.get('/meta');
    expect(
      seen['/api/community/posts'],
      '$communityName=$communityToken; $ownerName=$ownerToken',
    );
    expect(seen['/api/meta'], '$ownerName=$ownerToken');
  });

  test('Max-Age=0 from the server clears the cookie; the next request goes '
      'out with a new device-made one', () async {
    final storage = MemorySecretStorage();
    final seen = <String?>[];
    var answer = <String, String>{};
    final api = client(
      (r) async {
        seen.add(sentOwner(r));
        return ok(answer);
      },
      storage: storage,
      held: ownerToken,
    );
    await api.get('/records/access');
    answer = {'set-cookie': '$ownerName=; Max-Age=0; Path=/api'};
    await api.get('/meta');
    expect(storage.values, isEmpty);
    // A server that sends a token of its own in the answer to the held one
    // is followed.
    answer = {'set-cookie': setCookie(ownerName, otherToken, '/api')};
    await api.get('/meta');
    answer = {};
    await api.get('/meta');
    expect(seen, hasLength(4));
    expect(seen[0], ownerToken);
    expect(seen[1], ownerToken);
    expect(seen[2], matches(tokenRule));
    expect(seen[2], isNot(ownerToken));
    expect(seen[3], otherToken);
    expect(storage.values, {ownerKey: otherToken});
  });

  test('an invalid token in Set-Cookie is not stored or sent', () async {
    final storage = MemorySecretStorage();
    final seen = <String?>[];
    final api = client(
      (r) async {
        seen.add(r.headers['cookie']);
        return ok({'set-cookie': setCookie(ownerName, 'not-a-token', '/api')});
      },
      storage: storage,
      held: ownerToken,
    );
    await api.get('/records/access');
    await api.get('/records/access');
    expect(seen, ['$ownerName=$ownerToken', '$ownerName=$ownerToken']);
    expect(storage.values, {ownerKey: ownerToken});
  });

  // The server gives a new token to every request that comes without one
  // (ensureOwnerCookie) and keeps only the hash of the token a record was
  // written with (authorKeyFor). With a server-issued token, a record write
  // overtaken by another answer, or whose own answer was lost, belonged to a
  // token the device never held: 403 at the finish.
  for (final writeAnsweredFirst in [true, false]) {
    test('first requests that leave together all carry the same cookie — '
        '${writeAnsweredFirst ? 'the record write' : 'a translate call'} '
        'answered first', () async {
      final minted = <String>[];
      final author = <String, String?>{};
      final gates = <String, Completer<void>>{
        '/api/challenge/start': Completer<void>(),
        '/api/translate': Completer<void>(),
      };
      String? finishedBy;
      final api = client((r) async {
        final own = sentOwner(r);
        final path = r.url.path;
        if (path == '/api/challenge/sessions/1/finish') finishedBy = own;
        await gates[path]?.future;
        final res = serverAnswer(r, minted);
        // The author the server stores for the new session.
        if (path == '/api/challenge/start') author['1'] = own ?? minted.last;
        return res;
      });
      final calls = [
        api.post('/challenge/start', {}, auth: ApiAuth.none),
        api.post('/translate', {}, auth: ApiAuth.none),
        api.get('/records/access', auth: ApiAuth.none),
      ];
      await pumpEventQueue();
      final order = writeAnsweredFirst
          ? ['/api/challenge/start', '/api/translate']
          : ['/api/translate', '/api/challenge/start'];
      for (final path in order) {
        gates[path]!.complete();
        await pumpEventQueue();
      }
      await Future.wait(calls);
      expect(minted, isEmpty);
      final held = await api.recordOwner!.token();
      expect(held, matches(tokenRule));
      expect(author['1'], held);

      await api.post('/challenge/sessions/1/finish', {}, auth: ApiAuth.none);
      // The finish comes from the author of the start.
      expect(finishedBy, author['1']);
      expect(minted, isEmpty);
    });
  }

  test('a start whose answer is lost to the timeout: the retry and the '
      'finish carry the cookie the first attempt carried', () async {
    final minted = <String>[];
    final starts = <String?>[];
    String? finishedBy;
    final late = Completer<void>();
    final api = client((r) async {
      final own = sentOwner(r);
      if (r.url.path == '/api/challenge/start') {
        // Stored by the server; the first answer never arrives in time.
        starts.add(own ?? 'minted');
        if (starts.length == 1) await late.future;
      } else {
        finishedBy = own;
      }
      return serverAnswer(r, minted);
    }, timeout: const Duration(milliseconds: 40));

    await expectLater(
      api.post('/challenge/start', {}, auth: ApiAuth.none),
      throwsA(
        isA<ApiException>().having(
          (e) => e.failure,
          'failure',
          ApiFailure.timeout,
        ),
      ),
    );
    expect(starts.single, matches(tokenRule));
    // Retry (the server answers 409 with the device's own session), then
    // the finish.
    await api.post('/challenge/start', {}, auth: ApiAuth.none);
    await api.post('/challenge/sessions/1/finish', {}, auth: ApiAuth.none);
    expect(starts, [starts.first, starts.first]);
    expect(finishedBy, starts.first);
    expect(await api.recordOwner!.token(), starts.first);
    expect(minted, isEmpty);
    late.complete();
    await pumpEventQueue();
    expect(await api.recordOwner!.token(), starts.first);
  });

  group('a storage read that fails at start-up', () {
    /// Two starts of the app on [storage]; the list is the cookie of every
    /// request. The wait between two tries of the read ends at once.
    (ApiClient Function(), List<String?>) starts(_FailingReads storage) {
      final seen = <String?>[];
      Future<void> noWait(Duration _) async {}
      ApiClient make() => ApiClient(
        client: MockClient((r) async {
          seen.add(sentOwner(r));
          return ok();
        }),
        baseUri: Uri.parse('https://www.oreumit.com/api/'),
        cookies: CommunityCookieJar(storage: storage, pause: noWait),
        recordOwner: RecordOwnerCookieJar(storage: storage, pause: noWait),
      );
      return (make, seen);
    }

    test('once, then the storage answers: the stored cookie is sent in the '
        'same run — the challenge started before can be finished', () async {
      final storage = _FailingReads(1)..values[ownerKey] = ownerToken;
      final (make, seen) = starts(storage);
      final api = make();
      await api.get('/records/access', auth: ApiAuth.none);
      await api.post('/challenge/sessions/1/finish', {}, auth: ApiAuth.none);
      expect(seen, [ownerToken, ownerToken]);
      expect(storage.reads, 2);
      expect(storage.values, {ownerKey: ownerToken});
    });

    test('at every try: this run uses one device-made cookie, and the next '
        'start sends the stored one again', () async {
      final storage = _FailingReads(3)..values[ownerKey] = ownerToken;
      final (make, seen) = starts(storage);
      final api = make();
      await api.post('/challenge/start', {}, auth: ApiAuth.none);
      await api.post('/challenge/sessions/1/finish', {}, auth: ApiAuth.none);
      expect(seen[0], matches(tokenRule));
      expect(seen[0], isNot(ownerToken));
      expect(seen[1], seen[0]);
      expect(storage.reads, 3);
      expect(storage.values, {ownerKey: ownerToken});

      await make().get('/records/access', auth: ApiAuth.none);
      expect(seen[2], ownerToken);
    });
  });

  test(
    'a caller-supplied Cookie header is kept and joined with the jar',
    () async {
      final seen = <String?>[];
      final api = client((r) async {
        seen.add(r.headers['cookie']);
        return ok();
      }, held: ownerToken);
      await api.get('/meta', headers: {'Cookie': 'a=1'});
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
        'a=1; $ownerName=$ownerToken',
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
      final seen = <String?>[];
      final minted = <String>[];
      final api = ApiClient(
        client: MockClient((r) async {
          seen.add(sentOwner(r));
          return serverAnswer(r, minted);
        }),
        baseUri: Uri.parse('https://www.oreumit.com/api/'),
      );
      expect(api.cookies, isNotNull);
      expect(api.recordOwner, isNotNull);
      await api.get('/records/access');
      await api.get('/meta');
      expect(seen[0], matches(tokenRule));
      expect(seen[1], seen[0]);
      expect(minted, isEmpty);
      // flutter_test_config.dart backs the plugin with an in-memory map.
      expect(await SecureSecretStorage().read(ownerKey), seen[0]);
    },
  );
}

/// A storage whose first [failures] reads of a key fail (Keychain locked at
/// start-up).
class _FailingReads extends MemorySecretStorage {
  _FailingReads(this.failures);
  final int failures;
  final _asked = <String, int>{};

  /// Reads of the record-owner key.
  int get reads => _asked[ownerKey] ?? 0;

  @override
  Future<String?> read(String key) async {
    final n = _asked[key] = (_asked[key] ?? 0) + 1;
    if (n <= failures) throw StateError('could not read');
    return super.read(key);
  }
}
