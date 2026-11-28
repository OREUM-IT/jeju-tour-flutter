import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/route/route_logic.dart';
import 'package:jeju_tour_flutter/features/route/route_page.dart';
import 'package:jeju_tour_flutter/models/plan.dart';

import '../challenge/harness.dart';

final _plan = fixtureData('route/fixtures/plan.json');
final _presets = fixtureData('route/fixtures/presets.json');

String _gpx(int n) {
  final b = StringBuffer(
    '<?xml version="1.0"?><gpx version="1.1"><trk><name>긴 트랙 &amp; 테스트</name><trkseg>',
  );
  for (var i = 0; i < n; i++) {
    b.write(
      '<trkpt lat="${33 + i / 1e5}" lon="${126 + i / 1e5}"><ele>${i % 100}</ele></trkpt>',
    );
  }
  b.write('</trkseg></trk></gpx>');
  return b.toString();
}

void main() {
  group('logic', () {
    test('the 61st control point is blocked', () {
      var pts = <Pair>[];
      for (var i = 0; i < 60; i++) {
        pts = addPoint(pts, (lat: 33.0 + i / 1000, lon: 126.5))!;
      }
      expect(pts.length, 60);
      expect(addPoint(pts, (lat: 34.0, lon: 126.0)), isNull);
    });

    test(
      'undo history keeps 50 states; redo after undo; commit clears redo',
      () {
        var h = History.empty;
        for (var i = 0; i < 70; i++) {
          h = h.commit([(lat: i.toDouble(), lon: 0)]);
        }
        expect(h.past.length, 50);
        h = h.undo();
        expect(h.now.single.lat, 68);
        expect(h.canRedo, isTrue);
        h = h.redo();
        expect(h.now.single.lat, 69);
        h = h.undo().commit([(lat: -1, lon: 0)]);
        expect(h.canRedo, isFalse);
      },
    );

    test('reverse and out-and-back', () {
      expect(reversed([1, 2, 3]), [3, 2, 1]);
      expect(outAndBack([1, 2, 3]), [1, 2, 3, 2, 1]);
      expect(outAndBack([1]), [1]);
    });

    test(
      'GPX import of a 10k-point file is down-sampled to ≤5000 (last kept)',
      () {
        final g = parseGpx(_gpx(10000));
        expect(g.coords.length, lessThanOrEqualTo(5000));
        expect(g.coords.length, 5000); // every 2nd point + the last
        expect(g.coords.last.lat, closeTo(33 + 9999 / 1e5, 1e-12));
        expect(g.name, '긴 트랙 & 테스트');
        expect(parseGpx(_gpx(3000)).coords.length, 3000);
      },
    );

    test('GPX name: first trk/rte/metadata > name in document order', () {
      const pts =
          '<trkseg><trkpt lat="33.1" lon="126.1"><name>pt</name></trkpt>'
          '<trkpt lat="33.2" lon="126.2"/></trkseg>';
      expect(
        parseGpx(
          '<gpx><metadata><author><name>나</name></author><name>메타</name>'
          '</metadata><trk><name>트랙</name>$pts</trk></gpx>',
        ).name,
        '메타',
      );
      expect(
        parseGpx(
          '<gpx><trk><desc>d</desc><name>트랙</name>$pts</trk></gpx>',
        ).name,
        '트랙',
      );
      expect(parseGpx('<gpx><trk>$pts</trk></gpx>').name, isNull);
    });

    test('GPX without points / not GPX throws the web messages', () {
      expect(
        () => parseGpx('<gpx><trk></trk></gpx>'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'm',
            'GPX에 경로 좌표가 없습니다',
          ),
        ),
      );
      expect(
        () => parseGpx('hello'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'm',
            'GPX 파일을 읽지 못했습니다',
          ),
        ),
      );
      // rtept fallback
      expect(
        parseGpx(
          '<gpx><rte><rtept lat="33.1" lon="126.1"/><rtept lat=\'33.2\' lon=\'126.2\'/></rte></gpx>',
        ).coords.length,
        2,
      );
    });

    test('GPX export contains <ele> and one <wpt> per cue', () {
      final r = RouteResult(Map<String, dynamic>.from(_plan as Map));
      final gpx = buildGpx('제주 <시내> & "길"', r.profile, r.cues);
      expect(RegExp('<wpt ').allMatches(gpx).length, r.cues.length);
      expect(RegExp('<trkpt ').allMatches(gpx).length, r.profile.length);
      expect(RegExp('<ele>').allMatches(gpx).length, r.profile.length);
      expect(gpx, contains('<name>제주 &lt;시내&gt; &amp; &quot;길&quot;</name>'));
      // round trip
      expect(parseGpx(gpx).coords.length, r.profile.length);
      expect(gpxFileName('a/b:c'), 'a_b_c.gpx');
    });

    test('plan-day import drops near-duplicates and caps at 60', () {
      final steps = [
        for (var i = 0; i < 80; i++)
          {
            'place': {'name': 'p$i', 'lat': 33.3 + i * 0.01, 'lon': 126.5},
          },
        {'place': null},
      ];
      steps.insert(1, {
        'place': {'name': 'dup', 'lat': 33.3001, 'lon': 126.5001},
      });
      final d = PlanDay({'day': 1, 'date': '2026-12-01', 'steps': steps});
      final pts = planDayPoints(d);
      expect(pts.length, 60);
      expect(pts[1].lat, closeTo(33.31, 1e-9));
    });

    test('presets are grouped in first-seen order', () {
      final list = [
        for (final m in _presets as List)
          PresetItem(Map<String, dynamic>.from(m as Map)),
      ];
      final g = groupPresets(list);
      expect(g.keys.first, 'Zero-Peak · 올레길 (0m)');
      expect(g.values.fold<int>(0, (s, l) => s + l.length), list.length);
    });
  });

  for (final width in [360.0, 1280.0]) {
    testWidgets('코스 그리기 at $width: plan, stats, 61st tap hint, GPX export', (
      tester,
    ) async {
      String? shared;
      debugShareFile = (name, content) async => shared = content;
      addTearDown(() => debugShareFile = null);
      final log = await pumpFeature(
        tester,
        const RoutePlannerPage(),
        width: width,
        route: (m, p, q, b) => switch (p) {
          '/route/presets' => (200, ok(_presets)),
          '/route/plan' => (200, ok(_plan)),
          _ => (404, failEnv('없음')),
        },
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('코스 그리기'), findsOneWidget);
      final state = tester.state<RoutePlannerPageState>(
        find.byType(RoutePlannerPage),
      );
      state.onMapTap((lat: 33.4996, lon: 126.5312));
      state.onMapTap((lat: 33.5101, lon: 126.4914));
      await tester.pump(const Duration(milliseconds: 600));
      await settle(tester);
      final post = log.lastWhere((s) => s.method == 'POST');
      expect(post.url.path, '/api/route/plan');
      expect((post.body as Map)['mode'], 'bike');
      expect(((post.body as Map)['points'] as List).length, 2);
      expect(find.text('4.1 km'), findsOneWidget);
      expect(tester.takeException(), isNull);
      for (var i = 0; i < 58; i++) {
        state.onMapTap((lat: 33.3 + i / 1000, lon: 126.6));
      }
      expect(state.points.length, 60);
      state.onMapTap((lat: 33.9, lon: 126.9));
      await tester.pump();
      expect(state.points.length, 60);
      expect(find.text('지점은 최대 60개까지 넣을 수 있어요'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 600));
      await settle(tester);
      await state.exportGpx();
      expect(shared, isNotNull);
      expect(shared, contains('<ele>'));
      expect(
        RegExp('<wpt ').allMatches(shared!).length,
        state.res!.cues.length,
      );
      // Cue tab renders rows.
      await tester.ensureVisible(find.textContaining('🧭 큐시트').first);
      await tester.tap(find.textContaining('🧭 큐시트').first);
      await tester.pump();
      expect(tester.takeException(), isNull);
      state.clearAll();
      await tester.pump();
      expect(state.points, isEmpty);
      expect(find.byType(Scrollable), findsWidgets);
    });
  }
}
