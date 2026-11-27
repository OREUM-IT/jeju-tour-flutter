/// 코스 빌더 플랜 on the server (client/features/course/store.ts
/// useSavedPlans): GET /api/course/plans, PUT /api/course/plans/:id,
/// DELETE /api/course/plans/:id, plus the one-time import of plans kept on
/// this device.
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
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../app/legacy.dart';
import '../../app/saved_products.dart';
import '../../auth/auth_controller.dart';
import '../../auth/auth_providers.dart';
import '../../core/api/api_client.dart';
import '../../core/store.dart';
import '../../data/providers.dart';
import '../../models/course_place.dart';
import '../../models/json.dart';
import '../../stores/charging_corrections.dart';
import '../../stores/course_draft_store.dart';
import '../../stores/hub_places_store.dart';
import '../account/member_call.dart';

/// The pre-port app's device list (TripStore) as far as the import needs it.
abstract interface class LegacyTripItems {
  /// Kind-'plan' items: (id, title, plan JSON).
  List<({String id, String title, JsonMap plan})> plans();
  Future<void> remove(String id);
}

class TripStoreLegacyItems implements LegacyTripItems {
  TripStoreLegacyItems(this.store);
  final TripStore store;

  @override
  List<({String id, String title, JsonMap plan})> plans() => [
    for (final i in store.items)
      if (i.kind == 'plan' && i.data.isNotEmpty)
        (id: i.id, title: i.title, plan: Map<String, dynamic>.from(i.data)),
  ];

  @override
  Future<void> remove(String id) => store.remove(id);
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
  SavedPlansStore(
    this._api,
    this._auth, {
    SharedPreferences? prefs,
    this.hubPlaces,
    this.draft,
    this.legacyItems,
    this.onProductsImported,
  }) : _prefs = prefs {
    _auth.addListener(_authChanged);
    _user = _auth.userId;
    _owner = _user;
    if (_user != null) {
      unawaited(refresh());
    } else {
      loading = false;
    }
  }

  static const legacyKey = 'oreum-course-plans';

  final ApiClient _api;
  final AuthController _auth;
  final SharedPreferences? _prefs;
  final HubPlacesStore? hubPlaces;
  final CourseDraftStore? draft;
  final LegacyTripItems? legacyItems;

  /// After kind-'plan' items became saved products (reload /products).
  final VoidCallback? onProductsImported;

  String? _user;
  String? _owner;
  List<SavedPlan> _plans = const [];
  bool loading = true;

  /// Korean key of the last refresh / import failure.
  String? error;
  bool _disposed = false;

  /// The signed-in member's plans (empty while another member's list shows).
  List<SavedPlan> get plans =>
      _auth.userId != null && _owner == _auth.userId ? _plans : const [];
  bool get signedIn => _auth.userId != null;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _authChanged() {
    final id = _auth.userId;
    if (id == _user) return;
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
      loading = false;
      _notify();
    }
  }

  // ── serial queue: a late fetch cannot replace a successful save ──────────
  Future<void> _pending = Future.value();
  Future<T> _serial<T>(Future<T> Function() run) {
    final result = _pending.then((_) => run());
    _pending = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<T> _memberSerial<T>(Future<T> Function() run) {
    final owner = _auth.userId;
    return _serial(() {
      if (owner == null || _auth.userId != owner) {
        throw StateError('로그인 계정을 확인해 주세요.');
      }
      return run();
    });
  }

  List<CoursePlace> _hub(Object? raw) =>
      hubPlaces?.parse(raw) ?? parseHubPlaces(raw);

  Future<void> _sync() async {
    final owner = _auth.userId;
    if (owner == null) return;
    final headers = await memberAuthHeaders(_auth, owner);
    final remote = await _api.get('/course/plans', headers: headers);
    if (_auth.userId != owner) return;
    _owner = owner;
    _plans = [for (final p in asList(remote)) parseServerPlan(p, _hub)];
    _notify();
  }

  /// refresh — GET /api/course/plans.
  Future<void> refresh() async {
    if (_auth.userId == null) {
      loading = false;
      error = null;
      _notify();
      return;
    }
    loading = true;
    _notify();
    try {
      await _serial(_sync);
      error = null;
    } catch (_) {
      error = '서버 저장소에 연결하지 못했습니다. 기존 코스는 유지됩니다. 다시 시도해 주세요.';
    } finally {
      loading = false;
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
    final headers = await memberAuthHeaders(_auth);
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
      id: const Uuid().v4(),
      name: n.length > maxPlanName ? n.substring(0, maxPlanName) : n,
      savedAt: DateTime.now().millisecondsSinceEpoch,
      draft: d.copyWith(name: n, planId: null),
      places: hubPlaces?.placesFor(d.placeIds) ?? const [],
      cloud: true,
    );
    final owner = _auth.userId;
    await _putPlan(plan);
    if (_auth.userId != owner) throw StateError('계정이 변경되었습니다.');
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
    if (old == null) throw StateError('저장된 코스를 찾을 수 없습니다.');
    final plan = SavedPlan(
      id: old.id,
      name: old.name,
      savedAt: DateTime.now().millisecondsSinceEpoch,
      draft: d.copyWith(name: old.name, planId: null),
      places: hubPlaces?.placesFor(d.placeIds) ?? const [],
      cloud: true,
    );
    final owner = _auth.userId;
    await _putPlan(plan);
    if (_auth.userId != owner) throw StateError('계정이 변경되었습니다.');
    _plans = [for (final p in _plans) p.id == id ? plan : p];
    _notify();
  });

  /// remove — DELETE (idempotent); clears draft.planId when it pointed here.
  Future<void> remove(String id) => _memberSerial(() async {
    final owner = _auth.userId;
    final headers = await memberAuthHeaders(_auth, owner);
    await _api.delete(
      '/course/plans/${Uri.encodeComponent(id)}',
      headers: headers,
    );
    if (_auth.userId != owner) return;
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

  /// Device plans (web legacy plans + the old app's 등반 일정).
  int get legacyCount =>
      legacyPlans().length + (legacyItems?.plans().length ?? 0);

  /// importLegacy — migrate:true PUTs, then the products; local entries are
  /// removed only once the server has them.
  Future<void> importLegacy() async {
    loading = true;
    _notify();
    var products = false;
    try {
      await _memberSerial(() async {
        final owner = _auth.userId;
        if (owner == null) throw StateError('로그인이 필요합니다.');
        final old = legacyPlans();
        for (final plan in old) {
          if (_auth.userId != owner) throw StateError('계정이 변경되었습니다.');
          await _putPlan(plan, migrate: true);
        }
        final items = legacyItems?.plans() ?? const [];
        for (final item in items) {
          if (_auth.userId != owner) throw StateError('계정이 변경되었습니다.');
          final headers = await memberAuthHeaders(_auth, owner);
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
        if (_auth.userId != owner) throw StateError('계정이 변경되었습니다.');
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
      loading = false;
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
    _auth.removeListener(_authChanged);
    super.dispose();
  }
}

final savedPlansProvider = ChangeNotifierProvider<SavedPlansStore>((ref) {
  TripStore? trips;
  try {
    trips = ref.read(tripStoreProvider);
  } catch (_) {
    trips = null;
  }
  return SavedPlansStore(
    ref.watch(apiClientProvider),
    ref.read(authControllerProvider),
    prefs: ref.watch(sharedPreferencesProvider),
    hubPlaces: ref.read(hubPlacesStoreProvider),
    draft: ref.read(courseDraftProvider),
    legacyItems: trips == null ? null : TripStoreLegacyItems(trips),
    onProductsImported: () {
      try {
        ref.read(savedProductsProvider).reload();
      } catch (_) {}
    },
  );
});
