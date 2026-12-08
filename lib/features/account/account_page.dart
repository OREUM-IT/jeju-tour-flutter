/// 로그인 · 회원가입 · 내 계정 (client/features/auth/AccountPage.tsx).
///
/// Signed out: login / 2-step sign-up (account info with the required
/// 만 14세 · 개인정보처리방침 consent → e-mail code) / e-mail verification /
/// password reset, and the password-recovery form after a reset link.
/// Signed in: e-mail, 내 여행 sync status, social linking, the member
/// profile, AI history, 내 여행 보기, 로그아웃 and 회원 탈퇴.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/intents.dart';
import '../../app/menus.dart';
import '../../auth/account_return.dart';
import '../../auth/auth_controller.dart';
import '../../auth/auth_providers.dart';
import '../../auth/social_auth_service.dart';
import '../../auth/supabase_bootstrap.dart';
import '../../core/maintenance.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../models/member.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/containers.dart';
import '../../ui/feedback.dart';
import '../questionnaire/entry.dart' show AgentHistoryEntry;
import '../../app/saved_plans.dart';
import 'account_delete.dart';
import 'form_kit.dart';
import 'member_profile_form.dart';
import 'privacy_consent.dart';
import 'profile_fields.dart';
import 'social_auth_block.dart';

/// The e-mail of a sign-up waiting for its code (sessionStorage
/// 'oreum-pending-signup' on the web; prefs with a 1-hour TTL here so the
/// step survives the trip to the mail app).
class PendingSignup {
  PendingSignup(this._prefs, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;
  static const key = 'oreum-pending-signup';
  static const ttl = Duration(hours: 1);
  final SharedPreferences? _prefs;
  final DateTime Function() _now;

  String read() {
    try {
      final raw = _prefs?.getString(key);
      if (raw == null) return '';
      final v = jsonDecode(raw);
      if (v is! Map || v['email'] is! String || v['at'] is! num) return '';
      final age = _now().millisecondsSinceEpoch - (v['at'] as num);
      return age >= 0 && age < ttl.inMilliseconds ? v['email'] as String : '';
    } catch (_) {
      return '';
    }
  }

  void remember(String email) {
    try {
      if (email.isEmpty) {
        _prefs?.remove(key);
      } else {
        _prefs?.setString(
          key,
          jsonEncode({'email': email, 'at': _now().millisecondsSinceEpoch}),
        );
      }
    } catch (_) {}
  }
}

/// An e-mail confirmation link opened the app (web): sign the member in to
/// their task once the session arrives.
bool _emailCallbackPending = () {
  try {
    final u = AuthRedirectStartup.initial;
    return u != null && AuthRedirect.isEmailSignIn(u);
  } catch (_) {
    return false;
  }
}();

class AccountPage extends ConsumerStatefulWidget {
  const AccountPage({super.key, this.returnTo});
  final AccountReturn? returnTo;

  @override
  ConsumerState<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends ConsumerState<AccountPage> {
  late final PendingSignup _pending = PendingSignup(
    ref.read(sharedPreferencesProvider),
  );
  late AccountMode _mode;
  late bool _signupPending;
  bool _signupComplete = false;
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _token = TextEditingController();
  final _emailFocus = FocusNode();
  bool _showPassword = false;
  bool _busy = false;
  int _cooldown = 0;
  Timer? _timer;
  String _message = '';
  String _error = '';
  ProfileFields _profile = ProfileFields.empty;

  /// 만 14세 이상 · 개인정보처리방침 동의 — required in e-mail sign-up step 1
  /// (legal/privacy.html 9항). As on the web it is the screen's state: it
  /// stays as set while the screen is open (mode changes, the code step,
  /// signing out) and starts unticked when the screen is opened again.
  bool _agreed = false;

  /// A sign-up was refused because the box is not ticked.
  bool _agreeMissing = false;
  final _agreeFocus = FocusNode();
  String? _sessionUser;

  /// The social block's messages live in this service, not in the block
  /// (SocialAuth.tsx keeps them in component state, gone with the view):
  /// they are cleared when the account they were about is left. Read here
  /// because [_accountDeleted] may run after this screen is gone.
  late final SocialAuthService _social;

  bool get _verifying =>
      _mode == AccountMode.verify ||
      (_mode == AccountMode.signup && _signupPending);

  @override
  void initState() {
    super.initState();
    _social = ref.read(socialAuthProvider);
    final pending = _pending.read();
    _mode = pending.isNotEmpty ? AccountMode.signup : AccountMode.login;
    _signupPending = pending.isNotEmpty;
    _email.text = pending;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _token.dispose();
    _emailFocus.dispose();
    _agreeFocus.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cooldown = (_cooldown - 1).clamp(0, 60));
      if (_cooldown == 0) t.cancel();
    });
  }

  void _clearPasswords() {
    _password.clear();
    _confirm.clear();
    _showPassword = false;
  }

  AuthController get _auth => ref.read(authControllerProvider);
  void _signedIn() => ref.read(appIntentsProvider).signedIn();

  Future<void> _submit() async {
    if (_busy) return;
    final mode = _mode;
    final recovery = _auth.state.recovery;
    final newPassword =
        recovery || (_mode == AccountMode.signup && !_signupPending);
    setState(() {
      _error = '';
      _message = '';
    });
    final email = _email.text.trim();
    // The browser's `required` / minLength checks.
    if (!recovery && email.isEmpty) {
      _emailFocus.requestFocus();
      return;
    }
    if ((recovery || (_mode != AccountMode.reset && !_verifying)) &&
        _password.text.length < (newPassword ? 8 : 1)) {
      if (newPassword) {
        setState(() => _error = '비밀번호는 8자 이상 입력해 주세요.');
      }
      return;
    }
    if (_verifying && !recovery && _token.text.trim().length < 6) return;
    // The consent box is `required`: the browser does not submit, shows no
    // message of the page's own and moves the focus to the box, with its
    // own sentence at it (here '필수' under the box, PrivacyConsentCheck).
    if (!recovery &&
        _mode == AccountMode.signup &&
        !_signupPending &&
        !_agreed) {
      setState(() => _agreeMissing = true);
      _agreeFocus.requestFocus();
      final box = _agreeFocus.context;
      if (box != null) {
        unawaited(
          Scrollable.ensureVisible(
            box,
            alignment: .5,
            duration: const Duration(milliseconds: 200),
          ),
        );
      }
      return;
    }
    if (newPassword && _password.text != _confirm.text) {
      setState(() => _error = '비밀번호가 일치하지 않습니다.');
      return;
    }
    setState(() => _busy = true);
    // 점검 중에는 가입 · 로그인 · 비밀번호 변경을 막는다 — an account made while
    // the DB is being moved is not carried over. The server is asked again
    // here (AccountPage.tsx submit → maintenanceNow).
    final maintenance = await ref.read(maintenanceProvider).check();
    if (!mounted) return;
    if (maintenance) {
      setState(() {
        _error = maintenanceMessage;
        _busy = false;
      });
      return;
    }
    try {
      if (_verifying && !recovery) {
        await _auth.verifyEmailCode(email, _token.text);
        _pending.remember('');
        _signupComplete = true;
        _signupPending = false;
        _token.clear();
        _clearPasswords();
        _message = '이메일 인증과 회원가입이 완료됐어요.';
        _signedIn();
      } else if (recovery) {
        await _auth.updatePassword(_password.text);
        _clearPasswords();
        _message = '비밀번호를 변경했어요.';
      } else if (_mode == AccountMode.signup) {
        final check = validateProfile(_profile.toJson());
        if (check.error != null) {
          _error = profileErrorMessage(check.error!);
          return;
        }
        final session = await _auth.signUp(email, _password.text, check.data!);
        _clearPasswords();
        if (!session) {
          _pending.remember(email);
          _signupPending = true;
          _token.clear();
          _startCooldown();
        } else {
          _signupComplete = true;
          _pending.remember('');
        }
        _message = session ? '회원가입이 완료됐어요.' : '이메일로 보낸 인증코드를 입력해 주세요.';
        if (session) _signedIn();
      } else if (_mode == AccountMode.reset) {
        await _auth.resetPasswordForEmail(email);
        _message = '등록된 이메일이라면 비밀번호 재설정 안내가 발송됩니다.';
      } else {
        await _auth.signInWithPassword(email, _password.text);
        _clearPasswords();
        _signedIn();
      }
    } catch (e) {
      final code = authErrorCode(e);
      if (code == 'email_not_confirmed') {
        _pending.remember(email);
        _mode = AccountMode.signup;
        _signupPending = true;
        _clearPasswords();
      }
      _error = accountErrorMessage(code, mode);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    if (_email.text.trim().isEmpty) {
      _emailFocus.requestFocus();
      return;
    }
    if (_busy || _cooldown > 0) return;
    setState(() {
      _busy = true;
      _error = '';
      _message = '';
    });
    try {
      await _auth.resendSignup(_email.text);
      _startCooldown();
      _message = '이메일로 보낸 인증코드를 입력해 주세요.';
    } catch (_) {
      _startCooldown();
      _error = '인증 메일을 발송하지 못했습니다. 메일 서비스 설정을 확인해 주세요.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The member is still signed in on this device (the SDK's own answer;
  /// the controller's when there is no SDK).
  bool get _signedInHere {
    final auth = _auth;
    final sdk = auth.auth;
    return sdk != null ? sdk.currentSession != null : auth.session != null;
  }

  Future<void> _signOut() async {
    setState(() {
      _busy = true;
      _error = '';
    });
    var signedOut = true;
    try {
      await _auth.signOut();
    } catch (_) {
      // The Dart SDK removes this device's sign-in before it asks Supabase
      // to end the session, and passes on a failure of that request (other
      // than 401 · 403 · 404). The member is then signed out here all the
      // same and the sign-in form is shown: there is nothing to try again,
      // so no failure sentence. On the web a failed request keeps the member
      // signed in (auth-js signOut), and its sentence stands next to the
      // 로그아웃 button — that case is kept here for a sign-in that is still
      // there.
      signedOut = !_signedInHere;
    }
    if (signedOut) {
      _social.clearMessages();
      // The screen may have been left while Supabase was asked.
      if (mounted) {
        _signupComplete = false;
        _mode = AccountMode.login;
        _clearPasswords();
      }
    } else {
      _error = '로그아웃하지 못했습니다. 다시 시도해 주세요.';
    }
    if (mounted) setState(() => _busy = false);
  }

  /// AccountDelete onDeleted — the account is gone and this device's sign-in
  /// was removed: the sign-in form with the closing sentence.
  void _accountDeleted() {
    _social.clearMessages();
    if (!mounted) return;
    setState(() {
      _signupComplete = false;
      _mode = AccountMode.login;
      _clearPasswords();
      _email.clear();
      _error = '';
      _message = '회원 탈퇴가 완료됐어요. 그동안 이용해 주셔서 감사합니다.';
    });
  }

  void _switchMode(AccountMode m) => setState(() {
    _mode = m;
    _token.clear();
    _error = '';
    _message = '';
    _agreeMissing = false;
    _clearPasswords();
  });

  void _onSession(AuthSnapshot s) {
    final id = s.userId;
    if (id == _sessionUser) return;
    _sessionUser = id;
    if (id != null) {
      // A session arrived (any way): the pending sign-up is done.
      _pending.remember('');
      _signupPending = false;
      _profile = ProfileFields.empty;
      if (_emailCallbackPending && !s.loading && !s.recovery && !s.linkError) {
        _emailCallbackPending = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _signedIn();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final auth = ref.watch(authControllerProvider).state;
    _onSession(auth);
    if (auth.loading) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 64),
        child: StatusLine(
          context.t('로그인 상태 확인 중…'),
          center: true,
          style: OreumType.label.copyWith(color: k.fg),
        ),
      );
    }
    final session = auth.session;
    final recovery = auth.recovery;
    final returnTo = widget.returnTo ?? ref.read(accountReturnProvider).read();
    final savingCourse = returnTo == AccountReturn.courseSave;
    final creatingTheme = returnTo == AccountReturn.themeCreate;
    final intents = ref.read(appIntentsProvider);
    final wide = context.screen.sm;
    final title = _signupComplete
        ? '회원가입 완료'
        : recovery
        ? '비밀번호 재설정'
        : session != null
        ? '내 계정'
        : switch (_mode) {
            AccountMode.verify => '이메일 인증',
            AccountMode.signup => '회원가입',
            AccountMode.reset => '비밀번호 찾기',
            AccountMode.login => '로그인',
          };
    final children = <Widget>[
      PageHeader(
        kicker: context.t('오름잇 회원'),
        title: context.t(title),
        desc: context.t('같은 계정으로 로그인하면 다른 기기에서도 내 여행을 이어 볼 수 있어요.'),
      ),
      if (savingCourse && !recovery)
        _ContextBanner(
          title: context.t('로그인하면 만들던 일정으로 돌아갑니다.'),
          desc: context.t('담은 장소와 일정 이름은 그대로 유지돼요. 로그인 후 저장을 마쳐 주세요.'),
          action: context.t('일정으로 돌아가기'),
          onPressed: () => intents.openCourse(CourseTab.itinerary),
        ),
      if (creatingTheme && !recovery)
        _ContextBanner(
          title: context.t('로그인 후 나만의 테마를 만들 수 있어요.'),
          desc: context.t('테마는 내 계정에 비공개로 저장되며 다른 기기에서도 이어 볼 수 있어요.'),
          action: context.t(session != null ? '나만의 테마 만들기' : '테마로 돌아가기'),
          onPressed: session != null
              ? _signedIn
              : () => intents.go(AppView.theme),
        ),
      if (session == null && !recovery && _mode == AccountMode.signup)
        Semantics(
          liveRegion: true,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: k.fill,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.t(_signupPending ? '2단계 · 이메일 인증' : '1단계 · 계정 정보'),
                  style: OreumType.caption
                      .weight(FontWeight.w600)
                      .copyWith(color: k.fg),
                ),
                const SizedBox(height: 4),
                Text(
                  context.t('이메일로 받은 인증코드를 입력하면 회원가입이 완료됩니다.'),
                  style: OreumType.caption.copyWith(color: k.fgMuted),
                ),
              ],
            ),
          ),
        ),
      Container(
        padding: EdgeInsets.all(wide ? 24 : 20),
        decoration: BoxDecoration(
          color: k.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: k.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (session != null && !recovery)
              _signedInBody(context, session.user.id, session.user.email)
            else
              _form(context, recovery),
            if (session == null &&
                !recovery &&
                !_verifying &&
                _mode != AccountMode.reset) ...[
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.only(top: 20),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: k.line)),
                ),
                child: SocialAuthBlock(disabled: _busy, onSignedIn: _signedIn),
              ),
            ],
          ],
        ),
      ),
      if (session != null && !recovery)
        KeyedSubtree(
          key: ValueKey('agent-${session.user.id}'),
          child: const AgentHistoryEntry(),
        ),
      if (_error.isNotEmpty || (auth.linkError && session == null))
        NoteBox(
          context.t(
            _error.isNotEmpty ? _error : '인증 링크가 만료됐거나 유효하지 않습니다. 다시 요청해 주세요.',
          ),
          kind: NoticeKind.error,
        ),
      if (_message.isNotEmpty) NoteBox(context.t(_message)),
    ];
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 448),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: wide ? 48 : 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(height: 24),
                children[i],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _signedInBody(BuildContext context, String userId, String? email) {
    final k = context.tokens;
    final plans = ref.watch(savedPlansProvider);
    final intents = ref.read(appIntentsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          email == null || email.isEmpty ? context.t('회원 계정') : email,
          style: OreumType.label.weight(FontWeight.w600).copyWith(color: k.fg),
        ),
        const SizedBox(height: 16),
        Semantics(
          liveRegion: true,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: k.fill,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.t(
                    plans.loading
                        ? '저장한 코스를 동기화하는 중…'
                        : plans.error != null
                        ? '서버 연결을 확인해 주세요.'
                        : '내 여행 서버 연결 완료',
                  ),
                  style: OreumType.label
                      .weight(FontWeight.w600)
                      .copyWith(color: k.fg),
                ),
                if (!plans.loading && plans.error == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      context.t('내 계정의 저장된 코스 {n}개를 확인했어요.', {
                        'n': plans.plans.length,
                      }),
                      style: OreumType.caption.copyWith(color: k.fgMuted),
                    ),
                  ),
                if (plans.error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      context.t(plans.error!),
                      style: OreumType.caption.copyWith(color: k.danger),
                    ),
                  ),
                const SizedBox(height: 8),
                UnderlineButton(
                  label: context.t('동기화 다시 확인'),
                  minHeight: 40,
                  bold: true,
                  color: k.textPrimary,
                  onPressed: plans.loading ? null : plans.refresh,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        SocialAuthBlock(disabled: _busy, onSignedIn: _signedIn),
        const SizedBox(height: 16),
        MemberProfileForm(key: ValueKey(userId), userId: userId),
        const SizedBox(height: 16),
        OreumButton(
          block: true,
          onPressed: () => intents.go(AppView.saved),
          child: Text(context.t('내 여행 보기')),
        ),
        const SizedBox(height: 16),
        OreumButton(
          block: true,
          variant: ButtonVariant.soft,
          onPressed: _busy ? null : _signOut,
          child: Text(context.t('로그아웃')),
        ),
        const SizedBox(height: 16),
        AccountDelete(
          key: ValueKey('delete-$userId'),
          userId: userId,
          disabled: _busy,
          onDeleted: _accountDeleted,
        ),
      ],
    );
  }

  Widget _form(BuildContext context, bool recovery) {
    final k = context.tokens;
    final newPassword =
        recovery || (_mode == AccountMode.signup && !_signupPending);
    final submitLabel = _busy
        ? '처리 중…'
        : recovery
        ? '새 비밀번호 저장'
        : _verifying
        ? '인증하고 가입 완료'
        : _mode == AccountMode.signup
        ? '인증코드 받기'
        : _mode == AccountMode.reset
        ? '재설정 메일 받기'
        : '로그인';
    final muted = OreumType.caption.copyWith(color: k.fgMuted);
    final fields = <Widget>[
      if (!recovery)
        FieldBlock(
          label: context.t('이메일'),
          child: OreumField(
            key: const ValueKey('member-email'),
            controller: _email,
            focusNode: _emailFocus,
            enabled: !_busy,
            readOnly: _mode == AccountMode.signup && _signupPending,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            maxLength: 254,
            onChanged: (_) => _token.clear(),
          ),
        ),
      if (!recovery && _mode == AccountMode.signup && !_signupPending)
        ProfileFieldsForm(
          prefix: 'signup',
          value: _profile,
          enabled: !_busy,
          onChanged: (v) => setState(() => _profile = v),
        ),
      if (recovery || (_mode != AccountMode.reset && !_verifying))
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            FieldBlock(
              label: context.t('비밀번호'),
              child: OreumField(
                key: const ValueKey('member-password'),
                controller: _password,
                enabled: !_busy,
                obscureText: !_showPassword,
                maxLength: 128,
                autofillHints: [
                  newPassword
                      ? AutofillHints.newPassword
                      : AutofillHints.password,
                ],
                onSubmitted: (_) => _submit(),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: UnderlineButton(
                label: context.t(_showPassword ? '비밀번호 숨기기' : '비밀번호 보기'),
                minHeight: 40,
                color: k.fgMuted,
                onPressed: () => setState(() => _showPassword = !_showPassword),
              ),
            ),
          ],
        ),
      if (_verifying && !recovery) ...[
        Text(
          context.t('메일의 인증코드를 입력해 주세요. 메일이 없다면 스팸함을 확인하거나 다시 요청해 주세요.'),
          style: muted,
        ),
        FieldBlock(
          label: context.t('인증코드'),
          child: OreumField(
            key: const ValueKey('member-token'),
            controller: _token,
            enabled: !_busy,
            maxLength: 10,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onSubmitted: (_) => _submit(),
          ),
        ),
      ],
      if (newPassword) ...[
        FieldBlock(
          label: context.t('비밀번호 확인'),
          child: OreumField(
            key: const ValueKey('member-confirm'),
            controller: _confirm,
            enabled: !_busy,
            obscureText: !_showPassword,
            maxLength: 128,
            autofillHints: const [AutofillHints.newPassword],
          ),
        ),
        Text(context.t('비밀번호는 8자 이상 입력해 주세요.'), style: muted),
      ],
      if (!recovery && _mode == AccountMode.signup && !_signupPending)
        PrivacyConsentCheck(
          value: _agreed,
          enabled: !_busy,
          invalid: _agreeMissing,
          focusNode: _agreeFocus,
          onChanged: (v) => setState(() {
            _agreed = v;
            if (v) _agreeMissing = false;
          }),
        ),
      OreumButton(
        key: const ValueKey('member-submit'),
        block: true,
        onPressed: _busy ? null : _submit,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_busy) ...[
              const Spinner(color: Colors.white),
              const SizedBox(width: 6),
            ],
            Flexible(child: Text(context.t(submitLabel))),
          ],
        ),
      ),
    ];
    final links = <Widget>[
      if (_mode == AccountMode.signup && _signupPending && !recovery)
        SizedBox(
          width: double.infinity,
          child: UnderlineButton(
            label: context.t('이메일 주소 변경'),
            onPressed: _busy
                ? null
                : () => setState(() {
                    _pending.remember('');
                    _signupPending = false;
                    _token.clear();
                    _error = '';
                    _message = '';
                  }),
          ),
        ),
      if (_verifying && !recovery)
        SizedBox(
          width: double.infinity,
          child: UnderlineButton(
            key: const ValueKey('member-resend'),
            label: _cooldown > 0
                ? context.t('{n}초 후 다시 보내기', {'n': _cooldown})
                : context.t('인증코드 다시 보내기'),
            onPressed: _busy || _cooldown > 0 ? null : _resend,
          ),
        ),
      if (!recovery)
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 16,
          runSpacing: 4,
          children: [
            for (final m in AccountMode.values)
              if (m != _mode)
                UnderlineButton(
                  key: ValueKey('mode-${m.name}'),
                  label: context.t(switch (m) {
                    AccountMode.login => '로그인',
                    AccountMode.signup => '회원가입',
                    AccountMode.verify => '이메일 인증',
                    AccountMode.reset => '비밀번호 찾기',
                  }),
                  onPressed: _busy ? null : () => _switchMode(m),
                ),
          ],
        ),
    ];
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < fields.length; i++) ...[
            if (i > 0) const SizedBox(height: 16),
            fields[i],
          ],
          if (links.isNotEmpty) const SizedBox(height: 16),
          ...links,
        ],
      ),
    );
  }
}

class _ContextBanner extends StatelessWidget {
  const _ContextBanner({
    required this.title,
    required this.desc,
    required this.action,
    required this.onPressed,
  });
  final String title, desc, action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: k.primaryWeak,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: OreumType.label
                .weight(FontWeight.w600)
                .copyWith(color: k.fg),
          ),
          const SizedBox(height: 8),
          Text(desc, style: OreumType.caption.copyWith(color: k.fgMuted)),
          const SizedBox(height: 8),
          OreumButton(
            block: true,
            variant: ButtonVariant.secondary,
            onPressed: onPressed,
            child: Text(action),
          ),
        ],
      ),
    );
  }
}
