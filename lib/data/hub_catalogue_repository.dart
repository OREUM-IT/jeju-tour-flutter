import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/api/api_client.dart';
import '../models/course_place.dart';
import '../models/hub.dart';
import '../models/json.dart';

/// State of the five Hub catalogues (useHubCatalogue.ts).
@immutable
class HubCatalogueState {
  const HubCatalogueState({
    this.catalogues = const {},
    this.loading = const [],
    this.failed = const [],
    this.resolved = const {},
    this.errors = const {},
  });
  final Map<HubKind, HubCatalogue> catalogues;
  final List<HubKind> loading;
  final List<HubKind> failed;

  /// Record id → located place.
  final Map<String, CoursePlace> resolved;

  /// Record id → last locate error ('' once it succeeded).
  final Map<String, String> errors;

  HubCatalogueState copyWith({
    Map<HubKind, HubCatalogue>? catalogues,
    List<HubKind>? loading,
    List<HubKind>? failed,
    Map<String, CoursePlace>? resolved,
    Map<String, String>? errors,
  }) => HubCatalogueState(
    catalogues: catalogues ?? this.catalogues,
    loading: loading ?? this.loading,
    failed: failed ?? this.failed,
    resolved: resolved ?? this.resolved,
    errors: errors ?? this.errors,
  );
}

/// GET /api/course/catalogue/:kind for oreum · camping · lodging · charging ·
/// fuel (10 min). A forced reload retries only the failed kinds. Responses
/// (the charging catalogue is ~3 MB) are decoded in a background isolate.
class HubCatalogueRepository extends ChangeNotifier
    implements ValueListenable<HubCatalogueState> {
  HubCatalogueRepository(this._api, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  static const kinds = HubKind.values;
  static const ttl = Duration(minutes: 10);
  static const locateFailed = '정확한 주소 위치를 확인하지 못했습니다.';
  static const locateError = '주소 위치 확인에 실패했습니다.';
  static const restoreFailed = '저장한 장소의 주소 위치를 다시 확인하지 못했습니다.';

  final ApiClient _api;
  final DateTime Function() _now;
  HubCatalogueState _state = const HubCatalogueState();
  DateTime? _at;
  Future<void>? _job;
  final _resolving = <String, Future<CoursePlace>>{};
  final _restoring = <String, Future<CoursePlace>>{};

  @override
  HubCatalogueState get value => _state;

  void _set(HubCatalogueState s) {
    _state = s;
    notifyListeners();
  }

  /// Loads every kind (or only failed ones when [force]d after failures).
  Future<void> load({bool force = false}) {
    if (_job != null) return _job!;
    if (!force && _at != null && _now().difference(_at!) < ttl) {
      return Future.value();
    }
    final requested = force && _state.failed.isNotEmpty
        ? [..._state.failed]
        : [...kinds];
    _set(
      _state.copyWith(
        loading: requested,
        failed: _state.failed.where((k) => !requested.contains(k)).toList(),
      ),
    );
    final job = Future.wait(
      requested.map((kind) async {
        try {
          final data = await _api.get(
            '/course/catalogue/${kind.name}',
            parseInBackground: true,
          );
          final result = HubCatalogue.fromJson(data);
          if (!result.complete) throw StateError('incomplete');
          _set(
            _state.copyWith(catalogues: {..._state.catalogues, kind: result}),
          );
        } catch (_) {
          _set(_state.copyWith(failed: {..._state.failed, kind}.toList()));
        } finally {
          _set(
            _state.copyWith(
              loading: _state.loading.where((k) => k != kind).toList(),
            ),
          );
        }
      }),
    ).then((_) => _at = _now());
    _job = job.whenComplete(() => _job = null);
    return _job!;
  }

  /// locateHubRecord — resolves an unlocated record to a place (address
  /// geocode on the server).
  Future<CoursePlace> locate(HubRecord r) {
    final done = _state.resolved[r.id];
    if (done != null) return Future.value(done);
    return _resolving[r.id] ??= _fetchPlace(r.apiKind?.name ?? r.kind, r.id)
        .then(
          (place) {
            _set(
              _state.copyWith(
                resolved: {..._state.resolved, r.id: place},
                errors: {..._state.errors, r.id: ''},
              ),
            );
            return place;
          },
          onError: (Object e) {
            _set(
              _state.copyWith(
                errors: {
                  ..._state.errors,
                  r.id: e is ApiException || e is StateError
                      ? '$e'
                      : locateError,
                },
              ),
            );
            throw e;
          },
        )
        .whenComplete(() {
          _resolving.remove(r.id);
        });
  }

  /// usePlaces.ts restorePlace — re-resolves a stored Hub place (Google
  /// coordinates are not persisted). The caller retains the result under the
  /// stored id (`HubPlacesStore.retain(place.copyWith(id: id))`).
  Future<CoursePlace> restorePlace(String id) {
    final kind = id.split('-').length > 1 ? id.split('-')[1] : '';
    return _restoring[id] ??=
        _fetchPlace(
          kind,
          id,
          timeout: ApiConfig.hubPlaceTimeout,
          failure: restoreFailed,
        ).then((p) => p.copyWith(id: id)).whenComplete(() {
          _restoring.remove(id);
        });
  }

  Future<CoursePlace> _fetchPlace(
    String kind,
    String id, {
    Duration? timeout,
    String failure = locateFailed,
  }) async {
    final data = asMap(
      await _api.get(
        '/course/hub/${Uri.encodeComponent(kind)}/places/${Uri.encodeComponent(id)}',
        timeout: timeout,
      ),
    );
    final place = CoursePlace.tryParse(data['place']);
    if (place == null) throw StateError(asText(data['message']) ?? failure);
    return place;
  }
}
