/// 미리 깨우기 (client/lib/warmup.ts) — at start the app calls the server's
/// functions once each (index · member · ai, `GET /api/warm` …) so a new
/// instance spends its start-up, shared DB preparation and DB connection
/// (2 s or so) while the intro splash (3 s, lib/app/intro_splash.dart) is
/// showing, not on the first community / save / sign-in / AI request.
///
/// The result is not used and a failure does nothing: every screen still
/// prepares itself as before. The server keeps an idle connection for
/// 4 minutes, so one device sends this at most once in 4 minutes.
library;

import 'package:shared_preferences/shared_preferences.dart';

import 'api/api_client.dart';

class ServerWarmUp {
  ServerWarmUp(
    this._api, {
    SharedPreferences? prefs,
    this.paths = warmPaths,
    DateTime Function()? clock,
  }) : _prefs = prefs,
       _now = clock ?? DateTime.now;

  /// WARM_PATHS.
  static const warmPaths = ['/warm', '/member/warm', '/agent/warm'];

  /// The AI function's path — left out where the app does not call the AI
  /// function at all ([pathsFor]).
  static const agentPath = '/agent/warm';

  /// KEY — the time of the last warm-up (epoch ms as text).
  static const prefKey = 'oreum-warm-at';

  /// EVERY_MS.
  static const every = Duration(minutes: 4);

  /// [warmPaths], without the AI function when [agent] is false.
  static List<String> pathsFor({required bool agent}) => [
    for (final p in warmPaths)
      if (agent || p != agentPath) p,
  ];

  final ApiClient _api;
  final SharedPreferences? _prefs;
  final DateTime Function() _now;
  final List<String> paths;
  Future<void>? _inflight;

  /// warmServers — wakes the functions at the same time. Ends at once when
  /// one was sent in the last 4 minutes; calls made while one is under way
  /// share it. Never throws; callers do not wait for it.
  Future<void> run() {
    final inflight = _inflight;
    if (inflight != null) return inflight;
    final now = _now().millisecondsSinceEpoch;
    try {
      final last = num.tryParse(_prefs?.getString(prefKey) ?? '') ?? 0;
      if (now - last >= 0 && now - last < every.inMilliseconds) {
        return Future.value();
      }
      // Not awaited: the in-memory value is updated at once.
      _prefs?.setString(prefKey, '$now').catchError((_) => false);
    } catch (_) {
      // Blocked storage: the warm-up is still sent.
    }
    final sent = Future.wait([for (final p in paths) _wake(p)]).then((_) {});
    return _inflight = sent.whenComplete(() {
      _inflight = null;
    });
  }

  /// One GET without the member's Bearer token (the web sends a bare
  /// fetch); any answer or failure is fine.
  Future<void> _wake(String path) async {
    try {
      await _api.requestRaw('GET', path, auth: ApiAuth.none);
    } catch (_) {}
  }
}
