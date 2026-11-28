import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/features/theme/custom_themes.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';

http.Response _ok(Object? data) => http.Response(
  jsonEncode({'success': true, 'data': data}),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, Object?> _theme(
  String id,
  int revision, {
  List<String> ids = const ['cur-1'],
}) => {
  'id': id,
  'name': '바다 하루',
  'description': '',
  'icon': 'sea',
  'placeIds': ids,
  'places': [],
  'revision': revision,
  'createdAt': '2026-11-27T00:00:00Z',
  'updatedAt': '2026-11-27T00:00:00Z',
};

void main() {
  late List<http.Request> seen;
  late String? owner;

  CustomThemesStore store(
    Future<http.Response> Function(http.Request r) handler,
  ) {
    seen = [];
    owner = 'user-1';
    return CustomThemesStore(
      ApiClient(
        client: MockClient((r) {
          seen.add(r);
          return handler(r);
        }),
      ),
      ownerOf: () => owner,
      headersFor: (o) async => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer token-$o',
      },
    );
  }

  const input = CustomThemeInput(
    name: '  바다 하루 ',
    description: '',
    icon: CourseCat.sea,
    placeIds: ['cur-1', 'cur-2', 'cur-1'],
    revision: 3,
  );

  test('GET lists the member themes with the Bearer header', () async {
    final s = store(
      (r) async => _ok([
        _theme('t1', 1),
        {'bad': true},
      ]),
    );
    await s.reload();
    expect(seen.single.method, 'GET');
    expect(seen.single.url.path, '/api/course/themes');
    expect(seen.single.headers['Authorization'], 'Bearer token-user-1');
    expect(s.state.themes.map((t) => t.id), ['t1']);
    expect(s.state.loading, isFalse);
  });

  test('PUT sends the cleaned draft with its revision', () async {
    final s = store((r) async => _ok(_theme('t1', 4, ids: ['cur-1', 'cur-2'])));
    final saved = await s.save(input, 't1');
    final r = seen.single;
    expect(r.method, 'PUT');
    expect(r.url.path, '/api/course/themes/t1');
    final body = jsonDecode(r.body) as Map;
    expect(body['revision'], 3);
    expect(body['name'], '바다 하루');
    expect(body['placeIds'], ['cur-1', 'cur-2']);
    expect(body['icon'], 'sea');
    expect(saved.revision, 4);
    expect(s.state.themes.single.id, 't1');
  });

  test('a 409 conflict shows the server message', () async {
    const msg = '다른 기기에서 먼저 바뀐 테마예요. 새로 불러온 뒤 다시 저장해 주세요.';
    final s = store(
      (r) async => http.Response(
        jsonEncode({'success': false, 'message': msg}),
        409,
        headers: {'content-type': 'application/json; charset=utf-8'},
      ),
    );
    await expectLater(
      s.save(input, 't1'),
      throwsA(isA<CustomThemeError>().having((e) => e.message, 'message', msg)),
    );
    expect(s.state.error, msg);
    expect(s.state.busy, isFalse);
  });

  test('DELETE sends the revision and removes the theme', () async {
    final s = store(
      (r) async => r.method == 'GET' ? _ok([_theme('t1', 2)]) : _ok(null),
    );
    await s.reload();
    await s.remove(s.state.themes.single);
    final del = seen.last;
    expect(del.method, 'DELETE');
    expect(del.url.path, '/api/course/themes/t1');
    expect(jsonDecode(del.body), {'revision': 2});
    expect(s.state.themes, isEmpty);
  });

  test('writes run one after another (serialized queue)', () async {
    final gate = Completer<void>();
    final order = <String>[];
    final s = store((r) async {
      final id = r.url.pathSegments.last;
      order.add('start $id');
      if (id == 'a') await gate.future;
      order.add('end $id');
      return _ok(_theme(id, 1));
    });
    final a = s.save(input, 'a');
    final b = s.save(input, 'b');
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(order, ['start a']);
    expect(s.state.busy, isTrue);
    gate.complete();
    await Future.wait([a, b]);
    expect(order, ['start a', 'end a', 'start b', 'end b']);
    expect(s.state.themes.map((t) => t.id), ['b', 'a']);
  });

  test('invalid drafts are rejected before the queue', () async {
    final s = store((r) async => _ok(null));
    await expectLater(
      s.save(
        const CustomThemeInput(
          name: ' ',
          description: '',
          icon: CourseCat.sea,
          placeIds: ['x'],
        ),
        't',
      ),
      throwsA(isA<CustomThemeError>()),
    );
    expect(seen, isEmpty);
  });

  test('an account change discards the previous account results', () async {
    final gate = Completer<http.Response>();
    final s = store((r) => gate.future);
    final pending = s.reload();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    owner = 'user-2';
    s.accountChanged();
    gate.complete(_ok([_theme('old', 1)]));
    await expectLater(pending, throwsA(isA<CustomThemeError>()));
    expect(s.owner, 'user-2');
    expect(s.state.themes, isEmpty);
  });

  test('signed out: nothing is requested', () async {
    final s = store((r) async => _ok([]));
    owner = null;
    s.accountChanged();
    await s.reload();
    expect(seen, isEmpty);
  });
}
