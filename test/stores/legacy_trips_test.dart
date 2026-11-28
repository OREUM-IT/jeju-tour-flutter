import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/stores/legacy_trips.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('the old device list offers its 등반 일정 and keeps routes', () async {
    SharedPreferences.setMockInitialValues({
      LegacyTripList.key: jsonEncode([
        {
          'id': '1',
          'title': '한라산 1박',
          'kind': 'plan',
          'data': {'days': []},
          'savedAt': '2026-10-01T00:00:00.000',
        },
        {
          'id': '2',
          'title': '코스 그리기',
          'kind': 'route',
          'data': {'points': []},
          'savedAt': '2026-10-02T00:00:00.000',
        },
        {'id': '3', 'title': '빈 일정', 'kind': 'plan', 'data': {}},
      ]),
    });
    final prefs = await SharedPreferences.getInstance();
    final list = LegacyTripList(prefs);
    expect(list.items, hasLength(3));
    expect(list.plans().map((p) => p.id), ['1']);
    expect(list.plans().single.title, '한라산 1박');

    await list.remove('1');
    expect(LegacyTripList(prefs).items.map((i) => i.id), ['2', '3']);
    // The entries that stay are written back unchanged.
    final kept = jsonDecode(prefs.getString(LegacyTripList.key)!) as List;
    expect((kept.first as Map)['savedAt'], '2026-10-02T00:00:00.000');

    await list.remove('2');
    await list.remove('3');
    expect(prefs.containsKey(LegacyTripList.key), isFalse);
  });

  test('corrupt saved JSON reads as an empty list', () async {
    SharedPreferences.setMockInitialValues({LegacyTripList.key: '{bad json'});
    final list = LegacyTripList(await SharedPreferences.getInstance());
    expect(list.items, isEmpty);
    expect(list.plans(), isEmpty);
  });
}
