import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/data/hub_catalogue_repository.dart';
import 'package:jeju_tour_flutter/models/hub.dart';

/// locate() / restorePlace() must complete (the `??= … whenComplete(() =>
/// map.remove(id))` arrow body made each future wait on itself).
void main() {
  HubCatalogueRepository repo(bool withPlace) => HubCatalogueRepository(
    ApiClient(
      baseUri: Uri.parse('https://www.oreumit.com/api/'),
      client: MockClient(
        (r) async => http.Response(
          jsonEncode({
            'success': true,
            'data': withPlace
                ? {
                    'place': {
                      'id': 'hub-lodging-1',
                      'name': '숙소',
                      'cat': 'stay',
                      'lat': 33.5,
                      'lon': 126.5,
                    },
                  }
                : {'message': '자료상 정상 영업이 확인되지 않아 숙소로 담을 수 없습니다.'},
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
    ),
  );

  const record = HubRecord(
    id: 'hub-lodging-1',
    kind: 'lodging',
    name: '숙소',
    source: '',
    address: '제주시',
    asOf: '',
  );
  const limit = Duration(seconds: 3);

  test('restorePlace completes with the place, then with the error', () async {
    final ok = await repo(true).restorePlace('hub-lodging-1').timeout(limit);
    expect(ok.name, '숙소');
    await expectLater(
      repo(false).restorePlace('hub-lodging-1').timeout(limit),
      throwsA(isA<StateError>()),
    );
  });

  test('locate completes; a failed locate can be retried', () async {
    final ok = await repo(true).locate(record).timeout(limit);
    expect(ok.id, 'hub-lodging-1');
    final r = repo(false);
    for (var i = 0; i < 2; i++) {
      await expectLater(
        r.locate(record).timeout(limit),
        throwsA(isA<StateError>()),
      );
    }
    expect(r.value.errors[record.id], contains('정상 영업'));
  });
}
