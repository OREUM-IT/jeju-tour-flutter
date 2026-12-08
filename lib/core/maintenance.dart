/// 점검 모드 (src/shared/maintenance.ts · client/lib/maintenance.ts).
///
/// The server blocks every write with `503 {code:'MAINTENANCE'}` by itself
/// (src/maintenance.ts) and [ApiClient] shows that message. Sign-up and
/// sign-in go from the app straight to Supabase, so the app asks
/// `GET /api/maintenance` — at start, when it comes back to the foreground,
/// and right before each account action — and refuses to start them while
/// it is on. Every page starts with the notice strip while it is on
/// (lib/app/shell.dart); a screen reader is told once, when it turns on
/// (lib/app/app.dart).
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../data/providers.dart' show apiClientProvider;
import 'api/api_client.dart';

/// MAINTENANCE_CODE — the `code` of the server's 503 envelope. Nothing in
/// the app looks at it (a refused write shows the envelope's message like
/// any other failure); the tests build the server's answer with it.
@visibleForTesting
const maintenanceCode = 'MAINTENANCE';

/// MAINTENANCE_MESSAGE — verbatim: the notice strip, the account screen's
/// error and the server's 503 `message` are the same sentence.
const maintenanceMessage =
    '서비스 점검 중이에요. 보기는 그대로 되고, 가입 · 로그인 · 저장은 점검이 끝난 뒤(약 20분) 다시 해 주세요.';

/// MAINTENANCE_MESSAGE_EN — the fixed second line of the notice strip.
const maintenanceMessageEn =
    'Scheduled maintenance (about 20 min): browsing works; sign-up, sign-in '
    'and saving are paused.';

/// Whether the service is in maintenance, as last answered by the server.
/// Off until the first answer; an answer that is missing or odd keeps the
/// last known value (client/lib/maintenance.ts checkMaintenance).
class MaintenanceNotifier extends ChangeNotifier with WidgetsBindingObserver {
  MaintenanceNotifier(this._api);

  final ApiClient _api;

  /// TIMEOUT_MS.
  static const timeout = Duration(milliseconds: 4000);

  /// WEB_CHECK_DELAY_MS — the web build asks a little after start so the
  /// request does not overlap the first screen's own (places, weather).
  static const webCheckDelay = Duration(milliseconds: 1000);

  bool _on = false;
  bool _installed = false;
  bool _observing = false;
  bool _disposed = false;
  Timer? _delayed;

  /// maintenanceOn — the last known value, without asking.
  bool get on => _on;

  void _set(bool on) {
    if (_disposed || on == _on) return;
    _on = on;
    notifyListeners();
  }

  /// checkMaintenance / maintenanceNow — asks the server and returns whether
  /// maintenance is on now. Only a 2xx answer with a boolean `data.on`
  /// changes the value; offline, a timeout, another status or another shape
  /// leave it as it was. Never throws.
  Future<bool> check() async {
    try {
      final r = await _api.requestRaw(
        'GET',
        '/maintenance',
        auth: ApiAuth.none,
        timeout: timeout,
      );
      if (r.status >= 200 && r.status < 300) {
        final body = jsonDecode(utf8.decode(r.bytes));
        final data = body is Map ? body['data'] : null;
        final on = data is Map ? data['on'] : null;
        if (on is bool) _set(on);
      }
    } catch (_) {
      // Offline · timeout · not JSON: the last known value.
    }
    return _on;
  }

  /// installAppMaintenance — once per app start. The app asks at once and
  /// again every time it comes back to the foreground (Capacitor 'resume');
  /// the web build asks once, [webCheckDelay] after start.
  void install({bool web = kIsWeb}) {
    if (_installed || _disposed) return;
    _installed = true;
    if (web) {
      _delayed = Timer(webCheckDelay, () => unawaited(check()));
      return;
    }
    unawaited(check());
    WidgetsBinding.instance.addObserver(this);
    _observing = true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(check());
  }

  @override
  void dispose() {
    _disposed = true;
    _delayed?.cancel();
    if (_observing) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

/// The app's one maintenance state: the notice strip and the start-up
/// layer's announcement watch `on`, the account actions await `check()`.
final maintenanceProvider = ChangeNotifierProvider<MaintenanceNotifier>(
  (ref) => MaintenanceNotifier(ref.watch(apiClientProvider)),
);
