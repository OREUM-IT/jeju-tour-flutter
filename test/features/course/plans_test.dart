import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/auth/account_return.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/features/course/engine/assistant.dart';
import 'package:jeju_tour_flutter/features/course/engine/live_transport.dart';
import 'package:jeju_tour_flutter/features/course/engine/plans.dart';
import 'package:jeju_tour_flutter/features/course/engine/transport_selection.dart';
import 'package:jeju_tour_flutter/models/transport.dart';
import 'package:jeju_tour_flutter/stores/course_draft_store.dart';
import 'package:jeju_tour_flutter/stores/hub_places_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeSession extends ChangeNotifier implements MemberSession {
  FakeSession(this._user);
  String? _user;
  @override
  String? get userId => _user;
  @override
  bool get loading => false;
  set user(String? v) {
    _user = v;
    notifyListeners();
  }

  @override
  Future<Map<String, String>> headers(String owner) async {
    if (_user != owner) throw StateError(ApiClient.signInMessage);
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer t-$owner',
    };
  }
}

http.Response ok(Object? data) => http.Response(
  jsonEncode({'success': true, 'data': data}),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  late HubPlacesStore hub;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    hub = HubPlacesStore(await SharedPreferences.getInstance());
  });

  test('signed-in save PUTs a UUID plan with the member token', () async {
    final requests = <http.Request>[];
    final api = ApiClient(
      client: MockClient((r) async {
        requests.add(r);
        return r.method == 'GET' ? ok([]) : ok({'ok': true});
      }),
    );
    final session = FakeSession('u1');
    final plans = SavedPlans(
      api: api,
      session: session,
      hubPlaces: hub,
      clock: () => 1000,
    );
    await plans.refresh();
    final d = CourseDraft.empty.copyWith(
      placeIds: ['a', 'b'],
      startDate: '2026-12-01',
      endDate: '2026-12-02',
    );
    final plan = await plans.save(d, '  우리 여행 ');
    expect(
      RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      ).hasMatch(plan.id),
      isTrue,
    );
    final put = requests.lastWhere((r) => r.method == 'PUT');
    expect(put.url.path, '/api/course/plans/${plan.id}');
    expect(put.headers['Authorization'], 'Bearer t-u1');
    final body = jsonDecode(put.body) as Map<String, dynamic>;
    expect(body['name'], '우리 여행');
    expect(body['cloud'], true);
    expect(body['migrate'], false);
    expect(body['places'], isEmpty);
    expect((body['draft'] as Map)['placeIds'], ['a', 'b']);
    expect((body['draft'] as Map)['planId'], isNull);
    expect(plans.plans.single.id, plan.id);

    await plans.overwrite(plan.id, d.copyWith(placeIds: ['a']));
    expect(plans.plans.single.draft.placeIds, ['a']);
    expect(plans.plans.single.name, '우리 여행');

    await plans.remove(plan.id);
    expect(requests.last.method, 'DELETE');
    expect(plans.plans, isEmpty);
    plans.dispose();
  });

  test('signed out: no plans and a save is refused', () async {
    final api = ApiClient(client: MockClient((r) async => ok([])));
    final plans = SavedPlans(
      api: api,
      session: FakeSession(null),
      hubPlaces: hub,
    );
    await plans.refresh();
    expect(plans.signedIn, isFalse);
    expect(plans.plans, isEmpty);
    await expectLater(
      plans.save(CourseDraft.empty, 'x'),
      throwsA(isA<StateError>()),
    );
    plans.dispose();
  });

  test('writes are serialized; an account switch drops the old list', () async {
    final gate = Completer<void>();
    final order = <String>[];
    final api = ApiClient(
      client: MockClient((r) async {
        if (r.method == 'GET') {
          order.add('get');
          return ok([
            {
              'id': 'p1',
              'name': '옛 플랜',
              'savedAt': 1,
              'draft': {
                'placeIds': ['x'],
              },
            },
          ]);
        }
        order.add('put-start');
        await gate.future;
        order.add('put-end');
        return ok({});
      }),
    );
    final session = FakeSession('u1');
    final plans = SavedPlans(api: api, session: session, hubPlaces: hub);
    await plans.refresh();
    expect(plans.plans.single.name, '옛 플랜');
    expect(plans.plans.single.cloud, isTrue);
    final saving = plans.save(CourseDraft.empty, 'n');
    final refreshing = plans.refresh();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(order.last, 'put-start');
    gate.complete();
    await saving;
    await refreshing;
    expect(order.sublist(order.length - 3), ['put-start', 'put-end', 'get']);
    session.user = 'u2';
    expect(plans.plans, isEmpty);
    plans.dispose();
  });

  test(
    'an account switch from a member resets the draft to EMPTY_DRAFT',
    () async {
      // auth_providers.dart wires AuthController.onUserChanged to this call
      // when the previous user is non-null (store.ts subscribeAuth).
      final store = CourseDraftStore(await SharedPreferences.getInstance());
      store.write(
        CourseDraft.empty.copyWith(
          placeIds: ['a'],
          name: 'x',
          startDate: '2026-12-01',
        ),
      );
      store.resetForAccountChange();
      expect(store.draft.toJson(), CourseDraft.empty.toJson());
    },
  );

  test('signed-out save target is course-save', () {
    expect(AccountReturn.courseSave.id, 'course-save');
  });

  group('transport lookups', () {
    const today = '2026-11-27';
    test('live for D−3..D+6, else the regular schedule', () {
      for (final (date, kind) in [
        ('2026-11-24', AirLookup.live),
        ('2026-12-03', AirLookup.live),
        ('2026-12-04', AirLookup.plan),
        ('2026-11-23', AirLookup.plan),
      ]) {
        final c = LookupContext(
          CourseDraft.empty.copyWith(startDate: date),
          TransportDirection.inbound,
          today,
        );
        expect(c.airKind(null), kind, reason: date);
        expect(
          c.path(),
          kind == AirLookup.live
              ? '/course/transport/flights?date=$date&direction=in&airport=GMP'
              : '/course/transport/schedule?date=$date&direction=in&airport=GMP',
        );
      }
    });

    test('ferry paths', () {
      final ship = CourseDraft.empty.copyWith(
        wide: WideMode.ship,
        origin: 'wando',
      );
      final c = LookupContext(ship, TransportDirection.outbound, today);
      expect(
        c.path(ship: '실버클라우드'),
        '/course/transport/ferries?date=$today&vessel=${Uri.encodeQueryComponent('실버클라우드')}',
      );
      expect(
        c.path(kind: FerryKind.forecast),
        '/course/transport/ferry-forecast?date=$today',
      );
    });

    test(
      'applying an inbound flight sets depTime = arrival − dur − behindKst',
      () {
        final data = TransportResult.flights({
          'status': 'ok',
          'date': '2026-11-28',
          'checkedAt': '2026-11-27T01:00:00Z',
          'source': 'x',
          'sourceUrl': 'https://example.org',
          'items': [
            {
              'id': '1',
              'flight': 'KE1201',
              'scheduled': '10:30',
              'estimated': '10:45',
            },
            {'id': '2', 'flight': 'MU5027', 'scheduled': '13:00'},
          ],
        });
        final d = CourseDraft.empty.copyWith(startDate: '2026-11-28');
        final c = LookupContext(d, TransportDirection.inbound, today);
        final next = c.apply(data, data.items.first)!;
        expect(next.depTime, '09:40'); // 10:45 − 65
        expect(next.inboundTransport!.time, '10:45');
        expect(next.inboundTransport!.name, 'KE1201');
        expect(
          appliedTransport(next, TransportDirection.inbound, today),
          isNotNull,
        );
        final intl = LookupContext(
          d.copyWith(origin: 'PVG'),
          TransportDirection.inbound,
          today,
        ).apply(data, data.items[1])!;
        expect(intl.depTime, '10:30'); // 13:00 − 90 − 60
        // A stale result cannot be applied.
        final stale = TransportResult.flights({...data.raw, 'stale': true});
        expect(c.apply(stale, stale.items.first), isNull);
      },
    );

    test('ferry apply needs the chosen mainland port', () {
      final data = TransportResult.ferries({
        'status': 'ok',
        'checkedAt': '2026-11-27T01:00:00Z',
        'items': [
          {
            'id': '1',
            'vessel': '실버클라우드',
            'from': '완도',
            'to': '제주',
            'time': '02:30',
          },
          {
            'id': '2',
            'vessel': '퀸제누비아2',
            'from': '목포',
            'to': '제주',
            'time': '01:00',
          },
        ],
      });
      final d = CourseDraft.empty.copyWith(
        wide: WideMode.ship,
        origin: 'wando',
      );
      final c = LookupContext(d, TransportDirection.inbound, today);
      expect(c.canApply(data, data.items[0]), isTrue);
      expect(c.canApply(data, data.items[1]), isFalse);
      expect(
        c.canApply(data, data.items[0], kind: FerryKind.forecast),
        isFalse,
      );
      final next = c.apply(data, data.items[0])!;
      expect(next.depTime, '02:30');
      expect(next.startDate, today);
    });
  });

  group('assistant', () {
    test('replace confirms on a non-empty course, then sets dates', () {
      const a = AssistantAction(AssistantActionType.replace, [
        'x',
        'y',
        'x',
      ], startDate: '2026-12-05');
      expect(assistantNeedsConfirm(CourseDraft.empty, a), isFalse);
      final d = CourseDraft.empty.copyWith(
        placeIds: ['a'],
        stayOv: const {'a': 30},
        planId: 'p',
      );
      expect(assistantNeedsConfirm(d, a), isTrue);
      final next = applyAssistantAction(d, a);
      expect(next.placeIds, ['x', 'y']);
      expect(next.stayOv, isEmpty);
      expect(next.planId, isNull);
      expect(next.startDate, '2026-12-05');
      expect(next.endDate, '2026-12-05');
    });

    test('add and remove', () {
      final d = CourseDraft.empty.copyWith(
        placeIds: ['a', 'b'],
        stayOv: const {'b': 30},
      );
      expect(
        applyAssistantAction(
          d,
          const AssistantAction(AssistantActionType.add, ['b', 'c']),
        ).placeIds,
        ['a', 'b', 'c'],
      );
      final r = applyAssistantAction(
        d,
        const AssistantAction(AssistantActionType.remove, ['b']),
      );
      expect(r.placeIds, ['a']);
      expect(r.stayOv, isEmpty);
    });

    test('reply parsing', () {
      final r = AssistantReply.fromJson({
        'reply': '추천해요',
        'action': {
          'type': 'add',
          'placeIds': ['a'],
        },
        'places': [
          {'id': 'a', 'name': 'A', 'reason': '가까워요'},
        ],
        'engine': 'gemini',
        'fallback': 'limit',
      });
      expect(r.action.type, AssistantActionType.add);
      expect(r.places.single.reason, '가까워요');
      expect(assistantFallbackText[r.fallback], isNotNull);
    });
  });
}
