/// 나만의 테마 — model, validation (src/shared/custom-themes.ts) and the
/// per-account serialized store (client/features/theme/useCustomThemes.ts).
///
/// GET /api/course/themes · PUT /api/course/themes/:id · DELETE
/// /api/course/themes/:id {revision}. Private themes live only in memory for
/// one login lifetime — never in device storage.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../auth/auth_providers.dart';
import '../../auth/member_headers.dart';
import '../../core/api/api_client.dart';
import '../../data/providers.dart';
import '../../models/course_place.dart';
import '../../models/json.dart';
import '../../stores/hub_places_store.dart';

const customThemeIcons = <CourseCat>[
  CourseCat.sea,
  CourseCat.heal,
  CourseCat.food,
  CourseCat.leisure,
  CourseCat.herit,
  CourseCat.art,
  CourseCat.activity,
  CourseCat.cafe,
  CourseCat.stay,
  CourseCat.hike,
];
const maxCustomThemes = 30;
const maxThemePlaces = 50;
const maxThemeName = 40;
const maxThemeDescription = 160;

const themeInputError = '테마 이름과 선택한 장소를 확인해 주세요.';
const themeRequestError = '테마를 불러오거나 저장하지 못했습니다. 다시 시도해 주세요.';
const themeAccountChanged = '계정이 변경되었습니다. 다시 로그인 정보를 확인해 주세요.';

class CustomThemeInput {
  const CustomThemeInput({
    required this.name,
    required this.description,
    required this.icon,
    required this.placeIds,
    this.places = const [],
    this.revision = 0,
  });
  final String name;
  final String description;
  final CourseCat icon;

  /// Selected places in order.
  final List<String> placeIds;

  /// Portable records of imported Hub places only.
  final List<CoursePlace> places;

  /// 0 creates; edits send the revision last read from the server.
  final int revision;

  JsonMap toJson() => {
    'name': name,
    'description': description,
    'icon': icon.name,
    'placeIds': placeIds,
    'places': jsonDecode(serializeHubPlaces(places)),
    'revision': revision,
  };
}

class CustomTheme extends CustomThemeInput {
  const CustomTheme({
    required this.id,
    required super.name,
    required super.description,
    required super.icon,
    required super.placeIds,
    super.places,
    super.revision,
    this.createdAt = '',
    this.updatedAt = '',
  });
  final String id;
  final String createdAt;
  final String updatedAt;

  static CustomTheme? tryParse(Object? json) {
    final m = asMapOrNull(json);
    if (m == null) return null;
    final id = asText(m['id']);
    final icon = enumByName(CourseCat.values, m['icon']);
    if (id == null || icon == null) return null;
    return CustomTheme(
      id: id,
      name: asString(m['name']),
      description: asString(m['description']),
      icon: icon,
      placeIds: asStrings(m['placeIds']),
      places: parseHubPlaces(m['places']),
      revision: asInt(m['revision']),
      createdAt: asString(m['createdAt']),
      updatedAt: asString(m['updatedAt']),
    );
  }
}

final _nameControl = RegExp(r'[\x00-\x1f\x7f]');
final _descControl = RegExp(r'[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]');
final _placeId = RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9_-]{0,149}$');

/// parseCustomThemeInput — validates a draft before it is queued; throws
/// [FormatException] with '테마 이름과 선택한 장소를 확인해 주세요.'.
CustomThemeInput parseCustomThemeInput(CustomThemeInput r) {
  Never fail() => throw const FormatException(themeInputError);
  final name = r.name.trim();
  if (name.isEmpty ||
      name.length > maxThemeName ||
      _nameControl.hasMatch(r.name) ||
      r.description.trim().length > maxThemeDescription ||
      _descControl.hasMatch(r.description) ||
      !customThemeIcons.contains(r.icon) ||
      r.placeIds.isEmpty ||
      r.placeIds.length > maxThemePlaces ||
      !r.placeIds.every(_placeId.hasMatch) ||
      r.places.length > maxThemePlaces ||
      r.revision < 0 ||
      r.revision > 2147483646) {
    fail();
  }
  final placeIds = {...r.placeIds}.toList();
  final imported = parseHubPlaces(jsonDecode(serializeHubPlaces(r.places)));
  if (imported.length != r.places.length ||
      imported.any((p) => !placeIds.contains(p.id)) ||
      {for (final p in imported) p.id}.length != imported.length ||
      placeIds.any(
        (id) => id.startsWith('hub-') && !imported.any((p) => p.id == id),
      )) {
    fail();
  }
  return CustomThemeInput(
    name: name,
    description: r.description.trim(),
    icon: r.icon,
    placeIds: placeIds,
    places: imported,
    revision: r.revision,
  );
}

/// Visible state of the signed-in member's themes.
@immutable
class CustomThemesState {
  const CustomThemesState({
    this.themes = const [],
    this.loading = false,
    this.error,
    this.busy = false,
  });
  final List<CustomTheme> themes;
  final bool loading;
  final String? error;
  final bool busy;

  CustomThemesState copyWith({
    List<CustomTheme>? themes,
    bool? loading,
    Object? error = _keep,
    bool? busy,
  }) => CustomThemesState(
    themes: themes ?? this.themes,
    loading: loading ?? this.loading,
    error: identical(error, _keep) ? this.error : error as String?,
    busy: busy ?? this.busy,
  );
}

const _keep = Object();

/// One login lifetime's queue (useCustomThemes.ts AccountThemes).
class _Account {
  _Account(this.owner) : state = CustomThemesState(loading: owner != null);
  final String? owner;
  CustomThemesState state;
  Future<void> pending = Future.value();
  final Set<CancelToken> cancels = {};
  int reads = 0, writes = 0;
  Future<void>? refresh;
}

/// Error thrown to callers (the message is a Korean i18n key or the server's
/// own message, e.g. a 409 revision conflict).
class CustomThemeError implements Exception {
  const CustomThemeError(this.message);
  final String message;
  @override
  String toString() => message;
}

typedef OwnerOf = String? Function();
typedef HeadersFor = Future<Map<String, String>> Function(String owner);

/// Serialized member store: reads and writes run one after another; an
/// account change aborts in-flight requests and discards their results.
class CustomThemesStore extends ChangeNotifier {
  CustomThemesStore(
    this._api, {
    required this.ownerOf,
    required this.headersFor,
  }) : _account = _Account(ownerOf());

  final ApiClient _api;
  final OwnerOf ownerOf;
  final HeadersFor headersFor;
  _Account _account;
  bool _disposed = false;

  static const timeout = Duration(seconds: 30);

  String? get owner => _account.owner;
  CustomThemesState get state => _account.state;

  /// Call when the signed-in account may have changed.
  void accountChanged() {
    final next = ownerOf();
    if (next == _account.owner) return;
    final previous = _account;
    _account = _Account(next);
    for (final c in previous.cancels) {
      c.cancel();
    }
    _emit();
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  bool _isCurrent(_Account a) => identical(a, _account) && ownerOf() == a.owner;

  void _publish(_Account a, CustomThemesState Function(CustomThemesState) f) {
    if (!_isCurrent(a)) return;
    a.state = f(a.state);
    _emit();
  }

  String _requireCurrent(_Account a) {
    if (!_isCurrent(a)) throw const CustomThemeError(themeAccountChanged);
    final o = a.owner;
    if (o == null) throw const CustomThemeError(ApiClient.signInMessage);
    return o;
  }

  Future<dynamic> _request(
    _Account a,
    String path, {
    String method = 'GET',
    Object? body,
  }) async {
    final owner = _requireCurrent(a);
    Map<String, String> headers;
    try {
      headers = await headersFor(owner);
    } catch (e) {
      _requireCurrent(a);
      throw CustomThemeError(
        e is ApiException && e.message == ApiClient.signInMessage
            ? ApiClient.signInMessage
            : themeRequestError,
      );
    }
    _requireCurrent(a);
    final cancel = CancelToken();
    a.cancels.add(cancel);
    try {
      final p = '/course/themes$path';
      final dynamic data;
      try {
        data = switch (method) {
          'PUT' => await _api.put(
            p,
            body,
            headers: headers,
            timeout: timeout,
            cancel: cancel,
            auth: ApiAuth.none,
          ),
          'DELETE' => await _api.delete(
            p,
            body: body,
            headers: headers,
            timeout: timeout,
            cancel: cancel,
            auth: ApiAuth.none,
          ),
          _ => await _api.get(
            p,
            headers: {...headers, 'Cache-Control': 'no-store'},
            timeout: timeout,
            cancel: cancel,
            auth: ApiAuth.none,
          ),
        };
      } on ApiException catch (e) {
        _requireCurrent(a);
        // A server answer (e.g. 409 '다른 곳에서 먼저 바뀌었어요…') keeps its
        // message; transport failures and envelopes with only a `code`
        // (ApiClient falls back to the code) get the generic one
        // (useCustomThemes.ts:80).
        final server =
            e.status != null &&
            e.failure == ApiFailure.server &&
            e.message.trim().isNotEmpty &&
            e.message != e.code &&
            e.message != ApiClient.fallbackMessage;
        throw CustomThemeError(server ? e.message : themeRequestError);
      } catch (e) {
        if (e is CustomThemeError) rethrow;
        _requireCurrent(a);
        throw const CustomThemeError(themeRequestError);
      }
      _requireCurrent(a);
      return data;
    } finally {
      a.cancels.remove(cancel);
    }
  }

  Future<T> _serial<T>(_Account a, bool read, Future<T> Function() run) {
    try {
      _requireCurrent(a);
    } on CustomThemeError catch (e) {
      _publish(a, (s) => s.copyWith(error: e.message));
      return Future.error(e);
    }
    if (read) {
      a.reads++;
    } else {
      a.writes++;
    }
    _publish(a, (s) => s.copyWith(loading: a.reads > 0, busy: a.writes > 0));
    final op = a.pending.then((_) async {
      try {
        _requireCurrent(a);
        final v = await run();
        _requireCurrent(a);
        _publish(a, (s) => s.copyWith(error: null));
        return v;
      } catch (e) {
        _publish(a, (s) => s.copyWith(error: '$e'));
        rethrow;
      } finally {
        if (read) {
          a.reads--;
        } else {
          a.writes--;
        }
        _publish(
          a,
          (s) => s.copyWith(loading: a.reads > 0, busy: a.writes > 0),
        );
      }
    });
    // A failed request must not poison later reads or writes.
    a.pending = op.then((_) {}, onError: (_) {});
    return op;
  }

  /// GET the list (one refresh at a time).
  Future<void> reload() {
    final a = _account;
    if (a.owner == null && _isCurrent(a)) return Future.value();
    final r = a.refresh;
    if (r != null) return r;
    final op = _serial<void>(a, true, () async {
      final data = await _request(a, '');
      if (data is! List) {
        throw const CustomThemeError('테마 목록을 확인하지 못했습니다. 다시 시도해 주세요.');
      }
      final themes = [for (final t in data) ?CustomTheme.tryParse(t)];
      _publish(a, (s) => s.copyWith(themes: themes));
    });
    a.refresh = op;
    op.then((_) => a.refresh = null, onError: (_) => a.refresh = null);
    return op;
  }

  /// PUT /course/themes/:id with the draft's revision. The body is captured
  /// before waiting in the queue.
  Future<CustomTheme> save(CustomThemeInput input, String id) {
    final a = _account;
    final CustomThemeInput body;
    try {
      body = parseCustomThemeInput(input);
    } on FormatException catch (e) {
      _publish(a, (s) => s.copyWith(error: e.message));
      return Future.error(CustomThemeError(e.message));
    }
    final json = body.toJson();
    return _serial(a, false, () async {
      final data = await _request(
        a,
        '/${Uri.encodeComponent(id)}',
        method: 'PUT',
        body: json,
      );
      final saved = CustomTheme.tryParse(data);
      if (saved == null || saved.id != id || saved.revision < 1) {
        throw const CustomThemeError('저장한 테마를 확인하지 못했습니다. 다시 시도해 주세요.');
      }
      _publish(
        a,
        (s) => s.copyWith(
          themes: [saved, ...s.themes.where((t) => t.id != saved.id)],
        ),
      );
      return saved;
    });
  }

  /// DELETE /course/themes/:id {revision}.
  Future<void> remove(CustomTheme theme) {
    final a = _account;
    final id = theme.id, revision = theme.revision;
    return _serial<void>(a, false, () async {
      await _request(
        a,
        '/${Uri.encodeComponent(id)}',
        method: 'DELETE',
        body: {'revision': revision},
      );
      _publish(
        a,
        (s) => s.copyWith(themes: s.themes.where((t) => t.id != id).toList()),
      );
    });
  }

  @override
  void dispose() {
    _disposed = true;
    for (final c in _account.cancels) {
      c.cancel();
    }
    super.dispose();
  }
}

/// The app-wide store, following the signed-in account.
final customThemesProvider = ChangeNotifierProvider<CustomThemesStore>((ref) {
  final auth = ref.read(authControllerProvider);
  final store = CustomThemesStore(
    ref.watch(apiClientProvider),
    ownerOf: () => auth.userId,
    headersFor: (owner) => memberHeaders(auth, owner),
  );
  void changed() => store.accountChanged();
  auth.addListener(changed);
  ref.onDispose(() => auth.removeListener(changed));
  return store;
});
