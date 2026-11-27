/// 회원 정보 (client/features/auth/MemberProfile.tsx) — GET/PUT
/// /api/member/profile with the revision lock. The parent keys this form by
/// member id; no personal field is stored on the device.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../auth/auth_controller.dart';
import '../../auth/auth_providers.dart';
import '../../core/api/api_client.dart';
import '../../core/kst.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../models/member.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/feedback.dart';
import 'form_kit.dart';
import 'member_call.dart';
import 'profile_fields.dart';

/// The member-profile API (requestProfile). Errors use `code` only, so a
/// failure throws the code ('profile_conflict', 'profile_unavailable' …).
class MemberProfileApi {
  MemberProfileApi(this.api, this.auth);
  final ApiClient api;
  final AuthController auth;

  Future<MemberProfile> _call(
    String userId,
    String method, {
    Map<String, Object?>? body,
    CancelToken? cancel,
  }) async {
    final headers = await memberAuthHeaders(auth, userId);
    if (auth.userId != userId) throw StateError('account_changed');
    try {
      final data = await api.request(
        method,
        '/member/profile',
        body: body,
        headers: headers,
        cancel: cancel,
      );
      return MemberProfile.fromJson(data);
    } on ApiException catch (e) {
      throw StateError(e.code ?? 'profile_unavailable');
    }
  }

  Future<MemberProfile> load(String userId, {CancelToken? cancel}) =>
      _call(userId, 'GET', cancel: cancel);

  Future<MemberProfile> save(
    String userId,
    ProfileFields fields,
    int revision, {
    CancelToken? cancel,
  }) => _call(
    userId,
    'PUT',
    body: {...fields.toJson(), 'revision': revision},
    cancel: cancel,
  );
}

/// medium date + short time in Jeju time (Intl dateStyle/timeStyle).
String savedAtLabel(String iso, AppLocale locale) {
  final at = DateTime.tryParse(iso);
  if (at == null) return iso;
  final wall = at.toUtc().add(Kst.offset);
  try {
    return DateFormat.yMMMd(locale.tag).add_jm().format(wall);
  } catch (_) {
    return '${Kst.isoDate(wall)} ${Kst.hhmm(wall.hour * 60 + wall.minute)}';
  }
}

class MemberProfileForm extends ConsumerStatefulWidget {
  const MemberProfileForm({super.key, required this.userId});
  final String userId;

  @override
  ConsumerState<MemberProfileForm> createState() => _MemberProfileFormState();
}

class _MemberProfileFormState extends ConsumerState<MemberProfileForm> {
  MemberProfile? _profile;
  ProfileFields _fields = ProfileFields.empty;
  bool _loading = true, _saving = false, _saved = false, _conflict = false;
  String _error = '';
  CancelToken? _life;

  MemberProfileApi get _api => MemberProfileApi(
    ref.read(apiClientProvider),
    ref.read(authControllerProvider),
  );

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _life?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    _life?.cancel();
    final life = _life = CancelToken();
    setState(() {
      _loading = true;
      _error = '';
      _conflict = false;
      _saved = false;
    });
    try {
      final p = await _api.load(widget.userId, cancel: life);
      if (!life.isCancelled &&
          mounted &&
          ref.read(authControllerProvider).userId == widget.userId) {
        setState(() {
          _profile = p;
          _fields = p;
        });
      }
    } catch (_) {
      if (!life.isCancelled && mounted) {
        setState(() => _error = '회원 정보를 불러오지 못했습니다. 다시 시도해 주세요.');
      }
    } finally {
      if (!life.isCancelled && mounted) setState(() => _loading = false);
    }
  }

  bool get _dirty {
    final p = _profile;
    return p != null &&
        (_fields.nickname != p.nickname ||
            _fields.fullName != p.fullName ||
            _fields.nationality != p.nationality ||
            _fields.phone != p.phone);
  }

  Future<void> _save() async {
    final p = _profile;
    if (p == null || _saving || _conflict) return;
    setState(() {
      _error = '';
      _saved = false;
    });
    final checked = validateProfile(_fields.toJson());
    if (checked.error != null) {
      setState(() => _error = profileErrorMessage(checked.error!));
      return;
    }
    final life = _life;
    if (life == null || life.isCancelled) return;
    setState(() => _saving = true);
    try {
      final next = await _api.save(
        widget.userId,
        checked.data!,
        p.revision,
        cancel: life,
      );
      if (!life.isCancelled &&
          mounted &&
          ref.read(authControllerProvider).userId == widget.userId) {
        setState(() {
          _profile = next;
          _fields = next;
          _saved = true;
        });
        try {
          ref
              .read(memberNicknameProvider)
              .publish(widget.userId, next.nickname);
        } catch (_) {
          // The header greeting refreshes at the next sign-in.
        }
      }
    } catch (e) {
      if (!life.isCancelled && mounted) {
        final stale = e is StateError && e.message == 'profile_conflict';
        setState(() {
          _conflict = stale;
          _error = stale
              ? '다른 곳에서 회원 정보가 변경됐습니다. 최신 정보를 불러온 뒤 다시 수정해 주세요.'
              : '회원 정보를 저장하지 못했습니다. 입력 내용은 유지됩니다.';
        });
      }
    } finally {
      if (!life.isCancelled && mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final p = _profile;
    return Container(
      padding: const EdgeInsets.only(top: 16),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: k.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            child: Text(
              context.t('회원 정보'),
              style: OreumType.bodyLg
                  .weight(FontWeight.w600)
                  .copyWith(color: k.fg),
            ),
          ),
          if (!_loading && p != null && p.completedAt == null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                context.t('기본 정보를 완성해 주세요. 소셜 로그인 회원도 여기에서 등록할 수 있어요.'),
                style: OreumType.caption.copyWith(color: k.fgMuted),
              ),
            ),
          const SizedBox(height: 16),
          if (_loading)
            StatusLine(
              context.t('회원 정보를 불러오는 중…'),
              style: OreumType.caption.copyWith(color: k.fg),
            )
          else if (p != null) ...[
            ProfileFieldsForm(
              prefix: 'profile',
              value: _fields,
              enabled: !_saving,
              onChanged: (v) => setState(() {
                _fields = v;
                _saved = false;
              }),
            ),
            const SizedBox(height: 16),
            OreumButton(
              block: true,
              onPressed:
                  _saving || _conflict || (!_dirty && p.completedAt != null)
                  ? null
                  : _save,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_saving) ...[
                    const Spinner(color: Colors.white),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(context.t(_saving ? '저장 중…' : '회원 정보 저장')),
                  ),
                ],
              ),
            ),
            if (p.completedAt != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  context.t('최근 저장: {date}', {
                    'date': savedAtLabel(p.updatedAt, context.appLocale),
                  }),
                  style: OreumType.caption.copyWith(color: k.fgMuted),
                ),
              ),
          ],
          if (_saved) ...[
            const SizedBox(height: 16),
            NoteBox(context.t('회원 정보를 저장했어요.')),
          ],
          if (_error.isNotEmpty) ...[
            const SizedBox(height: 16),
            NoteBox(
              context.t(_error),
              kind: NoticeKind.error,
              action: p == null || _conflict
                  ? Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: UnderlineButton(
                          label: context.t('최신 정보 불러오기'),
                          color: k.danger,
                          onPressed: _load,
                        ),
                      ),
                    )
                  : null,
            ),
          ],
        ],
      ),
    );
  }
}
