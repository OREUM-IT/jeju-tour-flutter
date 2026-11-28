import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:jeju_tour_flutter/features/hike/entry.dart';
import 'package:jeju_tour_flutter/features/hike/plan/hike_card.dart';
import 'package:jeju_tour_flutter/features/hike/plan/timeline.dart';
import 'package:jeju_tour_flutter/features/hike/records/cert_picker.dart';
import 'package:jeju_tour_flutter/features/hike/records/hike_record_panel.dart';
import 'package:jeju_tour_flutter/features/hike/records/records_store.dart';

import 'hike_harness.dart';

const noStage = '도전할 챌린지 단계를 하나 이상 고르세요. ("5단계 모두" 버튼도 있어요)';

void main() {
  late List<String> opened;
  setUp(() {
    opened = [];
    setUpHikeSeams(opened: opened);
  });

  /// /api/plan answers the fixture; later calls get a new planId.
  Handler planApi(Map<String, dynamic> plan, {Handler? more}) {
    var calls = 0;
    return (r) async {
      final m = await more?.call(r);
      if (m != null) return m;
      if (r.url.path == '/api/plan') {
        calls += 1;
        return okJson({
          ...plan,
          'planId': calls == 1 ? plan['planId'] : '${plan['planId']}-$calls',
        });
      }
      return null;
    };
  }

  Future<void> generateFixture(WidgetTester tester) async {
    await scrollTo(tester, find.text('일정 조회'));
    await tester.tap(find.text('일정 조회'));
    await settle(tester);
    expect(find.text('ITINERARY'), findsOneWidget);
  }

  for (final width in [360.0, 1280.0]) {
    testWidgets('empty planner at $width: hub, form, challenge guard', (
      tester,
    ) async {
      final h = await pumpHike(tester, width: width);
      expect(find.byType(HikeHubEntry), findsOneWidget);
      expect(find.text('테마로 돌아가기'), findsOneWidget);
      expect(find.text('한라산'), findsWidgets);
      expect(find.text('테마 · 등반·챌린지'), findsOneWidget);
      // Short tab names below 640, long names from 640.
      expect(find.text(width >= 640 ? '등반 플래너' : '플래너'), findsWidgets);
      expect(find.text(width >= 640 ? '0 to 1947 챌린지' : '챌린지'), findsWidgets);
      expect(find.text('일정 입력'), findsOneWidget);
      expect(find.text('일정 조회'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 챌린지 참여 without a stage: the exact Korean error, no request.
      await tester.tap(find.text('0 to 1947 챌린지 참여').first);
      await settle(tester);
      expect(find.text('도전할 챌린지 단계'), findsNothing); // RichText
      expect(find.text('5단계 모두'), findsOneWidget);
      await scrollTo(tester, find.text('일정 조회'));
      await tester.tap(find.text('일정 조회'));
      await settle(tester);
      expect(find.text(noStage), findsOneWidget);
      expect(h.seen.to('/plan'), isEmpty);
      expect(tester.takeException(), isNull);

      // Trail list (자동 · 성판악 · 관음사 · 종주 · 어리목 · 영실 · 돈내코).
      await scrollTo(tester, find.text('자동'));
      await tester.tap(find.text('자동'));
      await settle(tester);
      for (final name in ['성판악', '관음사', '종주', '어리목', '영실', '돈내코']) {
        expect(find.text(name), findsWidgets);
      }
      await tester.tap(find.text('관음사').last);
      await settle(tester);
      expect(tester.takeException(), isNull);
      await unpumpHike(tester);
    });
  }

  testWidgets('challenge request: stages sent; hike request: stages []', (
    tester,
  ) async {
    final plan = loadPlanFixture().json;
    final h = await pumpHike(tester, width: 1280, api: planApi(plan));
    await tester.tap(find.text('0 to 1947 챌린지 참여').first);
    await settle(tester);
    await tester.tap(find.text('5단계 모두'));
    await settle(tester);
    await tester.tap(find.text('한라산 등반 일정만').first);
    await settle(tester);
    await generateFixture(tester);
    final body = h.seen.bodyOf(h.seen.to('/plan').single);
    expect(body['stages'], <String>[]);
    expect(body['nights'], '3');
    expect(body['guests'], '2');
    expect(body['startDate'], '2026-11-27');
    expect(body.containsKey('mode'), isFalse);
    expect(body.keys.toSet(), {
      'nights',
      'hub',
      'startDate',
      'arrivalTime',
      'departTime',
      'pace',
      'trailPref',
      'weatherMode',
      'autoSwap',
      'hoursMode',
      'transport',
      'foods',
      'places',
      'stages',
      'guests',
      'stays',
    });

    // Back to the form, challenge mode keeps the 5 stages.
    await tester.ensureVisible(find.text('일정 조회 화면'));
    await settle(tester);
    await tester.tap(find.text('일정 조회 화면'));
    await settle(tester);
    await tester.ensureVisible(find.text('0 to 1947 챌린지 참여').first);
    await settle(tester);
    await tester.tap(find.text('0 to 1947 챌린지 참여').first);
    await settle(tester);
    await generateFixture(tester);
    final second = h.seen.bodyOf(h.seen.to('/plan').last);
    expect(second['stages'], ['zero', 'p600', 'p1100', 'p1700', 'p1947']);
    await unpumpHike(tester);
  });

  for (final width in [360.0, 1280.0]) {
    testWidgets('fixture plan renders every day and the hike card at $width', (
      tester,
    ) async {
      final plan = loadPlanFixture().json;
      await pumpHike(tester, width: width, api: planApi(plan));
      await generateFixture(tester);
      expect(tester.takeException(), isNull);
      // Stats: 산행 2일차 · 가상 weather · 2/5 stages.
      expect(find.text('2일차'), findsWidgets);
      expect(find.text('가상'), findsOneWidget);
      expect(find.text('2/5단계'), findsWidgets);
      expect(find.text('일정 저장'), findsOneWidget);
      expect(find.byKey(const ValueKey('route-map')), findsOneWidget);

      final days = (plan['days'] as List).length;
      for (var d = 1; d <= days; d++) {
        await scrollTo(tester, find.text('지도').first);
        await tester.tap(find.text('$d일차').last);
        await settle(tester);
        expect(find.byType(DayTimeline), findsOneWidget);
        final ex = tester.takeException();
        expect(ex, isNull, reason: "day $d");
        final steps = ((plan['days'] as List)[d - 1] as Map)['steps'] as List;
        expect(find.byType(StepItem), findsNWidgets(steps.length));
      }

      // Day 2 — the hike card with field data.
      await scrollTo(tester, find.text('지도').first);
      await tester.tap(find.text('2일차').last);
      await settle(tester);
      expect(find.byType(HikeCard), findsOneWidget);
      await scrollTo(tester, find.text('현장 확인'));
      expect(
        find.textContaining('예약 현황을 확인하지 못했습니다', findRichText: true),
        findsOneWidget,
      );
      expect(find.textContaining('281번'), findsOneWidget);
      expect(find.textContaining('제주 버스정보시스템 노선별 시간표'), findsOneWidget);
      await scrollTo(tester, find.text('구간 통과 시각 (공식 안내시간을 고도·경사로 배분)'));
      await scrollTo(tester, find.textContaining('Copernicus DEM'));
      // 탐방예약 panel (성판악 2026-11-26 = today in KST): the QR link shows
      // even when signed out.
      await scrollTo(tester, find.byKey(const ValueKey('hike-record')));
      expect(find.byKey(const ValueKey('qr-link')), findsOneWidget);
      expect(find.byKey(const ValueKey('cert-guide')), findsOneWidget);
      await scrollTo(tester, find.byKey(const ValueKey('qr-link')));
      await tester.tap(find.byKey(const ValueKey('qr-link')));
      expect(
        opened,
        contains('https://visithalla.jeju.go.kr/mypage/reservationList.do'),
      );
      // 루트 · 지형 tables.
      await scrollTo(tester, find.text('루트 · 지형'));
      await tester.tap(find.text('루트 · 지형'));
      await settle(tester);
      expect(find.text('완봉 루트 비교 (페이스·날씨 보정, 정상 휴식 30분 포함)'), findsOneWidget);
      expect(find.textContaining('탐방로 지형 (Copernicus 30m)'), findsWidgets);
      expect(tester.takeException(), isNull);

      // A 1일차 bus leg opens the bus guide (POST /api/transit/gpt).
      await unpumpHike(tester);
    });
  }

  testWidgets('a day before the hike date shows the reserve link, no QR', (
    tester,
  ) async {
    hikeClock = () => DateTime.utc(2026, 11, 20);
    final plan = loadPlanFixture().json;
    await pumpHike(tester, width: 1280, api: planApi(plan));
    await generateFixture(tester);
    await tester.tap(find.text('2일차').last);
    await settle(tester);
    await scrollTo(tester, find.byKey(const ValueKey('hike-record')));
    expect(find.byKey(const ValueKey('qr-link')), findsNothing);
    expect(find.text('성판악 예약하기 ↗'), findsOneWidget);
    await unpumpHike(tester);
  });

  testWidgets('bus guide posts the leg to /api/transit/gpt', (tester) async {
    final plan = loadPlanFixture().json;
    final h = await pumpHike(
      tester,
      width: 1280,
      api: planApi(
        plan,
        more: (r) => r.url.path == '/api/transit/gpt'
            ? okJson({
                'found': true,
                'walkOnly': false,
                'routes': [
                  {
                    'busNo': '202',
                    'type': '간선',
                    'boardStop': '제주국제공항',
                    'alightStop': '한림환승정류장',
                    'boardStopPos': {'lat': 33.5, 'lon': 126.49},
                    'walkToStopMin': 2,
                    'rideMin': 50,
                    'transfer': null,
                    'headwayMin': 20,
                    'firstBus': '05:50',
                    'lastBus': '22:00',
                    'basis': null,
                    'nextDepartures': ['10:40', '11:00'],
                  },
                ],
                'sources': <String>[],
                'dayType': '평일',
              })
            : r.url.path == '/api/transit/arrivals'
            ? okJson({
                'found': true,
                'stop': {
                  'nodeId': '1',
                  'name': '제주국제공항',
                  'distanceM': 20,
                  'matchedByName': true,
                },
                'arrivals': [
                  {
                    'busNo': '202',
                    'routeType': null,
                    'stopsAway': 3,
                    'minutes': 7,
                    'seconds': 420,
                    'vehicleType': null,
                  },
                ],
                'checkedAt': '10:20',
              })
            : null,
      ),
    );
    await generateFixture(tester);
    await tester.tap(find.text('1일차').last);
    await settle(tester);
    await scrollTo(tester, find.text('🚌 버스 언제 와요?').first);
    await tester.tap(find.text('🚌 버스 언제 와요?').first);
    await settle(tester);
    final req = h.seen.bodyOf(h.seen.to('/transit/gpt').single);
    expect((req['from'] as Map)['name'], isNotEmpty);
    expect(req['date'], '2026-11-25');
    expect(req['departTime'], matches(RegExp(r'^\d\d:\d\d$')));
    expect(
      find.textContaining('10:40 · 11:00', findRichText: true),
      findsOneWidget,
    );
    await scrollTo(tester, find.textContaining('실시간 도착 보기').first);
    await tester.tap(find.textContaining('실시간 도착 보기').first);
    await settle(tester);
    final arr = h.seen.bodyOf(h.seen.to('/transit/arrivals').single);
    expect(arr['busNos'], ['202']);
    expect(find.textContaining('7분 후', findRichText: true), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unpumpHike(tester);
  });

  testWidgets('AI explain: locale sent, 404 regenerate copy, stale answer '
      'ignored', (tester) async {
    final plan = loadPlanFixture().json;
    final gates = <Completer<http.Response>>[];
    final h = await pumpHike(
      tester,
      width: 1280,
      api: planApi(
        plan,
        more: (r) {
          if (r.url.path != '/api/plan/explain') return null;
          final c = Completer<http.Response>();
          gates.add(c);
          return c.future;
        },
      ),
    );
    await generateFixture(tester);
    await scrollTo(tester, find.text('설계 근거'));
    await tester.tap(find.text('설계 근거'));
    await settle(tester);
    await tester.tap(find.text('보기'));
    await tester.pump();
    final first = h.seen.bodyOf(h.seen.to('/plan/explain').single);
    expect(first, {'planId': 'fixture-plan', 'locale': 'ko'});
    expect(find.text('작성 중…'), findsOneWidget);
    gates.single.complete(failJson(404, '일정을 찾을 수 없습니다. 일정을 다시 생성해 주세요'));
    await settle(tester);
    expect(find.text('일정을 찾을 수 없습니다. 일정을 다시 생성해 주세요'), findsOneWidget);

    // Ask again; while it is pending the plan is regenerated (new planId) —
    // the late answer for the old plan is dropped.
    await tester.tap(find.text('보기'));
    await tester.pump();
    expect(gates, hasLength(2));
    // (No pumpAndSettle while the spinner of the pending answer turns.)
    await tester.ensureVisible(find.text('일정 조회'));
    await tester.pump();
    await tester.tap(find.text('일정 조회'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(h.seen.to('/plan'), hasLength(2));
    gates[1].complete(
      okJson({
        'overview': '늦게 온 옛 설명',
        'days': [
          {'day': 1, 'why': 'x'},
        ],
        'model': 'm',
        'generatedAt': 'g',
      }),
    );
    await settle(tester);
    expect(find.text('늦게 온 옛 설명'), findsNothing);
    expect(find.text('보기'), findsOneWidget);
    await unpumpHike(tester);
  });

  testWidgets('save signed out alerts the sign-in copy without a request', (
    tester,
  ) async {
    final plan = loadPlanFixture().json;
    final h = await pumpHike(tester, width: 360, api: planApi(plan));
    await generateFixture(tester);
    await tester.ensureVisible(find.text('일정 저장'));
    await settle(tester);
    await tester.tap(find.text('일정 저장'));
    await settle(tester);
    expect(find.text('이름'), findsOneWidget);
    await tester.tap(find.text('저장').last);
    await settle(tester);
    expect(find.text('로그인 후 이용해 주세요.'), findsOneWidget);
    expect(h.seen.to('/products').where((r) => r.method == 'POST'), isEmpty);
    await tester.tap(find.text('확인'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    await unpumpHike(tester);
  });

  testWidgets('save signed in POSTs the plan and refreshes the saved list; '
      'the hike card marks a reservation (PUT create:true)', (tester) async {
    final plan = loadPlanFixture().json;
    final auth = fakeGoTrue();
    await tester.runAsync(() => signIn(auth, 'm1'));
    final h = await pumpHike(
      tester,
      width: 1280,
      auth: auth,
      api: planApi(plan),
      records: (r) => r.method == 'PUT'
          ? okJson({
              'id': '2026-11-26-sp',
              'hikeDate': '2026-11-26',
              'trail': '성판악',
              'reservationNo': '',
              'party': null,
              'certNo': '',
              'certDate': null,
              'certMime': null,
              'certSize': null,
              'certAddedAt': null,
              'updatedAt': '2026-11-26T00:00:00Z',
            })
          : null,
    );
    await generateFixture(tester);
    final getsBefore = h.seen.to('/products').where((r) => r.method == 'GET');
    final before = getsBefore.length;
    await tester.ensureVisible(find.text('일정 저장'));
    await settle(tester);
    await tester.tap(find.text('일정 저장'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, '내 한라산');
    await tester.tap(find.text('저장').last);
    await settle(tester);
    final post = h.seen.to('/products').where((r) => r.method == 'POST').single;
    final body = h.seen.bodyOf(post);
    expect(body['title'], '내 한라산');
    expect((body['plan'] as Map)['planId'], 'fixture-plan');
    expect(post.headers['Authorization'], 'Bearer token-m1');
    expect(
      h.seen.to('/products').where((r) => r.method == 'GET').length,
      greaterThan(before),
      reason: 'saved count refreshed',
    );
    expect(find.text('이름'), findsNothing, reason: 'modal closed');

    // 탐방예약 panel: mark booked.
    await tester.tap(find.text('2일차').last);
    await settle(tester);
    await scrollTo(tester, find.text('예약 완료로 표시'));
    expect(tester.takeException(), isNull, reason: 'form');
    await tester.tap(find.text('예약 완료로 표시'));
    await settle(tester);
    final put = h.records.requests.where((r) => r.method == 'PUT').single;
    expect(put.url.path, '/api/member/hike-records/2026-11-26-sp');
    expect(jsonDecode(put.body), containsPair('create', true));
    expect(find.text('예약 완료'), findsOneWidget);
    expect(find.text('예약번호 미입력'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unpumpHike(tester);
  });

  testWidgets('records section (내 여행) lists records at 360 and 1280', (
    tester,
  ) async {
    for (final width in [360.0, 1280.0]) {
      final auth = fakeGoTrue();
      await tester.runAsync(() => signIn(auth, 'm1'));
      final seen = await pumpSection(
        tester,
        width: width,
        auth: auth,
        child: const HikeRecordsSectionEntry(),
        records: (r) => okJson([
          {
            'id': '2026-11-20-gs',
            'hikeDate': '2026-11-20',
            'trail': '관음사',
            'reservationNo': 'R_2611AB',
            'party': 2,
            'certNo': '',
            'certDate': '2026-11-20',
            'certMime': 'application/pdf',
            'certSize': 120000,
            'certAddedAt': null,
            'updatedAt': '2026-11-21T00:00:00Z',
          },
        ]),
      );
      expect(seen.requests.single.method, 'GET');
      expect(find.text('한라산 탐방 기록'), findsOneWidget);
      expect(find.text('1개'), findsOneWidget);
      expect(find.textContaining('예약번호 R_2611AB'), findsOneWidget);
      expect(find.byKey(const ValueKey('cert-record')), findsOneWidget);
      expect(find.byType(HikeRecordPanel), findsOneWidget);
      // A past hike: no reserve link, no QR.
      expect(find.byKey(const ValueKey('qr-link')), findsNothing);
      expect(find.textContaining('예약하기'), findsNothing);
      expect(tester.takeException(), isNull);
      await unpumpHike(tester);
    }
  });

  testWidgets('records section signed out shows only the section', (
    tester,
  ) async {
    final seen = await pumpSection(
      tester,
      width: 360,
      child: const HikeRecordsSectionEntry(),
    );
    expect(seen.requests, isEmpty);
    expect(find.text('한라산 탐방 기록'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unpumpHike(tester);
  });

  testWidgets('certificate upload over 4 MB is blocked on the device', (
    tester,
  ) async {
    final auth = fakeGoTrue();
    await tester.runAsync(() => signIn(auth, 'm1'));
    pickCertificateFile = () async => (
      size: 4 * 1024 * 1024 + 10,
      read: () async => throw StateError('must not read'),
    );
    final seen = await pumpSection(
      tester,
      width: 360,
      auth: auth,
      child: const HikeRecordsSectionEntry(),
      records: (r) => okJson([
        {
          'id': '2026-11-20-sp',
          'hikeDate': '2026-11-20',
          'trail': '성판악',
          'reservationNo': '',
          'party': null,
          'certNo': '',
          'certDate': null,
          'certMime': null,
          'certSize': null,
          'certAddedAt': null,
          'updatedAt': '2026-11-21T00:00:00Z',
        },
      ]),
    );
    await tester.ensureVisible(find.text('인증서 파일 올리기'));
    await tester.tap(find.text('인증서 파일 올리기'));
    await settle(tester);
    expect(find.text('4MB 이하 파일만 올릴 수 있어요.'), findsOneWidget);
    expect(seen.requests.where((r) => r.method == 'POST'), isEmpty);
    await unpumpHike(tester);
  });
}
