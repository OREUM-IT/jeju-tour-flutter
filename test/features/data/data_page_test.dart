import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/data/data_page.dart';
import 'package:jeju_tour_flutter/features/data/entry.dart';
import 'package:jeju_tour_flutter/models/json.dart';
import 'package:jeju_tour_flutter/models/meta.dart';

import '../account/wp9_harness.dart';

Map<String, dynamic> metaJson() => {
  'storage': {'mode': 'supabase', 'error': null},
  'weather': {
    'openWeather': {'configured': false, 'ok': false, 'error': null},
    'openMeteo': true,
  },
  'dataGaps': [
    {
      'area': '교통',
      'item': '버스 실시간 위치',
      'status': 'partial',
      'done': '정류장 시간표',
      'next': '실시간 위치',
      'why': '환승 시간',
      'source': '제주 BIS',
    },
    {
      'area': '기상',
      'item': '산악 예보',
      'status': 'done',
      'why': '등반 판단',
      'source': '기상청',
    },
  ],
  'trails': [
    {
      'name': '성판악',
      'summit': true,
      'km': 9.6,
      'up_min': 270,
      'mean_deg': 7.1,
      'max_deg': 25,
      'steep20_pc': 3,
    },
  ],
  'olle': [
    {
      'id': 'o1',
      'label': '01코스',
      'name': '시흥 - 광치기 올레',
      'length_km': 15.1,
      'time': '4-5시간',
      'level': '중',
    },
  ],
  'hayoung': [
    {
      'id': 'h1',
      'label': '하영올레 1코스',
      'start_name': '서귀포시청',
      'length_km': 8.9,
      'time': '약 3시간',
      'level': '하',
    },
  ],
  'rules': {
    'winter': {
      'label': '동절기',
      'entryOpen': 360,
      'entryClose': {'성판악': 720},
      'summitLeave': 810,
    },
    'summer': {
      'label': '하절기',
      'entryOpen': 300,
      'entryClose': {'성판악': 780},
      'summitLeave': 870,
    },
  },
};

void main() {
  // The asset cache keeps futures from a previous test's fake-async zone.
  setUp(() => rootBundle.clear());

  test('the bundled catalogue has 55 sources in 8 groups', () {
    final raw = jsonDecode(
      File('assets/data/data-sources.json').readAsStringSync(),
    );
    final inv = jsonDecode(
      File('assets/data/public-service-inventory.json').readAsStringSync(),
    );
    final c = DataCatalogue(asMap(raw), asMaps(inv));
    expect(c.sourceGroups, hasLength(8));
    expect(c.sourceCount, 55);
    expect(c.inventory, isNotEmpty);
    expect(c.photos, hasLength(14));
    expect(c.cop30, startsWith('produced using Copernicus WorldDEM-30'));
  });

  test('live status from /api/meta', () {
    final meta = Meta(metaJson());
    String t(String k, [Map<String, Object?>? v]) => k;
    expect(liveStatus({'live': 'storage'}, meta, t), '서버 저장소 연결됨');
    expect(liveStatus({'live': 'openWeather'}, meta, t), '이 서버: 꺼짐(키 없음)');
    final failing = Meta({
      ...metaJson(),
      'weather': {
        'openWeather': {'configured': true, 'error': 'HTTP 401'},
      },
    });
    expect(
      liveStatus({'live': 'openWeather'}, failing, t),
      '이 서버: 키 있음 · 최근 호출 실패',
    );
    expect(liveStatus({'name': 'x'}, meta, t), isNull);
  });

  test('English licence strings stay untranslated; templates translate', () {
    String t(String k, [Map<String, Object?>? v]) {
      var s = 'T[$k]';
      v?.forEach((key, value) => s = s.replaceAll('{$key}', '$value'));
      return s;
    }

    expect(
      tk(t, 'ODbL · © OpenStreetMap contributors'),
      'ODbL · © OpenStreetMap contributors',
    );
    expect(tk(t, '이용 조건 미기록'), 'T[이용 조건 미기록]');
    expect(courseLabel(t, '01코스'), 'T[01코스]');
    expect(courseLabel(t, '하영올레 2코스'), 'T[하영올레 2코스]');
    expect(olleDuration(t, '4-5시간'), 'T[4-5시간]');
    expect(olleDuration(t, '약 1시간 30분'), 'T[약 1시간 30분]');
  });

  for (final width in [360.0, 1280.0]) {
    testWidgets('data page fits at $width', (tester) async {
      final h = await pumpWp9(
        tester,
        const DataEntry(),
        width: width,
        backend: MockBackend([
          (r) => r.path == '/meta' ? ok(metaJson()) : null,
        ]),
      );
      // Asset loading is real I/O: give it real time.
      for (
        var i = 0;
        i < 40 && find.text('어디서 가져오나요').evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.text('데이터 출처'), findsOneWidget);
      expect(find.text('어디서 가져오나요'), findsOneWidget);
      expect(find.text('55개'), findsWidgets);
      expect(find.text('반영 1/2'), findsOneWidget);
      expect(find.text('하절기'), findsOneWidget);
      // Open the 회원·저장 group: the live storage status from /api/meta.
      await tapIn(tester, find.text('회원·저장'));
      await settle(tester);
      expect(
        find.textContaining('서버 저장소 연결됨', findRichText: true),
        findsOneWidget,
      );
      // Copernicus licence text untranslated.
      expect(
        find.textContaining('produced using Copernicus WorldDEM-30'),
        findsOneWidget,
      );
      expectClean(tester);
      await tapIn(tester, find.text('홈으로 돌아가기'));
      expect(h.intents.calls, contains('goHome'));
    });
  }
}
