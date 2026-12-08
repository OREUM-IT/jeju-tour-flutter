/// 회원 탈퇴 (client/features/auth/AccountDelete.tsx) — the last thing in
/// 내 계정. Until it is pressed there is one small link; opened, it says what
/// is deleted and what stays, then asks for the agreement.
///
/// The server (src/member-account.ts, GET · DELETE /api/member/account)
/// deletes the account and the member's data. Afterwards only this device's
/// sign-in is removed — the server-side session went with the account.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/auth_controller.dart';
import '../../auth/auth_providers.dart';
import '../../core/api/api_client.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/feedback.dart';
import 'form_kit.dart';
import 'member_call.dart';

/// ACCOUNT_DELETE_CONFIRM (src/shared/member-account.ts) — sent with the
/// delete request so that a DELETE without a body never deletes an account.
const accountDeleteConfirm = 'delete-my-account';

/// AccountDeleteInfo — GET /api/member/account: what the screen shows before
/// the deletion.
@immutable
class AccountDeleteInfo {
  const AccountDeleteInfo({
    required this.canDelete,
    this.publicRecords = 0,
    this.communityPosts = 0,
  });

  /// The server reads `data` as it is typed; anything that is not that
  /// object is a failed read here.
  factory AccountDeleteInfo.fromJson(Object? json) {
    if (json is! Map) throw const FormatException('account info');
    int count(Object? v) => v is num && v.isFinite ? v.toInt() : 0;
    return AccountDeleteInfo(
      canDelete: json['canDelete'] == true,
      publicRecords: count(json['publicRecords']),
      communityPosts: count(json['communityPosts']),
    );
  }

  /// Whether the server's DB role can delete member accounts.
  final bool canDelete;

  /// Public records left with this account — 완봉 인증 · 챌린지 · 그린 경로 ·
  /// 자전거길 스탬프.
  final int publicRecords;

  /// Community posts + comments written with this account (not yet deleted).
  final int communityPosts;

  /// What stays unless the member chooses to delete it too.
  int get kept => publicRecords + communityPosts;
}

/// AccountError — the server answered the account call with a failure:
/// its `code` ('confirm_required', 'account_unavailable',
/// 'delete_unavailable', 'MAINTENANCE' …) and the HTTP status.
class AccountDeleteError implements Exception {
  const AccountDeleteError(this.code, this.status);
  final String code;
  final int status;

  @override
  String toString() => 'AccountDeleteError($code, $status)';
}

/// requestAccount — the two member calls, with the member headers and the
/// owner guard. A failure the server answered throws [AccountDeleteError];
/// no session, an account switch, no connection and a timeout throw
/// something else, so that only a real `401` answer is ever read as
/// "perhaps already deleted".
class AccountDeleteApi {
  AccountDeleteApi(this.api, this.auth);
  final ApiClient api;
  final AuthController auth;

  Future<Object?> _call(
    String userId, {
    Map<String, Object?>? body,
    CancelToken? cancel,
  }) async {
    final headers = await memberAuthHeaders(auth, userId);
    if (auth.userId != userId) throw StateError('account_changed');
    try {
      return await api.request(
        body == null ? 'GET' : 'DELETE',
        '/member/account',
        body: body,
        headers: headers,
        cancel: cancel,
      );
    } on ApiException catch (e) {
      // Only an answer from the server: not the app's own "not signed in",
      // and not a request that never got an answer.
      final status = e.status;
      if (status == null || e.failure == ApiFailure.unauthenticated) rethrow;
      throw AccountDeleteError(e.code ?? 'account_unavailable', status);
    }
  }

  Future<AccountDeleteInfo> info(String userId, {CancelToken? cancel}) async =>
      AccountDeleteInfo.fromJson(await _call(userId, cancel: cancel));

  /// AccountDeleteRequest `{confirm, removePublic}`. Takes no cancel token:
  /// 탈퇴 요청은 화면을 떠나도 끊지 않는다 — once the server has deleted the
  /// account this device's sign-in has to go too.
  Future<void> delete(String userId, {required bool removePublic}) => _call(
    userId,
    body: {'confirm': accountDeleteConfirm, 'removePublic': removePublic},
  );
}

/// The web's two failure sentences.
const _unavailable = '지금은 탈퇴를 처리할 수 없습니다. 잠시 후 다시 시도해 주세요.';
const _notCompleted = '탈퇴를 완료하지 못했습니다. 잠시 후 다시 시도해 주세요.';

/// The parent keys this by member id, so another account never inherits an
/// open confirmation.
class AccountDelete extends ConsumerStatefulWidget {
  const AccountDelete({
    super.key,
    required this.userId,
    this.disabled = false,
    required this.onDeleted,
  });
  final String userId;

  /// The account screen is busy (signing out): the entry cannot be opened.
  final bool disabled;

  /// The account is gone and this device's sign-in was removed. May be
  /// called after this widget left the tree.
  final VoidCallback onDeleted;

  @override
  ConsumerState<AccountDelete> createState() => _AccountDeleteState();
}

class _AccountDeleteState extends ConsumerState<AccountDelete> {
  bool _open = false;
  AccountDeleteInfo? _info;
  bool _loading = false, _deleting = false;
  bool _agree = false, _removePublic = false;
  String _error = '';

  /// The open panel's lifetime (the web's AbortController): cancelled when
  /// the panel closes, the member changes or the widget goes away. It ends
  /// the info read; the delete request is never tied to it.
  CancelToken? _life;

  @override
  void didUpdateWidget(AccountDelete old) {
    super.didUpdateWidget(old);
    if (old.userId != widget.userId) {
      // Not reachable while the parent keys by member id; if it ever is,
      // the other member starts from the closed entry.
      _life?.cancel();
      _life = null;
      _open = false;
      _info = null;
      _loading = _deleting = _agree = _removePublic = false;
      _error = '';
    }
  }

  @override
  void dispose() {
    _life?.cancel();
    super.dispose();
  }

  Future<void> _show() async {
    _life?.cancel();
    final life = _life = CancelToken();
    setState(() {
      _open = true;
      _loading = true;
      _error = '';
      _info = null;
      _agree = false;
      _removePublic = false;
    });
    final api = AccountDeleteApi(
      ref.read(apiClientProvider),
      ref.read(authControllerProvider),
    );
    try {
      final info = await api.info(widget.userId, cancel: life);
      if (!life.isCancelled && mounted) setState(() => _info = info);
    } catch (_) {
      if (!life.isCancelled && mounted) setState(() => _error = _unavailable);
    } finally {
      if (!life.isCancelled && mounted) setState(() => _loading = false);
    }
  }

  void _close() {
    _life?.cancel();
    _life = null;
    setState(() => _open = false);
  }

  Future<void> _remove() async {
    final life = _life;
    if (_info?.canDelete != true ||
        !_agree ||
        _deleting ||
        life == null ||
        life.isCancelled) {
      return;
    }
    setState(() {
      _deleting = true;
      _error = '';
    });
    // Everything the request needs is read before the first await: it goes
    // on after this widget is gone, when `ref` and `widget` are not usable.
    final auth = ref.read(authControllerProvider);
    final api = AccountDeleteApi(ref.read(apiClientProvider), auth);
    final userId = widget.userId;
    final removePublic = _removePublic;
    final onDeleted = widget.onDeleted;
    final social = ref.read(socialAuthProvider);
    var outcome = AccountGone.no;
    try {
      await api.delete(userId, removePublic: removePublic);
      outcome = AccountGone.gone;
    } catch (e) {
      // A 401 may mean an earlier request already deleted the account and
      // only its answer was lost — Supabase is asked whether the member is
      // still there. It is asked with the sign-in this device has now, so
      // only while that is still the member the request was for.
      if (e is AccountDeleteError && e.status == 401 && auth.userId == userId) {
        outcome = await auth.accountGone();
      }
    }
    // The answer can come late (the request is never cut): the member may
    // have signed out and someone else signed in on this device since.
    // Their sign-in is not this request's to remove, and the closing
    // sentence is not theirs.
    final now = auth.userId;
    final sameMember = now == null || now == userId;
    switch (outcome) {
      case AccountGone.gone:
        if (sameMember) {
          await auth.forgetSession();
          onDeleted();
        }
        return;
      case AccountGone.sessionEnded:
        // Nothing was deleted: the member signed out elsewhere and this
        // sign-in no longer works. As supabase-js does on that answer, only
        // this device's sign-in is dropped — the sign-in form follows, with
        // neither the closing sentence nor a failure.
        if (now == userId) {
          await auth.forgetSession();
          social.clearMessages();
        }
        return;
      case AccountGone.no:
        break;
    }
    if (!life.isCancelled && mounted) {
      setState(() {
        _error = _notCompleted;
        _deleting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final top = BoxDecoration(
      border: Border(top: BorderSide(color: k.line)),
    );
    if (!_open) {
      return Container(
        padding: const EdgeInsets.only(top: 12),
        decoration: top,
        alignment: Alignment.center,
        child: UnderlineButton(
          key: const ValueKey('account-delete-open'),
          label: context.t('회원 탈퇴'),
          color: k.fgMuted,
          onPressed: widget.disabled ? null : _show,
        ),
      );
    }
    final info = _info;
    final muted = OreumType.caption.copyWith(color: k.fgMuted);
    final parts = <Widget>[
      Semantics(
        header: true,
        child: Text(
          context.t('회원 탈퇴'),
          style: OreumType.bodyLg.weight(FontWeight.w600).copyWith(color: k.fg),
        ),
      ),
      Text(
        context.t(
          '탈퇴하면 계정과 회원 정보, 내 여행 · 저장한 일정 · 티켓 · 한라산 탐방 기록 · 에코 스탬프 · 나만의 테마 · 맞춤 추천 기록이 바로 지워지고 되돌릴 수 없어요.',
        ),
        style: muted,
      ),
      Text(
        context.t(
          '커뮤니티 글 · 댓글과 닉네임으로 남긴 공개 기록(완봉 인증 · 챌린지 · 그린 경로 · 자전거길 스탬프)은 함께 지우지 않으면 그대로 남고, 탈퇴한 뒤에는 고치거나 지울 수 없어요.',
        ),
        style: muted,
      ),
      if (_loading)
        StatusLine(
          context.t('처리 중…'),
          style: OreumType.caption.copyWith(color: k.fg),
        ),
      if (info != null && info.canDelete) ...[
        if (info.kept > 0)
          _CheckRow(
            key: const ValueKey('account-delete-public'),
            label: context.t(
              '내가 남긴 커뮤니티 글 · 댓글 {posts}개와 공개 기록 {records}개도 함께 지우기',
              {'posts': info.communityPosts, 'records': info.publicRecords},
            ),
            value: _removePublic,
            enabled: !_deleting,
            onChanged: (v) => setState(() => _removePublic = v),
          ),
        _CheckRow(
          key: const ValueKey('account-delete-agree'),
          label: context.t('위 내용을 확인했고 회원 탈퇴에 동의합니다.'),
          bold: true,
          value: _agree,
          enabled: !_deleting,
          onChanged: (v) => setState(() => _agree = v),
        ),
        // `flex gap-2`: the two buttons are as tall as the taller one when a
        // label wraps (탈퇴하기 in Russian · Spanish · Vietnamese at 360 px).
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: OreumButton(
                  key: const ValueKey('account-delete-cancel'),
                  block: true,
                  variant: ButtonVariant.secondary,
                  onPressed: _deleting ? null : _close,
                  child: Text(context.t('취소')),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OreumButton(
                  key: const ValueKey('account-delete-submit'),
                  block: true,
                  variant: ButtonVariant.danger,
                  onPressed: !_agree || _deleting ? null : _remove,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_deleting) ...[
                        const Spinner(color: Colors.white),
                        const SizedBox(width: 6),
                      ],
                      Flexible(
                        child: Text(context.t(_deleting ? '탈퇴 처리 중…' : '탈퇴하기')),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
      if (info != null && !info.canDelete)
        NoteBox(context.t(_unavailable), kind: NoticeKind.error),
      if (_error.isNotEmpty)
        NoteBox(
          context.t(_error),
          kind: NoticeKind.error,
          action: info == null
              ? Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: UnderlineButton(
                    key: const ValueKey('account-delete-close'),
                    label: context.t('닫기'),
                    color: k.danger,
                    onPressed: _close,
                  ),
                )
              : null,
        ),
    ];
    return Container(
      padding: const EdgeInsets.only(top: 16),
      decoration: top,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < parts.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            parts[i],
          ],
        ],
      ),
    );
  }
}

/// `<label class="flex min-h-11 items-start gap-2 text-caption">` with a
/// checkbox: the box and its sentence are one control, at least 44 px tall,
/// the box at the first line of a sentence that wraps.
class _CheckRow extends StatelessWidget {
  const _CheckRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.bold = false,
  });
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  /// `<fieldset disabled={deleting}>`.
  final bool enabled;

  /// `font-semibold` (the agreement).
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return MergeSemantics(
      child: MouseRegion(
        cursor: enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.forbidden,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: enabled ? () => onChanged(!value) : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: Checkbox(
                    value: value,
                    onChanged: enabled ? (v) => onChanged(v ?? false) : null,
                    activeColor: k.primary,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: OreumType.caption
                        .weight(bold ? FontWeight.w600 : FontWeight.w400)
                        .copyWith(color: k.fg),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
