import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/member.dart';
import 'supabase_bootstrap.dart';

/// Sign-in state (client/lib/auth.ts `state`).
@immutable
class AuthSnapshot {
  const AuthSnapshot({
    this.session,
    this.loading = false,
    this.recovery = false,
    this.linkError = false,
  });

  final Session? session;

  /// Until the first auth event after start-up.
  final bool loading;

  /// A password-reset link was opened: the account screen asks for a new
  /// password.
  final bool recovery;

  /// The confirmation / social link came back with an error.
  final bool linkError;

  String? get userId => session?.user.id;
  bool get signedIn => session != null;

  AuthSnapshot copyWith({
    Session? session,
    bool clearSession = false,
    bool? loading,
    bool? recovery,
    bool? linkError,
  }) => AuthSnapshot(
    session: clearSession ? null : session ?? this.session,
    loading: loading ?? this.loading,
    recovery: recovery ?? this.recovery,
    linkError: linkError ?? this.linkError,
  );
}

/// Called with the previous and the new member id whenever the signed-in
/// account changes (sign-in, sign-out, switch). Member stores clear their
/// state when `previous != null` (store.ts subscribeAuth).
typedef UserChanged = void Function(String? previous, String? next);

/// What Supabase says about the signed-in member after the delete request
/// was refused with 401 ([AuthController.accountGone]).
enum AccountGone {
  /// There is no such member: an earlier request deleted the account.
  gone,

  /// The member exists; only this device's session was ended.
  sessionEnded,

  /// Neither: the member is there, or nothing could be learnt.
  no,
}

/// Account-form modes (AccountPage.tsx).
enum AccountMode { login, signup, reset, verify }

/// Supabase session holder plus the e-mail flows used by the account screen.
/// Works without Supabase ([auth] null — tests, or before initialisation):
/// signed out, not loading.
class AuthController extends ChangeNotifier {
  AuthController(
    this.auth, {
    Uri? launchUri,
    Future<void> Function()? removeStoredSession,
  }) : _removeStoredSession = removeStoredSession ?? removeStoredSignIn {
    final link = launchUri ?? AuthRedirectStartup.initial;
    final failed = link != null && AuthRedirect.isFailure(link);
    _state = AuthSnapshot(
      session: auth?.currentSession,
      loading: false,
      linkError: failed,
    );
    _owner = _state.userId;
    _sub = auth?.onAuthStateChange.listen(
      _onAuth,
      onError: (_) {
        _state = _state.copyWith(
          loading: false,
          linkError: _state.session == null,
        );
        _notify();
      },
    );
  }

  /// The Supabase auth client (null when not initialised).
  final GoTrueClient? auth;

  /// Deletes the sign-in kept on this device ([forgetSession]'s fallback).
  final Future<void> Function() _removeStoredSession;

  late AuthSnapshot _state;
  String? _owner;
  StreamSubscription<AuthState>? _sub;
  final _userChanged = <UserChanged>{};
  bool _disposed = false;

  AuthSnapshot get state => _state;
  Session? get session => _state.session;
  String? get userId => _state.userId;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _onAuth(AuthState event) {
    final s = event.session;
    _state = AuthSnapshot(
      session: s,
      loading: false,
      linkError: s != null ? false : _state.linkError,
      recovery:
          event.event == AuthChangeEvent.passwordRecovery ||
          (event.event != AuthChangeEvent.signedOut && _state.recovery),
    );
    final next = s?.user.id;
    if (next != _owner) {
      final prev = _owner;
      _owner = next;
      for (final f in [..._userChanged]) {
        f(prev, next);
      }
    }
    _notify();
  }

  /// Subscribe to account changes; returns the unsubscribe function.
  VoidCallback onUserChanged(UserChanged f) {
    _userChanged.add(f);
    return () => _userChanged.remove(f);
  }

  void finishRecovery() {
    _state = _state.copyWith(recovery: false);
    _notify();
  }

  /// The access token for the API client's Bearer hook — refreshed when
  /// expired; null when signed out.
  Future<String?> accessToken() async {
    final a = auth;
    if (a == null || a.currentSession == null) return null;
    try {
      return (await a.getSession())?.accessToken;
    } catch (_) {
      return a.currentSession?.accessToken;
    }
  }

  GoTrueClient get _auth {
    final a = auth;
    if (a == null) throw AuthException('Supabase is not initialised');
    return a;
  }

  /// signInWithPassword (login mode).
  Future<void> signInWithPassword(String email, String password) =>
      _auth.signInWithPassword(email: email.trim(), password: password);

  /// signUp with the profile metadata. Returns true when a session came back
  /// at once; false when the e-mail code must be entered (verify step).
  Future<bool> signUp(
    String email,
    String password,
    ProfileFields profile,
  ) async {
    final res = await _auth.signUp(
      email: email.trim(),
      password: password,
      emailRedirectTo: AuthRedirect.url,
      data: signupProfileMetadata(profile),
    );
    return res.session != null;
  }

  /// verifyOtp({type:'email'}) — the 6–10 digit code from the e-mail.
  Future<void> verifyEmailCode(String email, String token) => _auth.verifyOTP(
    email: email.trim(),
    token: token.trim(),
    type: OtpType.email,
  );

  /// Sends the sign-up code again (60 s cooldown in the UI).
  Future<void> resendSignup(String email) => _auth.resend(
    type: OtpType.signup,
    email: email.trim(),
    emailRedirectTo: AuthRedirect.url,
  );

  Future<void> resetPasswordForEmail(String email) =>
      _auth.resetPasswordForEmail(email.trim(), redirectTo: AuthRedirect.url);

  /// New password after a recovery link (then [finishRecovery]).
  Future<void> updatePassword(String password) async {
    await _auth.updateUser(UserAttributes(password: password));
    finishRecovery();
  }

  Future<void> signOut() => _auth.signOut();

  /// forgetSession (client/lib/auth.ts) — removes this device's sign-in
  /// only, for when the server has no session left to end (after 회원 탈퇴).
  /// Never throws. A local-scope sign-out drops the SDK's session and tells
  /// the listeners first and asks Supabase afterwards; when that does not
  /// finish (no answer from Supabase, storage failure) the stored sign-in is
  /// deleted directly and the state is set to signed out here, with the same
  /// account-change notice a normal sign-out gives the member stores.
  Future<void> forgetSession() async {
    final a = auth;
    if (a == null) return;
    try {
      await a.signOut(scope: SignOutScope.local);
    } catch (_) {
      try {
        await _removeStoredSession();
      } catch (_) {
        // 저장소 접근 불가
      }
    }
    if (_state.session == null && _owner == null) return;
    _state = const AuthSnapshot();
    final previous = _owner;
    _owner = null;
    if (previous != null) {
      for (final f in [..._userChanged]) {
        f(previous, null);
      }
    }
    _notify();
  }

  /// accountGone (client/features/auth/AccountDelete.tsx) — after a 401 on
  /// the delete request: was the account already deleted by an earlier
  /// request whose answer was lost? Supabase is asked for the member with
  /// the session's token (refreshed first when it ran out, as the web SDK's
  /// getUser does) and answers one of three things:
  ///
  /// - [AccountGone.gone] — 401 · 403 · 404: there is no such member.
  /// - [AccountGone.sessionEnded] — `session_not_found`: the member exists
  ///   and only this sign-in was ended (signed out on another device).
  ///   supabase-js reads that code as "no session" (AuthSessionMissingError,
  ///   status 400), so the web does not count it as gone and only drops the
  ///   browser's sign-in; the Dart SDK passes the 403 on, so the code is
  ///   looked at here.
  /// - [AccountGone.no] — the member is there, there is no session, the
  ///   connection failed, or any other answer.
  ///
  /// Nothing is changed here: the caller decides what to do with the answer.
  Future<AccountGone> accountGone() async {
    final a = auth;
    if (a == null) return AccountGone.no;
    try {
      final session = await a.getSession();
      if (session == null) return AccountGone.no;
      await a.getUser(session.accessToken);
      return AccountGone.no;
    } on AuthException catch (e) {
      if (e.code == ErrorCode.sessionNotFound.code) {
        return AccountGone.sessionEnded;
      }
      return const {'401', '403', '404'}.contains(e.statusCode)
          ? AccountGone.gone
          : AccountGone.no;
    } catch (_) {
      return AccountGone.no;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    super.dispose();
  }
}

/// The sign-in the SDK keeps on this device: the storage
/// [SupabaseBootstrap.initialize] gives it — secure storage on devices, the
/// browser's localStorage under the same `sb-<project>-auth-token` key on
/// Flutter web (auth.ts forgetSession removes the keys with that prefix).
Future<void> removeStoredSignIn() async {
  if (!kIsWeb) return SecureSessionStorage().removePersistedSession();
  final storage = SharedPreferencesLocalStorage(
    persistSessionKey: SecureSessionStorage.key,
  );
  await storage.initialize();
  await storage.removePersistedSession();
}

/// AccountPage.tsx error copy (i18n keys) for a Supabase error [code].
String accountErrorMessage(String? code, AccountMode mode) => switch (code) {
  'otp_expired' => '인증코드가 만료됐거나 올바르지 않습니다. 새 코드를 요청해 주세요.',
  'unexpected_failure' => '인증 메일을 발송하지 못했습니다. 메일 서비스 설정을 확인해 주세요.',
  'invalid_credentials' => '이메일 또는 비밀번호를 확인해 주세요.',
  'email_not_confirmed' => '이메일 인증을 먼저 완료해 주세요.',
  'over_email_send_rate_limit' => '메일 발송 요청이 많습니다. 잠시 후 다시 시도해 주세요.',
  'email_address_not_authorized' => '현재 회원가입 메일 발송을 준비 중입니다. 잠시 후 다시 이용해 주세요.',
  'weak_password' => '더 안전한 비밀번호를 사용해 주세요.',
  _ =>
    mode == AccountMode.signup || mode == AccountMode.reset
        ? '메일 발송 또는 회원가입을 완료하지 못했습니다. 잠시 후 다시 시도해 주세요.'
        : '요청을 완료하지 못했습니다. 다시 시도해 주세요.',
};

/// The error code of a Supabase failure (AuthException.code).
String? authErrorCode(Object e) => e is AuthException ? e.code : null;
