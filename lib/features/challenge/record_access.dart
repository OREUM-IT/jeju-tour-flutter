/// 완봉 인증 · 0 to 1947 도전 — whose records these are
/// (client/lib/record-access.ts useRecordAccess · canContinue).
///
/// The public lists are the same answer for everyone; what differs per viewer
/// comes from GET /records/access (the server answers `no-store`). Since the
/// server keeps an author on every record, only the author may continue a
/// challenge (src/server.ts mayContinue); the screens ask here before they
/// offer a finish or a weather-evidence button.
library;

import 'package:flutter/foundation.dart';

import '../../core/api/api_client.dart';
import '../../core/kst.dart';
import 'models.dart';

/// RecordPermissions (client/lib/record-access.ts) — the part the app uses:
/// no review buttons and no delete, so neither `admin` nor `canDelete`.
abstract interface class RecordPermissions {
  /// Whether the answer has arrived. Until then (loading, server error) no
  /// button and no 「다른 브라우저에서 시작한 도전」 note is shown.
  bool get ready;

  /// Whether this viewer left the record (this device's owner cookie, or the
  /// signed-in account).
  bool owns(RecordKind kind, int id);
}

/// `useRecordAccess()` for one open 챌린지 hub.
///
/// Asked when the hub opens: with the member token when signed in, so the
/// records left as a member count too. When that call fails (the token cannot
/// be verified — expired on the trail, auth server down — and the server
/// refuses instead of answering as a guest), it is asked again without the
/// token, for what this device's cookie left. [reload] asks again after a
/// record was made.
///
/// No write waits for this call: on Android and iOS the owner cookie
/// (`oreum_record_owner_v1`) is made on the device and goes out with the
/// first request (RecordOwnerCookieJar), and on the web build the browser
/// keeps the server's. As on the web, the call only tells which records are
/// the viewer's.
///
/// Unlike the web hook, an answer is kept while it is asked again and when
/// asking again fails (as `Fetch` keeps its list), so a reload does not flip
/// the page back to 출발 인증 and drop the measured position. A change of
/// account drops it ([identityChanged]).
class RecordAccessStore extends ChangeNotifier implements RecordPermissions {
  RecordAccessStore(this._api) {
    reload();
  }

  final ApiClient _api;
  RecordAccess? _data;
  Map<RecordKind, Set<int>> _ids = const {};

  /// Sessions the server answered a 출발 인증 with, until the next answer
  /// lists them ([startedHere]).
  final _started = <int>{};
  int _gen = 0;
  Future<void> _pending = Future.value();
  bool _disposed = false;

  /// The last answer (null: none yet, or it could not be had). The screens
  /// ask [ready] and [owns]; this is for tests.
  @visibleForTesting
  RecordAccess? get data => _data;

  @override
  bool get ready => _data != null;

  @override
  bool owns(RecordKind kind, int id) =>
      (_ids[kind]?.contains(id) ?? false) ||
      (kind == RecordKind.sessions && _started.contains(id));

  /// Asks again — after a record was made.
  Future<void> reload() => _pending = _load(++_gen);

  /// Completes when the call in flight has been answered or has failed (at
  /// once when none is). No screen waits for it; this is for tests.
  @visibleForTesting
  Future<void> get settled => _pending;

  /// The signed-in account changed: the answer held was the previous
  /// viewer's. Dropped and asked again.
  void identityChanged() {
    _data = null;
    _ids = const {};
    _notify();
    reload();
  }

  /// [id] is the session the server just answered this client's 출발 인증
  /// with — created for it (201), or its own one already in progress (409,
  /// src/server.ts ownActiveSession): either way this client's own. Counted
  /// as owned until the next answer arrives, so the page moves on to 도착
  /// 인증 at once, also when asking again fails.
  void startedHere(int id) {
    if (_started.add(id)) _notify();
  }

  Future<void> _load(int gen) async {
    RecordAccess? got;
    try {
      got = await _fetch();
    } catch (_) {
      got = null;
    }
    if (gen != _gen || _disposed || got == null) return;
    _data = got;
    _ids = {for (final kind in RecordKind.values) kind: got.ids(kind)};
    _started.clear();
    _notify();
  }

  Future<RecordAccess?> _fetch() async {
    final token = await _api.bearer?.call();
    if (token != null && token.isNotEmpty) {
      try {
        return RecordAccess.of(await _get({'Authorization': 'Bearer $token'}));
      } on ApiException {
        // Not answered as a member: what this device's cookie left.
      }
    }
    return RecordAccess.of(await _get(null));
  }

  Future<dynamic> _get(Map<String, String>? headers) =>
      _api.get('/records/access', headers: headers, auth: ApiAuth.none);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// canContinue (client/lib/record-access.ts) — a challenge whose 도착 · 날씨
/// 증빙 this viewer may still send: one they started, or a legacy one (no
/// author stored) that started today in Jeju and is still in progress. The
/// server's rule is the same (src/server.ts mayContinue).
bool canContinue(RecordPermissions access, ChSession s, {DateTime? now}) {
  if (access.owns(RecordKind.sessions, s.id)) return true;
  final start = s.start;
  if (!s.legacy || s.status != 'active' || start == null) return false;
  final stamp = Kst.stamp(start.at);
  return stamp.length >= 10 && stamp.substring(0, 10) == Kst.today(now);
}
