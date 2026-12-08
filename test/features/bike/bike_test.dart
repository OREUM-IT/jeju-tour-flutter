import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/intents.dart';
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:jeju_tour_flutter/features/bike/bike_hub.dart';
import 'package:jeju_tour_flutter/features/bike/bike_logic.dart';
import 'package:jeju_tour_flutter/features/challenge/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../challenge/harness.dart';

final _bike = BikeMeta(
  Map<String, dynamic>.from(fixtureData('bike/fixtures/bike.json') as Map),
);

LocalStamp _s(
  int id,
  String center,
  String at,
  CertStatus st, {
  String nick = '라이더',
  String? photo,
}) => LocalStamp(
  id: id,
  certNo: 'B-$id',
  nickname: nick,
  centerId: center,
  centerName: center,
  submittedAt: at,
  status: st,
  demo: st == CertStatus.demo,
  photoUrl: photo,
);

class _Intents implements AppIntents {
  final calls = <String>[];
  List<String>? loaded;
  @override
  void loadCourse(List<String> ids, [Object? patch]) {
    loaded = ids;
    calls.add('loadCourse');
  }

  @override
  void goHike([HikeTab? tab]) => calls.add('goHike:${tab?.name}');
  @override
  void go(AppView view) => calls.add('go:${view.name}');
  @override
  void goHome() => calls.add('goHome');
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  group('splitDays (web vectors)', () {
    List<num> kms(int days) => splitDays(_bike, days).map((l) => l.km).toList();
    test('1박2일 121/113', () => expect(kms(2), [121, 113]));
    test('2박3일 77/72/85', () => expect(kms(3), [77, 72, 85]));
    test('3박4일 42/65/64/63', () => expect(kms(4), [42, 65, 64, 63]));
    test('당일 → none; legs start/end at centers and loop back', () {
      expect(splitDays(_bike, 1), isEmpty);
      final legs = splitDays(_bike, 3);
      expect(legs.first.from.id, 'bk01');
      expect(legs.last.to.id, 'bk01');
      expect(legs.first.centerIds.first, 'bk01');
      expect(legs.map((l) => l.sections.length).reduce((a, b) => a + b), 10);
    });
  });

  test('rideMin · placeId · daysBetween · nearestCenter', () {
    expect(rideMin(234), 936);
    expect(placeId('bk03'), 'bike-bk03');
    expect(daysBetween('2026-11-01 09:00', '2026-11-03 18:00'), 3);
    expect(daysBetween('2026-11-01', '2026-11-01'), 1);
    final c = centersInOrder(_bike).first;
    expect(nearestCenter(_bike.centers, c.lat, c.lon)!.center.id, c.id);
  });

  group('stamp passport', () {
    test(
      'mergeStamps: server precedence, other names dropped, newest first',
      () {
        final local = [
          _s(1, 'bk01', '2026-11-01 09:00', CertStatus.review),
          _s(2, 'bk02', '2026-11-01 11:00', CertStatus.verified),
          _s(3, 'bk03', '2026-11-01 12:00', CertStatus.verified, nick: '다른사람'),
        ];
        final server = [
          _s(
            1,
            'bk01',
            '2026-11-01 09:00',
            CertStatus.verified,
            photo: '/api/bike/stamps/1/photo',
          ),
        ];
        final m = mergeStamps(server, local, '라이더');
        expect(m.map((s) => s.id).toList(), [2, 1]);
        expect(m.last.status, CertStatus.verified);
        expect(m.last.photoUrl, '/api/bike/stamps/1/photo');
      },
    );

    test(
      'mirrorStamps: slim copies, rejected skipped, ≤300, unchanged → same list',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        var mirror = <LocalStamp>[];
        mirror = mirrorStamps(mirror, [
          _s(1, 'bk01', '2026-11-01 09:00', CertStatus.verified, photo: '/x'),
          _s(2, 'bk02', '2026-11-01 10:00', CertStatus.rejected),
        ], prefs);
        expect(mirror.length, 1);
        expect(mirror.first.photoUrl, isNull);
        final again = mirrorStamps(mirror, [
          _s(1, 'bk01', '2026-11-01 09:00', CertStatus.verified),
        ], prefs);
        expect(identical(again, mirror), isTrue);
        final big = [
          for (var i = 0; i < 350; i++)
            _s(
              i + 10,
              'bk01',
              '2026-10-${(i % 28 + 1).toString().padLeft(2, '0')} 09:00',
              CertStatus.demo,
            ),
        ];
        mirror = mirrorStamps(mirror, big, prefs);
        expect(mirror.length, 300);
        final stored = jsonDecode(prefs.getString('bike-stamps')!) as List;
        expect(stored.length, 300);
        expect(loadLocalStamps(prefs).length, 300);
        expect((stored.first as Map).containsKey('photoUrl'), isFalse);
      },
    );

    test(
      'bestByCenter prefers verified > demo > review > rejected, then earlier',
      () {
        final b = bestByCenter([
          _s(1, 'bk01', '2026-11-02', CertStatus.review),
          _s(2, 'bk01', '2026-11-03', CertStatus.verified),
          _s(3, 'bk01', '2026-11-01', CertStatus.verified),
          _s(4, 'bk02', '2026-11-01', CertStatus.demo),
        ]);
        expect(b['bk01']!.id, 3);
        expect(collected(b['bk02']!.status), isTrue);
      },
    );
  });

  for (final width in [360.0, 1280.0]) {
    testWidgets(
      'bike hub at $width: four tabs, 10 sections, passport merges server + mirror',
      (tester) async {
        final intents = _Intents();
        final mirror = [
          _s(5, 'bk03', '2026-11-02 10:00', CertStatus.verified).toJson(),
        ];
        tester.view.physicalSize = Size(width, 900);
        final log = await pumpFeatureWith(
          tester,
          const BikeHub(back: BackTarget.theme),
          width: width,
          prefs: {'peak-nick': '라이더', 'bike-stamps': jsonEncode(mirror)},
          overrides: [appIntentsProvider.overrideWithValue(intents)],
          // A signed-in member.
          bearer: () async => 'member-token',
          route: (m, p, q, b) => switch (p) {
            '/bike' => (200, ok(_bike.raw)),
            '/bike/stamps' when m == 'GET' => (
              200,
              ok([
                {
                  ..._s(
                    1,
                    'bk01',
                    '2026-11-01 09:00',
                    CertStatus.verified,
                  ).toJson(),
                  'photoUrl': '/api/bike/stamps/1/photo',
                  'checks': [],
                  'distance_m': 12,
                },
              ]),
            ),
            '/bike/hall' => (200, ok(<Object?>[])),
            '/bike/stamps' => (
              201,
              ok({
                ..._s(
                  9,
                  (b as Map)['centerId'] as String,
                  '2026-11-27 10:00',
                  CertStatus.demo,
                ).toJson(),
                'distance_m': 8,
                'checks': [
                  {
                    'key': 'gps',
                    'label': 'GPS 위치',
                    'result': 'pass',
                    'detail': '반경 안',
                  },
                ],
              }),
            ),
            _ => (404, failEnv('없음')),
          },
        );
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.text('제주환상자전거길'), findsWidgets);
        expect(
          find.text('공식 234km · 인증센터 10곳 · 10구간 · 편의시설 81곳'),
          findsOneWidget,
        );
        for (final t in ['지도', '구간', '인증', '정보']) {
          expect(find.text(t), findsWidgets);
        }
        // 구간
        await tester.tap(find.text('구간').first);
        await settle(tester);
        expect(
          find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey &&
                '${(w.key as ValueKey).value}'.startsWith('bike-section-'),
          ),
          findsNWidgets(10),
        );
        await tester.ensureVisible(find.text('2박3일'));
        await tester.pump();
        await tester.tap(find.text('2박3일'));
        await tester.pump();
        expect(find.text('공식 77km'), findsOneWidget);
        expect(find.text('공식 72km'), findsOneWidget);
        expect(find.text('공식 85km'), findsOneWidget);
        await tester.ensureVisible(find.text('이 일정 코스빌더에 넣기'));
        await tester.pump();
        await tester.tap(find.text('이 일정 코스빌더에 넣기'));
        expect(intents.loaded, [
          for (var i = 1; i <= 10; i++)
            'bike-bk${i.toString().padLeft(2, '0')}',
        ]);
        expect(tester.takeException(), isNull);
        // 인증 — passport: bk01 from server, bk03 from the mirror.
        await tester.ensureVisible(find.text('인증').first);
        await tester.pump();
        await tester.tap(find.text('인증').first);
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 500));
        await settle(tester);
        expect(
          find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey &&
                '${(w.key as ValueKey).value}'.startsWith('passport-'),
          ),
          findsNWidgets(10),
        );
        expect(find.text('2 / 10'), findsOneWidget);
        expect(find.textContaining('이 스탬프는 앱 안의 기록입니다.'), findsOneWidget);
        expect(tester.takeException(), isNull);
        // A demo stamp.
        await tester.ensureVisible(find.text('집에서 시험하기 (가상 위치)'));
        await tester.pump();
        await tester.tap(find.text('집에서 시험하기 (가상 위치)'));
        await tester.pump();
        await tester.ensureVisible(find.text('가상 위치'));
        await tester.pump();
        await tester.tap(find.text('가상 위치'));
        await tester.pump();
        await tester.ensureVisible(find.text('닉네임·위치·사진을 오름잇 인증 서버에 전송합니다.'));
        await tester.pump();
        await tester.tap(find.text('닉네임·위치·사진을 오름잇 인증 서버에 전송합니다.'));
        await tester.pump();
        await tester.ensureVisible(find.text('스탬프 찍기').last);
        await tester.pump();
        await tester.tap(find.text('스탬프 찍기').last);
        await settle(tester);
        expect(find.text('스탬프 결과'), findsOneWidget);
        expect(find.text('3 / 10'), findsOneWidget);
        // BikeHub.tsx posts the stamp with a plain fetch: the author is the
        // owner cookie, never the member token (which the client does hold).
        final stamp = log.singleWhere((s) => s.method == 'POST');
        expect(stamp.url.path, '/api/bike/stamps');
        expect(stamp.authorization, isNull);
        final api = ProviderScope.containerOf(
          tester.element(find.byType(BikeHub)),
        ).read(apiClientProvider);
        expect(await api.bearer!(), 'member-token');
        // Neither do the public reads (client/lib/api.ts publicRead).
        expect(log.where((s) => s.authorization != null), isEmpty);
        final prefs = await SharedPreferences.getInstance();
        expect((jsonDecode(prefs.getString('bike-stamps')!) as List).length, 3);
        // 정보
        await tester.ensureVisible(find.text('정보').first);
        await tester.pump();
        await tester.tap(find.text('정보').first);
        await settle(tester);
        expect(find.text('공식 제주환상종주 인증'), findsOneWidget);
        expect(tester.takeException(), isNull);
        // 지도 with the rental layer.
        await tester.ensureVisible(find.text('지도').first);
        await tester.pump();
        await tester.tap(find.text('지도').first);
        await settle(tester);
        expect(find.text('인증센터 10곳'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}

/// pumpFeature with extra provider overrides; returns the requests sent.
Future<List<Sent>> pumpFeatureWith(
  WidgetTester tester,
  Widget child, {
  required ApiRoute route,
  required List<Override> overrides,
  double width = 360,
  Map<String, Object> prefs = const {},
  BearerProvider? bearer,
}) => pumpFeature(
  tester,
  child,
  route: route,
  width: width,
  prefs: prefs,
  overrides: overrides,
  bearer: bearer,
);
