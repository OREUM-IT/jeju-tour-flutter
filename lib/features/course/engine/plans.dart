/// 저장한 플랜 (client/features/course/store.ts useSavedPlans) — the signed-in
/// member's plans on the server (GET/PUT/DELETE /api/course/plans).
///
/// Refreshes and writes run through one serial queue so a late fetch cannot
/// replace a successful save; every write checks that the member who started
/// it is still signed in.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../auth/auth_controller.dart';
import '../../../auth/member_headers.dart';
import '../../../core/api/api_client.dart';
import '../../../models/course_draft.dart';
import '../../../models/course_place.dart';
import '../../../models/json.dart';
import '../../../stores/hub_places_store.dart';

/// Who is signed in, and their request headers.
abstract class MemberSession implements Listenable {
  String? get userId;
  bool get loading;

  /// JSON + Bearer headers; throws '로그인 후 이용해 주세요.' when [owner] is no
  /// longer the session's member.
  Future<Map<String, String>> headers(String owner);
}

/// [MemberSession] over the Supabase [AuthController].
class AuthMemberSession implements MemberSession {
  AuthMemberSession(this.auth);
  final AuthController auth;
  @override
  String? get userId => auth.userId;
  @override
  bool get loading => auth.state.loading;
  @override
  Future<Map<String, String>> headers(String owner) =>
      memberHeaders(auth, owner);
  @override
  void addListener(VoidCallback l) => auth.addListener(l);
  @override
  void removeListener(VoidCallback l) => auth.removeListener(l);
}

class SavedPlans extends ChangeNotifier {
  SavedPlans({
    required this.api,
    required this.session,
    required this.hubPlaces,
    String Function()? newId,
    int Function()? clock,
  }) : _newId = newId ?? (() => const Uuid().v4()),
       _clock = clock ?? (() => DateTime.now().millisecondsSinceEpoch) {
    _owner = session.userId;
    session.addListener(_onAuth);
    if (!session.loading) unawaited(refresh());
  }

  static const syncError = '서버 저장소에 연결하지 못했습니다. 기존 코스는 유지됩니다. 다시 시도해 주세요.';
  static const accountCheck = '로그인 계정을 확인해 주세요.';
  static const accountChanged = '계정이 변경되었습니다.';
  static const notFound = '저장된 코스를 찾을 수 없습니다.';

  final ApiClient api;
  final MemberSession session;
  final HubPlacesStore hubPlaces;
  final String Function() _newId;
  final int Function() _clock;

  List<SavedPlan> _plans = const [];
  String? _owner;
  bool _loading = true;
  String? _error;
  bool _disposed = false;
  Future<void> _pending = Future.value();

  bool get signedIn => session.userId != null;
  bool get loading => _loading || session.loading;
  String? get error => _error;

  /// Plans of the current member only.
  List<SavedPlan> get plans =>
      session.userId != null && _owner == session.userId ? _plans : const [];

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  bool _wasLoading = true;
  void _onAuth() {
    final id = session.userId;
    if (_owner != id) {
      _owner = id;
      _plans = const [];
      _notify();
      unawaited(refresh());
    } else if (_wasLoading && !session.loading) {
      unawaited(refresh());
    }
    _wasLoading = session.loading;
  }

  Future<T> _serial<T>(Future<T> Function() run) {
    final result = _pending.then((_) => run(), onError: (_) => run());
    _pending = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<T> _memberSerial<T>(Future<T> Function(String owner) run) {
    final owner = session.userId;
    return _serial(() {
      if (owner == null || session.userId != owner) {
        throw StateError(accountCheck);
      }
      return run(owner);
    });
  }

  SavedPlan _parse(JsonMap p) => SavedPlan(
    id: asString(p['id']),
    name: asString(p['name']),
    savedAt: asInt(p['savedAt']),
    draft: CourseDraft.parse(p['draft']),
    places: hubPlaces.parse(p['places']),
    cloud: true,
  );

  Future<void> _sync() async {
    final owner = session.userId;
    if (owner == null) return;
    final remote = await api.get(
      '/course/plans',
      headers: await session.headers(owner),
    );
    if (session.userId != owner) return;
    _plans = asMaps(remote).map(_parse).where((p) => p.id.isNotEmpty).toList();
    _notify();
  }

  Future<void> refresh() async {
    if (session.userId == null) {
      _loading = false;
      _error = null;
      _notify();
      return;
    }
    _loading = true;
    _notify();
    try {
      await _serial(_sync);
      _error = null;
    } catch (_) {
      _error = syncError;
    } finally {
      _loading = false;
      _notify();
    }
  }

  List<CoursePlace> _savedPlaces(CourseDraft d) =>
      hubPlaces.placesFor(d.placeIds);

  Future<void> _put(SavedPlan plan, String owner) async {
    final list = plan.places ?? _savedPlaces(plan.draft);
    await api.put('/course/plans/${Uri.encodeComponent(plan.id)}', {
      ...plan.toJson(),
      'places': jsonDecode(serializeHubPlaces(list)),
      'migrate': false,
    }, headers: await session.headers(owner));
  }

  /// A new plan with a UUID.
  Future<SavedPlan> save(CourseDraft draft, String name) =>
      _memberSerial((owner) async {
        final trimmed = name.trim();
        final plan = SavedPlan(
          id: _newId(),
          name: trimmed.length > maxPlanName
              ? trimmed.substring(0, maxPlanName)
              : trimmed,
          savedAt: _clock(),
          draft: draft.copyWith(name: trimmed, planId: null),
          places: _savedPlaces(draft),
          cloud: true,
        );
        await _put(plan, owner);
        if (session.userId != owner) throw StateError(accountChanged);
        _plans = [plan, ..._plans];
        _notify();
        return plan;
      });

  Future<void> overwrite(String id, CourseDraft draft) =>
      _memberSerial((owner) async {
        SavedPlan? old;
        for (final p in _plans) {
          if (p.id == id) old = p;
        }
        if (old == null) throw StateError(notFound);
        final plan = SavedPlan(
          id: old.id,
          name: old.name,
          savedAt: _clock(),
          draft: draft.copyWith(name: old.name, planId: null),
          places: _savedPlaces(draft),
          cloud: true,
        );
        await _put(plan, owner);
        if (session.userId != owner) throw StateError(accountChanged);
        _plans = [for (final p in _plans) p.id == id ? plan : p];
        _notify();
      });

  Future<void> remove(String id) => _memberSerial((owner) async {
    await api.delete(
      '/course/plans/${Uri.encodeComponent(id)}',
      headers: await session.headers(owner),
    );
    if (session.userId != owner) return;
    _plans = _plans.where((p) => p.id != id).toList();
    _notify();
  });

  @override
  void dispose() {
    _disposed = true;
    session.removeListener(_onAuth);
    super.dispose();
  }
}
