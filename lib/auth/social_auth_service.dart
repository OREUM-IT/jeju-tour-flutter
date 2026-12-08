import 'dart:async';
import 'dart:convert';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api/api_config.dart';
import '../core/maintenance.dart' show maintenanceMessage;
import '../data/config_repository.dart';
import 'auth_controller.dart';
import 'social_auth.dart';
import 'supabase_bootstrap.dart';

/// [SocialAuthBackend] over the Supabase SDK. Custom providers
/// (`custom:naver`, `custom:line*`) go through `OAuthProvider('custom:…')`,
/// which the SDK sends unchanged (the PKCE verifier is stored by the SDK, so
/// the callback exchange works for them too).
class GoTrueSocialBackend implements SocialAuthBackend {
  GoTrueSocialBackend(this.auth);
  final GoTrueClient auth;

  @override
  Future<SocialUser?> verifiedUser() async {
    final user = (await auth.getUser()).user;
    if (user == null) return null;
    return (
      id: user.id,
      identities: [
        for (final i in user.identities ?? const <UserIdentity>[]) i.provider,
      ],
    );
  }

  @override
  Future<String?> sessionUserId() async => auth.currentSession?.user.id;

  @override
  Future<String> signInUrl(
    SocialProvider provider, {
    required String redirectTo,
    required Map<String, String> queryParams,
  }) async {
    final res = await auth.getOAuthSignInUrl(
      provider: OAuthProvider(provider.id),
      redirectTo: redirectTo,
      queryParams: queryParams,
    );
    return res.url;
  }

  @override
  Future<String> linkUrl(
    SocialProvider provider, {
    required String redirectTo,
    required Map<String, String> queryParams,
  }) async {
    try {
      final res = await auth.getLinkIdentityUrl(
        OAuthProvider(provider.id),
        redirectTo: redirectTo,
        queryParams: queryParams,
      );
      return res.url;
    } on AuthException catch (e) {
      throw SocialAuthException(e.code ?? e.message);
    }
  }
}

/// Opens a URL for the OAuth round trip.
typedef UrlOpener = Future<bool> Function(Uri url, SocialProvider provider);

Future<bool> _defaultOpen(Uri url, SocialProvider provider) {
  // Google refuses embedded web views: use the external browser on Android
  // (same rule as supabase_flutter).
  final external =
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      provider == SocialProvider.google;
  return launchUrl(
    url,
    mode: external
        ? LaunchMode.externalApplication
        : LaunchMode.platformDefault,
    webOnlyWindowName: '_self',
  );
}

/// Social sign-in / identity linking (client/features/auth/SocialAuth.tsx,
/// without the UI): which providers are on, starting an attempt (persisted
/// in prefs `oreum-social-attempt`, 30 min), and classifying the callback.
class SocialAuthService extends ChangeNotifier {
  SocialAuthService({
    required AuthController auth,
    SharedPreferences? prefs,
    ConfigRepository? config,
    SocialAuthBackend? backend,
    http.Client? client,
    UrlOpener? open,
    Stream<Uri>? links,
    DateTime Function()? clock,
    this.maintenanceNow,
    this.callbackWait = const Duration(seconds: 15),
  }) : _authController = auth,
       _prefs = prefs,
       _config = config,
       _backend =
           backend ??
           (auth.auth != null ? GoTrueSocialBackend(auth.auth!) : null),
       _client = client ?? http.Client(),
       _open = open ?? _defaultOpen,
       _now = clock ?? DateTime.now {
    _linkSub = links?.listen(handleLink);
    _offUserChanged = auth.onUserChanged(_memberChanged);
  }

  /// Listens to app links (native) for the callback.
  factory SocialAuthService.withAppLinks({
    required AuthController auth,
    SharedPreferences? prefs,
    ConfigRepository? config,
  }) => SocialAuthService(
    auth: auth,
    prefs: prefs,
    config: config,
    links: kIsWeb ? null : AppLinks().uriLinkStream,
  );

  final AuthController _authController;
  final SharedPreferences? _prefs;
  final ConfigRepository? _config;
  final SocialAuthBackend? _backend;
  final http.Client _client;
  final UrlOpener _open;
  final DateTime Function() _now;
  final Duration callbackWait;

  /// 점검 중인지 — asks the server again right before an attempt starts
  /// (client/lib/maintenance.ts maintenanceNow). Hooked up by the screen
  /// that offers the buttons (SocialAuthBlock); null = not asked.
  Future<bool> Function()? maintenanceNow;
  StreamSubscription<Uri>? _linkSub;
  late final VoidCallback _offUserChanged;
  bool _disposed = false;

  SocialSwitches _switches = const SocialSwitches();
  int _load = 0;
  SocialProvider? _busy;
  String _error = '';
  String _message = '';
  SocialReturn? _lastReturn;

  /// What the two sources have answered so far (the rules are there).
  SocialSwitches get switches => _switches;

  /// Which providers can be pressed right now ([on] for each). The screen
  /// reads [switches]; this is for tests.
  @visibleForTesting
  Map<SocialProvider, bool> get providers => _switches.enabled;

  /// SocialAuth.tsx on() — [provider] can be pressed.
  bool on(SocialProvider provider) => _switches.on(provider);

  /// SocialAuth.tsx waiting() — shown, but not pressable yet. The screen
  /// reads [switches]; this is for tests.
  @visibleForTesting
  bool waiting(SocialProvider provider) => _switches.waiting(provider);
  bool get settingsError => _switches.settingsError;
  SocialProvider? get busy => _busy;

  /// i18n keys for the last outcome.
  String get error => _error;
  String get message => _message;
  SocialReturn? get lastReturn => _lastReturn;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Drops the last outcome's sentences. On the web they are the state of
  /// one `<SocialAuth>` and go with it — the signed-in view and the sign-in
  /// form each have their own, and leaving the screen ends both. This
  /// service outlives the screens, so the sentences are dropped here when
  /// the account they were about is left ([_memberChanged]); the account
  /// screen also calls this after 로그아웃 and 회원 탈퇴.
  void clearMessages() {
    if (_error.isEmpty && _message.isEmpty) return;
    _error = '';
    _message = '';
    _notify();
  }

  /// The signed-in member left or was replaced by another — by 로그아웃 (the
  /// SDK says so before it asks Supabase, so also while that request runs
  /// or when it fails), 회원 탈퇴, or a sign-in the SDK ended by itself (a
  /// refresh token that was revoked). The web unmounts the signed-in view's
  /// `<SocialAuth>` then, and its sentences with it (AccountPage.tsx has one
  /// in each branch). The notice comes before the screens are rebuilt.
  ///
  /// Nobody → a member drops nothing: after a failed return the web shows
  /// its sentence again in the signed-in view (SocialAuth.tsx
  /// `callbackFailed`). Only the sentences go — a press that is running, the
  /// stored attempt and [lastReturn] stay, and a return that is being
  /// classified sets its sentence after this notice ([finishCallback]).
  void _memberChanged(String? previous, String? next) {
    if (previous == null) return;
    clearMessages();
  }

  /// A 점검 refusal is left from an earlier press: the error is that
  /// sentence and no attempt is running or waiting for its return.
  bool get hasStaleMaintenance =>
      _error == maintenanceMessage && _busy == null && readAttempt() == null;

  /// Drops a 점검 refusal left from an earlier press — called when the
  /// buttons are shown again (the web's `<SocialAuth>` starts without an
  /// error every time it is mounted). Only that sentence: the outcome of a
  /// return from the provider is classified here, possibly before the
  /// buttons exist, and must still be there when they appear. Nothing is
  /// dropped while an attempt is running or waiting for its return.
  void clearStaleMaintenance() {
    if (!hasStaleMaintenance) return;
    _error = '';
    _notify();
  }

  /// Asks both sources at the same time and takes each answer as it comes
  /// (SocialAuth.tsx): Supabase /auth/v1/settings (10 s) for Google · 카카오
  /// and /api/config for 네이버 · LINE. Until the settings answer Google ·
  /// 카카오 stay pressable; a settings failure sets [settingsError] (the UI
  /// offers '로그인 옵션 다시 불러오기', which calls this again). Completes when
  /// both have answered.
  Future<void> loadProviders() async {
    final load = ++_load;
    bool stale() => _disposed || load != _load;
    _switches = const SocialSwitches();
    _notify();
    Future<void> settings() async {
      try {
        final res = await _client
            .get(
              Uri.parse('${ApiConfig.supabaseUrl}/auth/v1/settings'),
              headers: {'apikey': ApiConfig.supabasePublishableKey},
            )
            .timeout(const Duration(seconds: 10));
        if (res.statusCode < 200 || res.statusCode >= 300) {
          throw StateError('HTTP ${res.statusCode}');
        }
        final body = jsonDecode(utf8.decode(res.bodyBytes));
        if (stale()) return;
        _switches = _switches.withSettings(body);
      } catch (_) {
        if (stale()) return;
        _switches = _switches.withSettingsError();
      }
      _notify();
    }

    // 서버 설정은 Supabase 답을 기다리지 않고 같이 묻는다 — 네이버 · LINE 은 이
    // 답만으로 켠다. Null = could not be read.
    Future<void> config() async {
      final answer = await _config?.getOrNull();
      if (stale()) return;
      _switches = _switches.withConfig(answer);
      _notify();
    }

    await Future.wait([settings(), config()]);
  }

  /// The pending attempt (null when none or expired).
  SocialAttempt? readAttempt() {
    try {
      return SocialAttempt.decode(
        _prefs?.getString(SocialAttempt.prefKey),
        now: _now(),
      );
    } catch (_) {
      return null;
    }
  }

  void _clearAttempt() {
    try {
      _prefs?.remove(SocialAttempt.prefKey);
    } catch (_) {}
  }

  /// Starts sign-in (signed out) or linking (signed in) with [provider] and
  /// opens the provider page. Ignored while busy or when the provider is off.
  Future<void> start(SocialProvider provider, {bool disabled = false}) async {
    if (disabled || _busy != null || !on(provider)) return;
    final backend = _backend;
    _busy = provider;
    _error = '';
    _message = '';
    _notify();
    // 점검 중에는 소셜 가입 · 로그인을 막는다 (SocialAuth.tsx start).
    if (await maintenanceNow?.call() ?? false) {
      _error = maintenanceMessage;
      _busy = null;
      _notify();
      return;
    }
    try {
      if (backend == null) throw const SocialAuthException('not_ready');
      final attempt = SocialAttempt(
        provider: provider,
        owner: _authController.userId,
        startedAt: _now().millisecondsSinceEpoch,
      );
      await _prefs?.setString(SocialAttempt.prefKey, attempt.encode());
      final url = await beginSocialAuth(
        backend,
        provider,
        attempt.owner,
        AuthRedirect.url,
      );
      final opened = await _open(Uri.parse(url), provider);
      if (!opened) throw const SocialAuthException('launch_failed');
      // Busy stays set on the web (the page navigates away); on devices the
      // browser returns through the deep link.
      if (!kIsWeb) {
        _busy = null;
        _notify();
      }
    } catch (e) {
      _clearAttempt();
      final code = e is SocialAuthException
          ? e.code
          : e is AuthException
          ? (e.code ?? e.message)
          : null;
      _error = SocialAuthMessages.forStartError(code);
      _busy = null;
      _notify();
    }
  }

  /// Handles an incoming link; non-callback links are ignored.
  Future<void> handleLink(Uri uri) async {
    if (!AuthRedirect.isCallback(uri)) return;
    await finishCallback(failed: AuthRedirect.isFailure(uri));
  }

  /// Classifies the return from the provider (SocialAuth.tsx finish()). The
  /// SDK exchanges the code itself; this waits for that auth event, then
  /// checks the user with the server.
  Future<SocialReturn?> finishCallback({bool failed = false}) async {
    final attempt = readAttempt();
    if (attempt == null) {
      if (failed) {
        _error = SocialAuthMessages.failed;
        _notify();
      }
      return null;
    }
    SocialReturn result;
    try {
      if (failed) throw const SocialAuthException('oauth_failed');
      final backend = _backend;
      if (backend == null) throw const SocialAuthException('not_ready');
      Future<SocialReturn> check() async {
        final user = await backend.verifiedUser();
        return socialReturnResult(attempt, user?.id, user?.identities);
      }

      // The SDK may already have exchanged the code (web start-up); if not,
      // wait for its auth event and check again.
      result = _authController.userId != null
          ? await check().catchError((_) => SocialReturn.failed)
          : SocialReturn.failed;
      if (result == SocialReturn.failed) {
        await _waitForAuthEvent();
        result = await check();
      }
    } catch (_) {
      result = SocialReturn.failed;
    } finally {
      _clearAttempt();
    }
    _lastReturn = result;
    if (result == SocialReturn.mismatch || result == SocialReturn.failed) {
      _error = SocialAuthMessages.forReturn(result);
    } else {
      _message = SocialAuthMessages.forReturn(result);
    }
    _busy = null;
    _notify();
    return result;
  }

  /// Waits for the next auth state change (the SDK's code exchange), at most
  /// [callbackWait].
  Future<void> _waitForAuthEvent() async {
    final c = Completer<void>();
    void done() {
      if (!c.isCompleted) c.complete();
    }

    _authController.addListener(done);
    try {
      await c.future.timeout(callbackWait, onTimeout: () {});
    } finally {
      _authController.removeListener(done);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _linkSub?.cancel();
    _offUserChanged();
    _client.close();
    super.dispose();
  }
}
