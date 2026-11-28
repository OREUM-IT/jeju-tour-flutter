/// 저장한 코스 플랜 on the server (client/features/course/store.ts
/// useSavedPlans): GET /api/course/plans, PUT /api/course/plans/:id,
/// DELETE /api/course/plans/:id, plus the one-time import of plans kept on
/// this device. One store for the app ([savedPlansProvider] in
/// lib/app/saved_plans.dart): the course builder saves and overwrites into
/// it, 내 여행 · the account page · the community composer list it.
///
/// Refreshes and writes run through one serial queue so a late fetch cannot
/// replace a successful save; every write checks that the member who
/// started it is still signed in.
///
/// Device leftovers that can be imported:
/// - `oreum-course-plans` — the web's legacy device plans (same shape), sent
///   with `migrate: true` (insert-only: never overwrites a server copy);
/// - `oreum.flutter.saved.v1` items of kind 'plan' — the pre-port app's
///   device 등반 일정, sent to POST /api/products {title, plan}. Kind 'route'
///   has no 내 여행 counterpart and stays on the device.
/// Local entries are removed only after the server accepted them.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../auth/auth_controller.dart';
import '../auth/member_session.dart';
import '../core/api/api_client.dart';
import '../models/course_place.dart';
import '../models/json.dart';
import 'charging_corrections.dart';
import 'course_draft_store.dart';
import 'hub_places_store.dart';

export '../auth/member_session.dart' show AuthMemberSession, MemberSession;

/// The pre-port app's device list (LegacyTripList) as far as the import
/// needs it.
abstract interface class LegacyTripItems {
  /// Kind-'plan' items: (id, title, plan JSON).
  List<({String id, String title, JsonMap plan})> plans();
  Future<void> remove(String id);
}

/// legacyPlansStore parser (store.ts) — key `oreum-course-plans`.
List<SavedPlan> parseLegacyPlans(Object? raw) => [
  for (final p in asList(raw))
    if (p is Map && asString(p['id']).isNotEmpty)
      SavedPlan(
        id: asString(p['id']),
        name: () {
          final n = asString(p['name']);
          return n.length > maxPlanName ? n.substring(0, maxPlanName) : n;
        }(),
        savedAt: asInt(p['savedAt']),
        draft: CourseDraft.parse(p['draft']),
        cloud: p['cloud'] == true,
        places: parseHubPlaces(p['places']),
      ),
];

/// A server plan (syncPlans: parseDraft + the hub-place parser, cloud true).
SavedPlan parseServerPlan(
  Object? raw,
  List<CoursePlace> Function(Object?) hub,
) {
  final p = asMap(raw);
  return SavedPlan(
    id: asString(p['id']),
    name: asString(p['name']),
    savedAt: asInt(p['savedAt']),
    draft: CourseDraft.parse(p['draft']),
    cloud: true,
    places: hub(p['places']),
  );
}

class SavedPlansStore extends ChangeNotifier {
  /// The app store over the Supabase [AuthController].
  SavedPlansStore(
    ApiClient api,
    AuthController auth, {
    SharedPreferences? prefs,
    HubPlacesStore? hubPlaces,
    CourseDraftStore? draft,
    LegacyTripItems? legacyItems,
    VoidCallback? onProductsImported,
    String Function()? newId,
    int Function()? clock,
  }) : this.session(
         api,
         AuthMemberSession(auth),
         prefs: prefs,
         hubPlaces: hubPlaces,
         draft: draft,
         legacyItems: legacyItems,
         onProductsImported: onProductsImported,
         newId: newId,
         clock: clock,
       );

  /// Over any [MemberSession] (tests).
  SavedPlansStore.session(
    this._api,
    this._session, {
    SharedPreferences? prefs,
    this.hubPlaces,
    this.draft,
    this.legacyItems,
    this.onProductsImported,
    String Function()? newId,
    int Function()? clock,
  }) : _prefs = prefs,
       _newId = newId ?? (() => const Uuid().v4()),
       _clock = clock ?? (() => DateTime.now().millisecondsSinceEpoch) {
    _session.addListener(_authChanged);
    _user = _session.userId;
    _owner = _user;
    _wasLoading = _session.loading;
    if (!_session.loading) {
      unawaited(refresh());
    }
  }

  static const legacyKey = 'oreum-course-plans';

  static const syncError = '서버 저장소에 연결하지 못했습니다. 기존 코스는 유지됩니다. 다시 시도해 주세요.';
  static const accountCheck = '로그인 계정을 확인해 주세요.';
  static const accountChanged = '계정이 변경되었습니다.';
  static const notFound = '저장된 코스를 찾을 수 없습니다.';

  final ApiClient _api;
  final MemberSession _session;
  final String Function() _newId;
  final int Function() _clock;
  final SharedPreferences? _prefs;
  final HubPlacesStore? hubPlaces;
  final CourseDraftStore? draft;
  final LegacyTripItems? legacyItems;

  /// After kind-'plan' items became saved products (reload /products).
  final VoidCallback? onProductsImported;

  String? _user;
  String? _owner;
  List<SavedPlan> _plans = const [];
  bool _loading = true;
  bool _wasLoading = true;

  /// A fetch, write or import is running, or the session is still loading.
  bool get loading => _loading || _session.loading;

  /// Korean key of the last refresh / import failure.
  String? error;
  bool _disposed = false;

  /// The signed-in member's plans (empty while another member's list shows).
  List<SavedPlan> get plans =>
      _session.userId != null && _owner == _session.userId ? _plans : const [];
  bool get signedIn => _session.userId != null;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _authChanged() {
    final id = _session.userId;
    final settled = _wasLoading && !_session.loading;
    _wasLoading = _session.loading;
    if (id == _user) {
      // The session finished restoring: fetch now.
      if (settled) unawaited(refresh());
      return;
    }
    _user = id;
    if (_owner != id) {
      _owner = id;
      _plans = const [];
    }
    error = null;
    _notify();
    if (id != null) {
      unawaited(refresh());
    } else {
      _loading = false;
      _notify();
    }
  }

  Future<Map<String, String>> _headers([String? owner]) {
    final who = owner ?? _session.userId;
    if (who == null) {
      throw ApiException(
        ApiClient.signInMessage,
        status: 401,
        failure: ApiFailure.unauthenticated,
      );
    }
    return _session.headers(who);
  }

  // ── serial queue: a late fetch cannot replace a successful save ──────────
  Future<void> _pending = Future.value();
  Future<T> _serial<T>(Future<T> Function() run) {
    final result = _pending.then((_) => run());
    _pending = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<T> _memberSerial<T>(Future<T> Function() run) {
    final owner = _session.userId;
    return _serial(() {
      if (owner == null || _session.userId != owner) {
        throw StateError(accountCheck);
      }
      return run();
    });
  }

  List<CoursePlace> _hub(Object? raw) =>
      hubPlaces?.parse(raw) ?? parseHubPlaces(raw);

  Future<void> _sync() async {
    final owner = _session.userId;
    if (owner == null) return;
    final headers = await _headers(owner);
    final remote = await _api.get('/course/plans', headers: headers);
    if (_session.userId != owner) return;
    _owner = owner;
    _plans = [for (final p in asList(remote)) parseServerPlan(p, _hub)];
    _notify();
  }

  /// refresh — GET /api/course/plans.
  Future<void> refresh() async {
    if (_session.userId == null) {
      _loading = false;
      error = null;
      _notify();
      return;
    }
    _loading = true;
    _notify();
    try {
      await _serial(_sync);
      error = null;
    } catch (_) {
      error = syncError;
    } finally {
      _loading = false;
      _notify();
    }
  }

  Future<void> _putPlan(SavedPlan plan, {bool migrate = false}) async {
    var list = plan.places ?? hubPlaces?.placesFor(plan.draft.placeIds) ?? [];
    final charging = list.any((p) => p.hub?.kind == HubKind.charging);
    if (charging && !ChargingCorrections.instance.loaded) {
      try {
        await ChargingCorrections.instance.load();
      } catch (_) {
        // Uploaded as is; corrected when read back.
      }
    }
    if (ChargingCorrections.instance.loaded) {
      list = list.map(ChargingCorrections.instance.refresh).toList();
    }
    final places = jsonDecode(serializeHubPlaces(list));
    final headers = await _headers();
    await _api.put('/course/plans/${Uri.encodeComponent(plan.id)}', {
      ...plan.toJson(),
      'cloud': true,
      'places': places,
      'migrate': migrate,
    }, headers: headers);
  }

  /// save — a new plan with a client UUID (course builder 「내 여행에 저장」).
  Future<SavedPlan> save(CourseDraft d, String name) => _memberSerial(() async {
    final n = name.trim();
    final plan = SavedPlan(
      id: _newId(),
      name: n.length > maxPlanName ? n.substring(0, maxPlanName) : n,
      savedAt: _clock(),
      draft: d.copyWith(name: n, planId: null),
      places: hubPlaces?.placesFor(d.placeIds) ?? const [],
      cloud: true,
    );
    final owner = _session.userId;
    await _putPlan(plan);
    if (_session.userId != owner) throw StateError(accountChanged);
    _plans = [plan, ..._plans];
    _notify();
    return plan;
  });

  /// overwrite — 덮어쓰기 (store.ts useSavedPlans().overwrite): keeps the old
  /// id and name, replaces the draft and places.
  Future<void> overwrite(String id, CourseDraft d) => _memberSerial(() async {
    SavedPlan? old;
    for (final p in _plans) {
      if (p.id == id) old = p;
    }
    if (old == null) throw StateError(notFound);
    final plan = SavedPlan(
      id: old.id,
      name: old.name,
      savedAt: _clock(),
      draft: d.copyWith(name: old.name, planId: null),
      places: hubPlaces?.placesFor(d.placeIds) ?? const [],
      cloud: true,
    );
    final owner = _session.userId;
    await _putPlan(plan);
    if (_session.userId != owner) throw StateError(accountChanged);
    _plans = [for (final p in _plans) p.id == id ? plan : p];
    _notify();
  });

  /// remove — DELETE (idempotent); clears draft.planId when it pointed here.
  Future<void> remove(String id) => _memberSerial(() async {
    final owner = _session.userId;
    final headers = await _headers(owner);
    await _api.delete(
      '/course/plans/${Uri.encodeComponent(id)}',
      headers: headers,
    );
    if (_session.userId != owner) return;
    _plans = _plans.where((p) => p.id != id).toList();
    _notify();
  });

  // ── legacy import ───────────────────────────────────────────────────────
  List<SavedPlan> legacyPlans() {
    try {
      final s = _prefs?.getString(legacyKey);
      return s == null ? const [] : parseLegacyPlans(jsonDecode(s));
    } catch (_) {
      return const [];
    }
  }

  Future<void> _writeLegacy(List<SavedPlan> plans) async {
    if (plans.isEmpty) {
      await _prefs?.remove(legacyKey);
    } else {
      await _prefs?.setString(
        legacyKey,
        jsonEncode([for (final p in plans) p.toJson()]),
      );
    }
  }

  /// True for a real /api/plan result — the shape the web's 내 여행 reads
  /// (`p.request.startDate`, `p.summary.highlights.length`). The old app's
  /// course builder also saved buildCourse() output under kind 'plan'
  /// (no `request`, no `summary.highlights`); posting that to /products
  /// would break the web list, so those entries stay on the device.
  static bool isServerPlan(JsonMap plan) {
    final request = plan['request'], summary = plan['summary'];
    return plan['product'] is Map &&
        request is Map &&
        request['startDate'] is String &&
        (request['startDate'] as String).isNotEmpty &&
        summary is Map &&
        summary['highlights'] is List;
  }

  List<({String id, String title, JsonMap plan})> _legacyHikePlans() => [
    for (final i in legacyItems?.plans() ?? const [])
      if (isServerPlan(i.plan)) i,
  ];

  /// Web legacy course plans (`oreum-course-plans`), as the web counts them.
  int get legacyCourseCount => legacyPlans().length;

  /// The old app's 등반 일정 that can move to 한라산 등반 일정 (/products).
  int get legacyHikeCount => _legacyHikePlans().length;

  /// Device plans (web legacy plans + the old app's 등반 일정).
  int get legacyCount => legacyCourseCount + legacyHikeCount;

  /// importLegacy — migrate:true PUTs ([coursePlans]), then the products
  /// ([hikePlans]); local entries are removed only once the server has them.
  Future<void> importLegacy({
    bool coursePlans = true,
    bool hikePlans = true,
  }) async {
    _loading = true;
    _notify();
    var products = false;
    try {
      await _memberSerial(() async {
        final owner = _session.userId;
        if (owner == null) throw StateError('로그인이 필요합니다.');
        final old = coursePlans ? legacyPlans() : const <SavedPlan>[];
        for (final plan in old) {
          if (_session.userId != owner) throw StateError(accountChanged);
          await _putPlan(plan, migrate: true);
        }
        final items = hikePlans
            ? _legacyHikePlans()
            : const <({String id, String title, JsonMap plan})>[];
        for (final item in items) {
          if (_session.userId != owner) throw StateError(accountChanged);
          final headers = await _headers(owner);
          final title = item.title.length > 80
              ? item.title.substring(0, 80)
              : item.title;
          await _api.post('/products', {
            'title': title,
            'plan': item.plan,
          }, headers: headers);
          // POST is not idempotent: drop each item as soon as it is saved.
          await legacyItems!.remove(item.id);
          products = true;
        }
        if (_session.userId != owner) throw StateError(accountChanged);
        await _sync();
        final ids = {for (final p in old) p.id};
        await _writeLegacy(
          legacyPlans().where((p) => !ids.contains(p.id)).toList(),
        );
      });
      error = null;
    } catch (_) {
      error = '기존 코스를 가져오지 못했습니다. 다시 시도해 주세요.';
    } finally {
      _loading = false;
      _notify();
      if (products) onProductsImported?.call();
    }
  }

  /// Opens a plan in the course builder: restores its Hub places and draft.
  Future<void> open(SavedPlan plan) async => draft?.load(plan);

  /// After a delete: the draft no longer shows that plan.
  void forgetDraftPlan(String id) {
    final d = draft;
    if (d != null && d.draft.planId == id) {
      d.patch((x) => x.copyWith(planId: null));
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _session.removeListener(_authChanged);
    super.dispose();
  }
}
