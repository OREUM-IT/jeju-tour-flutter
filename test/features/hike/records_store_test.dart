import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/auth/auth_controller.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/features/hike/records/records_store.dart';

import 'hike_harness.dart';

Map<String, dynamic> rec(
  String date, {
  String trail = '성판악',
  String no = '',
  String? mime,
  String certNo = '',
}) => {
  'id': recordId(date, trail),
  'hikeDate': date,
  'trail': trail,
  'reservationNo': no,
  'party': null,
  'certNo': certNo,
  'certDate': mime == null ? null : date,
  'certMime': mime,
  'certSize': mime == null ? null : 2048,
  'certAddedAt': null,
  'updatedAt': '2026-11-20T00:00:00Z',
};

void main() {
  late List<http.Request> seen;
  late FutureOr<http.Response> Function(http.Request) handler;
  late DateTime now;

  ({HikeRecordsStore store, AuthController auth, dynamic gotrue}) make() {
    final gotrue = fakeGoTrue();
    final auth = AuthController(gotrue);
    final store = HikeRecordsStore(
      ApiClient(
        client: MockClient((_) async => okJson({})),
        baseUri: Uri.parse('https://www.oreumit.com/api/'),
        cookies: CommunityCookieJar(storage: MemorySecretStorage()),
      ),
      auth,
      client: MockClient((r) async {
        seen.add(r);
        return handler(r);
      }),
      clock: () => now,
    );
    addTearDown(store.dispose);
    addTearDown(auth.dispose);
    return (store: store, auth: auth, gotrue: gotrue);
  }

  setUp(() {
    seen = [];
    now = DateTime.utc(2026, 11, 26);
    handler = (_) => okJson([rec('2026-11-26', no: 'R_1234')]);
  });

  test('links match the web (visithalla)', () {
    expect(
      reserveUrl('관음사'),
      'https://visithalla.jeju.go.kr/reservation/firstComeStep.do?courseSeq=244',
    );
    expect(reserveUrl('성판악'), endsWith('courseSeq=242'));
    expect(qrUrl, 'https://visithalla.jeju.go.kr/mypage/reservationList.do');
    expect(recordId('2026-11-26', '관음사'), '2026-11-26-gs');
    expect(isResvTrail('성판악'), isTrue);
    expect(isResvTrail('영실'), isFalse);
  });

  test('signed out: nothing is requested and the view is empty', () async {
    final m = make();
    await m.store.reload();
    expect(seen, isEmpty);
    final v = m.store.view();
    expect(v.signedIn, isFalse);
    expect(v.ready, isFalse);
    expect(v.loading, isFalse);
  });

  test(
    'list load with Bearer, staleness after 2 minutes, error keeps list',
    () async {
      final m = make();
      await signIn(m.gotrue, 'm1');
      await m.store.reload();
      expect(seen.single.method, 'GET');
      expect(
        seen.single.url.toString(),
        'https://www.oreumit.com/api/member/hike-records/',
      );
      expect(seen.single.headers['Authorization'], 'Bearer token-m1');
      expect(m.store.view().ready, isTrue);
      expect(m.store.view().records.single.reservationNo, 'R_1234');

      // A revisit within 2 minutes does nothing; after 2 minutes it reloads.
      m.store.revisit();
      expect(seen, hasLength(1));
      now = now.add(const Duration(minutes: 2, seconds: 1));
      handler = (_) => failJson(
        503,
        '서버 저장소에 연결하지 못했습니다. 잠시 후 다시 시도해 주세요.',
        code: 'records_unavailable',
      );
      m.store.revisit();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(seen, hasLength(2));
      final v = m.store.view();
      expect(v.records, hasLength(1), reason: 'failed refetch keeps the list');
      expect(v.ready, isTrue);
      expect(v.error, '서버 저장소에 연결하지 못했습니다. 잠시 후 다시 시도해 주세요.');
      // After a failure a revisit retries at once.
      handler = (_) => okJson([rec('2026-11-26', no: 'R_1234')]);
      m.store.revisit();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(seen, hasLength(3));
      expect(m.store.view().error, '');
    },
  );

  test('mark booked → PUT with create:true; local upsert sorted', () async {
    final m = make();
    await signIn(m.gotrue, 'm1');
    handler = (_) => okJson(<Object>[]);
    await m.store.reload();
    handler = (r) {
      final b = jsonDecode(r.body) as Map<String, dynamic>;
      return okJson(
        rec(
          b['hikeDate'] as String,
          trail: b['trail'] as String,
          no: b['reservationNo'] as String,
        ),
      );
    };
    await m.store.save('2026-12-03', '성판악', '  R_9999 ', 2, create: true);
    final put = seen.last;
    expect(put.method, 'PUT');
    expect(put.url.path, '/api/member/hike-records/2026-12-03-sp');
    expect(jsonDecode(put.body), {
      'hikeDate': '2026-12-03',
      'trail': '성판악',
      'reservationNo': 'R_9999',
      'party': 2,
      'create': true,
    });
    await m.store.save('2026-12-10', '관음사', '', null, create: true);
    expect(m.store.view().records.map((r) => r.id), [
      '2026-12-10-gs',
      '2026-12-03-sp',
    ]);
  });

  test('delete sends ?cert=none; 409 cert_exists reloads the list', () async {
    final m = make();
    await signIn(m.gotrue, 'm1');
    await m.store.reload();
    expect(seen, hasLength(1));
    handler = (r) => r.method == 'DELETE'
        ? failJson(
            409,
            '이 기록에 다른 곳에서 올린 등정인증서가 있어요. 목록을 새로 불러왔으니 다시 확인해 주세요.',
            code: 'cert_exists',
          )
        : okJson([rec('2026-11-26', mime: 'application/pdf')]);
    await expectLater(
      m.store.delete('2026-11-26-sp', hasCert: false),
      throwsA(
        isA<HikeApiError>()
            .having((e) => e.code, 'code', 'cert_exists')
            .having((e) => e.status, 'status', 409),
      ),
    );
    expect(seen[1].method, 'DELETE');
    expect(seen[1].url.query, 'cert=none');
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(seen.last.method, 'GET', reason: 'list reloaded after conflict');
    expect(m.store.view().records.single.hasCert, isTrue);

    handler = (_) => okJson(null);
    await m.store.delete('2026-11-26-sp', hasCert: true);
    expect(seen.last.url.query, '');
    expect(m.store.view().records, isEmpty);
  });

  test('certificate upload: >4 MB blocked before any request; raw bytes with '
      'X-Cert-No; hints returned; PATCH number', () async {
    final m = make();
    await signIn(m.gotrue, 'm1');
    await m.store.reload();
    final before = seen.length;
    await expectLater(
      m.store.upload('2026-11-26-sp', Uint8List(4 * 1024 * 1024 + 1), ''),
      throwsA(
        isA<HikeApiError>().having(
          (e) => e.message,
          'message',
          '4MB 이하 파일만 올릴 수 있어요.',
        ),
      ),
    );
    expect(seen, hasLength(before), reason: 'nothing sent');

    handler = (r) => okJson(rec('2026-11-26', mime: 'application/pdf'), 200, {
      'hints': {
        'certNo': '12345',
        'dates': ['2026-11-25'],
        'dateMatched': false,
      },
    });
    final up = await m.store.upload(
      '2026-11-26-sp',
      Uint8List.fromList([37, 80, 68, 70]),
      ' 777 ',
    );
    final post = seen.last;
    expect(post.method, 'POST');
    expect(post.url.path, '/api/member/hike-records/2026-11-26-sp/certificate');
    expect(post.headers['Content-Type'], 'application/octet-stream');
    expect(post.headers['X-Cert-No'], '777');
    expect(post.headers.containsKey('X-Cert-Replace'), isFalse);
    expect(post.bodyBytes, [37, 80, 68, 70]);
    expect(up.hints.certNo, '12345');
    expect(up.hints.dateMatched, isFalse);
    expect(m.store.view().records.single.hasCert, isTrue);

    handler = (_) =>
        okJson(rec('2026-11-26', mime: 'application/pdf', certNo: '12345'));
    final r = await m.store.setCertificateNo('2026-11-26-sp', ' 12345 ');
    expect(seen.last.method, 'PATCH');
    expect(jsonDecode(seen.last.body), {'certNo': '12345'});
    expect(r.certNo, '12345');

    // 409 cert_exists on upload also reloads.
    handler = (r) => r.method == 'POST'
        ? failJson(409, '…', code: 'cert_exists')
        : okJson(<Object>[]);
    await expectLater(
      m.store.upload('2026-11-26-sp', Uint8List.fromList([1]), ''),
      throwsA(isA<HikeApiError>()),
    );
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(seen.last.method, 'GET');
  });

  test('an account switch clears the store and drops late answers', () async {
    final m = make();
    await signIn(m.gotrue, 'm1');
    final gate = Completer<http.Response>();
    handler = (_) => gate.future;
    final load = m.store.reload();
    await Future<void>.delayed(Duration.zero);
    expect(m.store.owner, 'm1');
    // Another member signs in before the answer arrives.
    await signIn(m.gotrue, 'm2');
    expect(m.store.owner, isNull, reason: 'cleared at once');
    expect(m.store.records, isEmpty);
    gate.complete(okJson([rec('2026-11-26', no: 'R_OLD1')]));
    await load;
    expect(m.store.records, isEmpty, reason: 'late m1 answer dropped');
    expect(m.store.view('m2').ready, isFalse);

    handler = (_) => okJson([rec('2026-12-01', no: 'R_M2XX')]);
    await m.store.reload();
    expect(m.store.view('m2').records.single.reservationNo, 'R_M2XX');
    expect(seen.last.headers['Authorization'], 'Bearer token-m2');
  });
}
