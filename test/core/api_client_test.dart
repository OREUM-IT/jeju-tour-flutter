import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';

http.Response json(
  Object body, [
  int status = 200,
  Map<String, String>? headers,
]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json', ...?headers},
);

ApiClient client(
  MockClientHandler handler, {
  BearerProvider? bearer,
  CommunityCookieJar? cookies,
  Duration? timeout,
}) => ApiClient(
  client: MockClient(handler),
  baseUri: Uri.parse('https://www.oreumit.com/api/'),
  bearer: bearer,
  cookies: cookies ?? CommunityCookieJar(storage: MemorySecretStorage()),
  defaultTimeout: timeout ?? const Duration(seconds: 5),
);

void main() {
  test('native default base is www.oreumit.com/api/ (never the apex)', () {
    expect(ApiConfig.baseUri().toString(), 'https://www.oreumit.com/api/');
  });

  test(
    'builds URLs with and without a leading slash and drops null query values',
    () {
      final api = client((_) async => json({'success': true, 'data': null}));
      expect(
        api.uri('/course/places').toString(),
        'https://www.oreumit.com/api/course/places',
      );
      expect(
        api.uri('kma/now', {
          'lat': '33.50000',
          'lon': 126.5,
          'x': null,
        }).toString(),
        'https://www.oreumit.com/api/kma/now?lat=33.50000&lon=126.5',
      );
      expect(
        api.uri('/bike/stamps', {
          'id': ['a', 'b'],
        }).queryParametersAll['id'],
        ['a', 'b'],
      );
    },
  );

  test('returns envelope data and sends UTF-8 JSON', () async {
    final api = client((r) async {
      expect(r.method, 'POST');
      expect(r.headers['Content-Type'], startsWith('application/json'));
      expect(jsonDecode(r.body)['places'], ['성산일출봉']);
      return json({
        'success': true,
        'data': {'title': '한라산'},
      });
    });
    expect(
      (await api.post('/plan', {
        'places': ['성산일출봉'],
      }))['title'],
      '한라산',
    );
  });

  test(
    'failure uses message, then code, then 요청 실패, keeping status/field/data',
    () async {
      var body = <String, Object?>{
        'success': false,
        'message': '닉네임을 확인해 주세요.',
        'code': 'nick',
        'field': 'nickname',
        'data': {'checks': []},
      };
      final api = client((_) async => json(body, 400));
      await expectLater(
        api.get('/challenge/start'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.message, 'message', '닉네임을 확인해 주세요.')
              .having((e) => e.status, 'status', 400)
              .having((e) => e.code, 'code', 'nick')
              .having((e) => e.field, 'field', 'nickname')
              .having((e) => e.data, 'data', {'checks': []}),
        ),
      );
      body = {'success': false, 'code': 'rate_limited'};
      await expectLater(
        api.get('/x'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'rate_limited',
          ),
        ),
      );
      body = {'success': false};
      await expectLater(
        api.get('/x'),
        throwsA(
          isA<ApiException>().having((e) => e.message, 'message', '요청 실패'),
        ),
      );
    },
  );

  test('non-JSON responses fail like the web (HTTP <status>)', () async {
    final api = client((_) async => http.Response('<html>proxy</html>', 502));
    await expectLater(
      api.get('/meta'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.message, 'message', 'HTTP 502')
            .having((e) => e.failure, 'failure', ApiFailure.format),
      ),
    );
  });

  test('success:true with HTTP error is still an error', () async {
    final api = client((_) async => json({'success': true, 'data': 1}, 500));
    await expectLater(api.get('/x'), throwsA(isA<ApiException>()));
  });

  test(
    'Bearer is attached except on public reads; explicit Authorization wins',
    () async {
      final seen = <String, String?>{};
      final api = client((r) async {
        seen['${r.method} ${r.url.path}'] = r.headers['Authorization'];
        return json({'success': true, 'data': null});
      }, bearer: () async => 'tok');
      await api.get('/course/places');
      await api.get('/kma/aws');
      await api.get('/bike/hall');
      await api.get('/course/plans');
      await api.post('/course/places', {});
      await api.get(
        '/member/profile',
        headers: {'Authorization': 'Bearer other'},
      );
      expect(seen['GET /api/course/places'], isNull);
      expect(seen['POST /api/course/places'], 'Bearer tok');
      expect(seen['GET /api/kma/aws'], isNull);
      expect(seen['GET /api/bike/hall'], isNull);
      expect(seen['GET /api/course/plans'], 'Bearer tok');
      expect(seen['GET /api/member/profile'], 'Bearer other');
      expect(ApiConfig.isPublicRead('GET', '/course/places?x=1'), isTrue);
      expect(ApiConfig.isPublicRead('POST', '/course/places'), isFalse);
      expect(
        ApiConfig.isPublicRead('GET', '/course/hub/oreum/places/hub-oreum-1'),
        isTrue,
      );
    },
  );

  test('ApiAuth.required throws the sign-in message when signed out', () async {
    var called = false;
    final api = client((_) async {
      called = true;
      return json({'success': true});
    }, bearer: () async => null);
    await expectLater(
      api.get('/course/plans', auth: ApiAuth.required),
      throwsA(
        isA<ApiException>()
            .having((e) => e.message, 'message', '로그인 후 이용해 주세요.')
            .having((e) => e.failure, 'failure', ApiFailure.unauthenticated),
      ),
    );
    expect(called, isFalse);
  });

  test('DELETE carries a JSON body', () async {
    final api = client((r) async {
      expect(r.method, 'DELETE');
      expect(jsonDecode(r.body), {'id': 3});
      return json({'success': true, 'data': 'ok'});
    });
    expect(await api.delete('/routes/3', body: {'id': 3}), 'ok');
  });

  test('timeout and cancellation are reported separately', () async {
    final never = Completer<http.Response>();
    final api = client(
      (_) => never.future,
      timeout: const Duration(milliseconds: 30),
    );
    await expectLater(
      api.get('/plan'),
      throwsA(
        isA<ApiException>().having((e) => e.isTimeout, 'timeout', isTrue),
      ),
    );
    final token = CancelToken();
    final f = api.get(
      '/plan',
      timeout: const Duration(seconds: 5),
      cancel: token,
    );
    token.cancel();
    await expectLater(
      f,
      throwsA(
        isA<ApiException>().having((e) => e.isCancelled, 'cancelled', isTrue),
      ),
    );
    await expectLater(
      api.get('/plan', cancel: token),
      throwsA(isA<ApiException>().having((e) => e.isCancelled, 'c', isTrue)),
    );
  });

  test('network errors become ApiFailure.network', () async {
    final api = client((_) async => throw http.ClientException('offline'));
    await expectLater(
      api.get('/meta'),
      throwsA(
        isA<ApiException>().having((e) => e.isNetwork, 'network', isTrue),
      ),
    );
  });

  test(
    'community guest cookie is stored from Set-Cookie and sent on /community only',
    () async {
      final token = 'A' * 43;
      final storage = MemorySecretStorage();
      final jar = CommunityCookieJar(storage: storage);
      final cookies = <String, String?>{};
      final api = client((r) async {
        cookies[r.url.path] = r.headers['Cookie'];
        return json(
          {'success': true, 'data': null},
          200,
          {
            if (r.url.path == '/api/community/posts')
              'set-cookie':
                  'oreum_community_guest_v1=$token; Path=/api/community; HttpOnly; Secure; SameSite=Lax',
          },
        );
      }, cookies: jar);
      await api.get('/community/posts');
      // No community cookie before the server issued one; the record-owner
      // cookie is made on the device and goes on every call to the API.
      final owner = cookies['/api/community/posts']!;
      expect(
        owner,
        matches(RegExp(r'^oreum_record_owner_v1=[A-Za-z0-9_-]{43}$')),
      );
      expect(storage.values.values.single, token);
      await api.post('/community/posts/1/like', {});
      await api.get('/meta');
      expect(
        cookies['/api/community/posts/1/like'],
        'oreum_community_guest_v1=$token; $owner',
      );
      expect(cookies['/api/meta'], owner);
      // A new jar reads the stored token.
      expect(
        await CommunityCookieJar(storage: storage).cookieHeader(),
        'oreum_community_guest_v1=$token',
      );
      await jar.absorb(
        'oreum_community_guest_v1=; Max-Age=0; Path=/api/community',
      );
      expect(await jar.cookieHeader(), isNull);
      expect(storage.values, isEmpty);
    },
  );

  test(
    'raw bytes: upload returns envelope data, download keeps bytes and file name',
    () async {
      final api = client((r) async {
        if (r.method == 'POST') {
          expect(r.headers['Content-Type'], 'image/jpeg');
          expect(r.bodyBytes, [1, 2, 3]);
          return json({
            'success': true,
            'data': {'id': 9},
          });
        }
        if (r.url.path.endsWith('missing')) {
          return json({'success': false, 'message': '없음'}, 404);
        }
        return http.Response.bytes(
          [37, 80, 68, 70],
          200,
          headers: {
            'content-type': 'application/pdf',
            'content-disposition':
                "attachment; filename*=UTF-8''%ED%95%9C%EB%9D%BC%EC%82%B0.pdf",
          },
        );
      });
      expect(
        (await api.sendBytes(
          'POST',
          '/cert/photo',
          Uint8List.fromList([1, 2, 3]),
          contentType: 'image/jpeg',
        ))['id'],
        9,
      );
      final file = await api.getBytes('/hike/certificate/1');
      expect(file.bytes, [37, 80, 68, 70]);
      expect(file.contentType, 'application/pdf');
      expect(file.fileName, '한라산.pdf');
      await expectLater(
        api.getBytes('/missing'),
        throwsA(isA<ApiException>().having((e) => e.message, 'm', '없음')),
      );
    },
  );

  test('parseInBackground gives the same result', () async {
    final api = client(
      (_) async => json({
        'success': true,
        'data': {'count': 2},
      }),
    );
    expect(
      (await api.get('/course/places', parseInBackground: true))['count'],
      2,
    );
  });
}
