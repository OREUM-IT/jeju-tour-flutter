/// Requests of the 챌린지 · 단독 인증 · 자전거 스탬프 screens.
library;

import 'package:flutter/widgets.dart';

import '../../core/api/api_client.dart';

/// A response read as an envelope even when it failed — 409/422 bodies carry
/// the checks / the existing session in `data`.
class Outcome {
  const Outcome({required this.ok, this.status, this.message, this.data});
  final bool ok;
  final int? status;
  final String? message;
  final Object? data;
}

/// POST [path] and return the envelope; network/timeout errors throw.
///
/// Sent without the member token, as the web's plain `fetch` does for 출발 ·
/// 도착 인증 (ChallengePage.tsx), 정상 인증 (CertPage.tsx) and bike stamps
/// (BikeHub.tsx): the author of these records is the owner cookie alone. A
/// request that carries a token the server cannot verify is refused (401 ·
/// 503, src/record-access.ts recordActor) instead of being taken as a guest,
/// and an expired login must not block an arrival proof on the trail.
Future<Outcome> postOutcome(ApiClient api, String path, Object body) async {
  try {
    final env = await api.requestEnvelope(
      'POST',
      path,
      body: body,
      auth: ApiAuth.none,
    );
    return Outcome(
      ok: true,
      status: 200,
      message: env['message'] is String ? env['message'] as String : null,
      data: env['data'],
    );
  } on ApiException catch (e) {
    if (e.failure != ApiFailure.server) rethrow;
    return Outcome(
      ok: false,
      status: e.status,
      message: e.message,
      data: e.data,
    );
  }
}

/// Relative '/api/…' photo URLs → absolute against the API origin.
String? apiUrl(ApiClient api, String? rel) {
  if (rel == null || rel.isEmpty) return null;
  return api.baseUri.resolve(rel).toString();
}

/// A tiny `useFetch` — load, keep the last data, reload on demand.
class Fetch<T> extends ChangeNotifier {
  Fetch(this._load, {bool enabled = true}) {
    if (enabled) reload();
  }
  final Future<T> Function() _load;
  T? data;
  Object? error;
  bool loading = false;
  int _gen = 0;
  bool _disposed = false;

  String get errorMessage =>
      error is ApiException ? (error as ApiException).message : '요청 실패';

  Future<void> reload() async {
    final g = ++_gen;
    loading = true;
    error = null;
    _notify();
    try {
      final v = await _load();
      if (g != _gen) return;
      data = v;
    } catch (e) {
      if (g == _gen) error = e;
    } finally {
      if (g == _gen) {
        loading = false;
        _notify();
      }
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
