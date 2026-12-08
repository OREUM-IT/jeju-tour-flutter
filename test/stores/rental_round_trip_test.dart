// 웹에서 렌터카 업체를 골라 저장한 플랜이 앱을 거쳐도 업체를 잃지 않는다 —
// 기기 초안(oreum-course-draft)과 서버 플랜(GET · PUT /api/course/plans).
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/stores/course_draft_store.dart';
import 'package:jeju_tour_flutter/stores/hub_places_store.dart';
import 'package:jeju_tour_flutter/stores/saved_plans_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the web stores for a chosen company (RentalFinder choiceOf).
const rental = {
  'id': 'rent-0123456789ab',
  'name': '㈜한라렌트카',
  'phone': '064-123-4567',
  'lat': 33.5031,
  'lon': 126.5102,
};

/// The web's `JSON.stringify(draft)` for a plan with and without a company.
String webDraft({bool withRental = true, String? planId}) =>
    '{"placeIds":["a","b"],"name":"가을 제주","startDate":"2026-12-01",'
    '"endDate":"2026-12-02","wide":"air","origin":"GMP","originEnd":null,'
    '"depTime":"08:00","retTime":"19:00",'
    '${withRental ? '"rental":${jsonEncode(rental)},' : ''}'
    '"local":"driving","resident":null,"stayOv":{"a":90},'
    '"planId":${jsonEncode(planId)}}';

class _Session extends ChangeNotifier implements MemberSession {
  @override
  String? get userId => 'u1';
  @override
  bool get loading => false;
  @override
  Future<Map<String, String>> headers(String owner) async => {
    'Content-Type': 'application/json',
    'Authorization': 'Bearer t-$owner',
  };
}

http.Response _ok(Object? data) => http.Response(
  jsonEncode({'success': true, 'data': data}),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _serverPlan(String id, {required bool withRental}) => {
  'id': id,
  'name': '가을 제주',
  'savedAt': 1000,
  'draft': jsonDecode(webDraft(withRental: withRental)),
  'places': const <Object>[],
};

void main() {
  group('device draft (oreum-course-draft)', () {
    test('a company chosen on the web survives reading and edits', () async {
      SharedPreferences.setMockInitialValues({
        CourseDraftStore.key: webDraft(planId: 'p1'),
      });
      final prefs = await SharedPreferences.getInstance();
      final store = CourseDraftStore(prefs);
      expect(store.draft.rental, RentalChoice.parse(rental));
      expect(store.draft.rental!.toJson(), rental);

      // 다시 쓰면 웹이 쓴 글자 그대로다.
      store.write(store.draft);
      expect(prefs.getString(CourseDraftStore.key), webDraft(planId: 'p1'));

      // 장소 담기 · 순서 바꾸기 · 체류 시간 · 새 코스 — 업체는 그대로.
      store.add('c');
      store.move(0, 2);
      store.setStay('b', 60, 120);
      store.remove('a');
      store.replace(['x', 'y']);
      final saved = jsonDecode(prefs.getString(CourseDraftStore.key)!) as Map;
      expect(saved['placeIds'], ['x', 'y']);
      expect(saved['rental'], rental);
      expect(CourseDraftStore(prefs).draft.rental!.toJson(), rental);

      // 지우면 열쇠가 남지 않는다 (웹 patch({rental: undefined})).
      store.patch((d) => d.copyWith(rental: null));
      final cleared = jsonDecode(prefs.getString(CourseDraftStore.key)!) as Map;
      expect(cleared.containsKey('rental'), isFalse);
    });

    test('a draft without a company is written back unchanged', () async {
      final before = webDraft(withRental: false, planId: 'p1');
      SharedPreferences.setMockInitialValues({CourseDraftStore.key: before});
      final prefs = await SharedPreferences.getInstance();
      final store = CourseDraftStore(prefs);
      expect(store.draft.rental, isNull);
      store.write(store.draft);
      expect(prefs.getString(CourseDraftStore.key), before);
    });
  });

  group('server plans (/api/course/plans)', () {
    late SharedPreferences prefs;
    late HubPlacesStore hub;
    late CourseDraftStore draft;
    late List<http.Request> requests;
    late SavedPlansStore plans;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      hub = HubPlacesStore(prefs);
      draft = CourseDraftStore(prefs, hubPlaces: hub);
      requests = [];
      final api = ApiClient(
        client: MockClient((r) async {
          requests.add(r);
          return r.method == 'GET'
              ? _ok([
                  _serverPlan('p-rental', withRental: true),
                  _serverPlan('p-plain', withRental: false),
                ])
              : _ok({'ok': true});
        }),
      );
      plans = SavedPlansStore.session(
        api,
        _Session(),
        hubPlaces: hub,
        draft: draft,
        clock: () => 2000,
        newId: () => 'p-new',
      );
      addTearDown(plans.dispose);
      await plans.refresh();
    });

    Map<String, dynamic> lastPut() =>
        jsonDecode(requests.lastWhere((r) => r.method == 'PUT').body)
            as Map<String, dynamic>;

    test('opening and overwriting a web plan keeps its company', () async {
      final plan = plans.plans.firstWhere((p) => p.id == 'p-rental');
      expect(plan.draft.rental!.toJson(), rental);

      await draft.load(plan);
      expect(draft.draft.planId, 'p-rental');
      expect(draft.draft.rental!.toJson(), rental);
      // 방금 연 플랜은 「저장됨」이다.
      expect(draft.draft.planKey, plan.draft.planKey);

      draft.add('c');
      await plans.overwrite('p-rental', draft.draft);
      final body = lastPut();
      expect(body['id'], 'p-rental');
      final sent = body['draft'] as Map<String, dynamic>;
      expect(sent['rental'], rental);
      expect(sent['placeIds'], ['a', 'b', 'c']);
      // parse → toJson → parse: 서버에 간 값을 다시 읽어도 같다.
      final again = CourseDraft.parse(sent);
      expect(again.rental, plan.draft.rental);
      expect(again.toJson(), sent);
      expect(
        plans.plans.firstWhere((p) => p.id == 'p-rental').draft.rental,
        plan.draft.rental,
      );
    });

    test('an unchanged web plan goes back exactly as it came', () async {
      final plan = plans.plans.firstWhere((p) => p.id == 'p-rental');
      await draft.load(plan);
      await plans.overwrite('p-rental', draft.draft);
      expect(
        jsonEncode(lastPut()['draft']),
        webDraft(withRental: true, planId: null),
      );
    });

    test('saving as a new plan carries the company too', () async {
      await draft.load(plans.plans.firstWhere((p) => p.id == 'p-rental'));
      final saved = await plans.save(draft.draft, '새 이름');
      expect(saved.id, 'p-new');
      expect((lastPut()['draft'] as Map)['rental'], rental);
      expect(saved.draft.rental!.toJson(), rental);
    });

    test('a plan without a company gains no rental key', () async {
      final plan = plans.plans.firstWhere((p) => p.id == 'p-plain');
      expect(plan.draft.rental, isNull);
      await draft.load(plan);
      await plans.overwrite('p-plain', draft.draft);
      final sent = lastPut()['draft'] as Map<String, dynamic>;
      expect(sent.containsKey('rental'), isFalse);
      expect(jsonEncode(sent), webDraft(withRental: false, planId: null));
    });

    test('legacy device plans keep the company for the import', () {
      final legacy = parseLegacyPlans([
        _serverPlan('l1', withRental: true),
        _serverPlan('l2', withRental: false),
      ]);
      expect(legacy[0].draft.rental!.toJson(), rental);
      expect((legacy[0].toJson()['draft'] as Map)['rental'], rental);
      expect(legacy[1].draft.rental, isNull);
      expect(
        (legacy[1].toJson()['draft'] as Map).containsKey('rental'),
        isFalse,
      );
    });
  });
}
