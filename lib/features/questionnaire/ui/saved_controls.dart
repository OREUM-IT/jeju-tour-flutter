import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart' show CancelToken;
import '../../../core/kst.dart';
import '../../../data/providers.dart';
import '../../../i18n/locale_controller.dart';
import '../../../theme/tokens.dart';
import '../../../ui/buttons.dart';
import '../data/account_questionnaire.dart';
import '../data/questionnaire_storage.dart';
import '../data/transport.dart';
import '../logic/questionnaire_draft.dart';
import '../logic/trip_questionnaire.dart';
import 'parts.dart';

final questionnaireStorageProvider = Provider<QuestionnaireStorage>(
  (ref) => QuestionnaireStorage(ref.watch(sharedPreferencesProvider)),
);

enum _Phase { loading, ready, saving, restoring, deleting, error }

class _Local {
  const _Local(this.owner, this.source, this.draft, this.invalid);
  final String? owner;
  final String? source;
  final QuestionnaireDraft? draft;
  final bool invalid;
}

/// SavedQuestionnaireControls.tsx — explicit guest-device or member-account
/// saving. A failed account write requires an explicit fresh GET before the
/// next write (the old revision is never retried).
class SavedQuestionnaireControls extends ConsumerStatefulWidget {
  const SavedQuestionnaireControls({
    super.key,
    required this.owner,
    required this.authLoading,
    required this.answers,
    required this.current,
    required this.busy,
    required this.onRestore,
  });
  final String? owner;
  final bool authLoading;
  final QuestionnaireAnswers answers;
  final String current;
  final bool busy;
  final void Function(QuestionnaireDraft draft) onRestore;

  @override
  ConsumerState<SavedQuestionnaireControls> createState() =>
      _SavedQuestionnaireControlsState();
}

class _SavedQuestionnaireControlsState
    extends ConsumerState<SavedQuestionnaireControls> {
  late final MemberAccess _member = ref.read(questionnaireMemberProvider);
  late final QuestionnaireStorage _storage = ref.read(
    questionnaireStorageProvider,
  );
  late final AccountQuestionnaireClient _client = AccountQuestionnaireClient(
    _member,
    ref.read(questionnaireTransportProvider),
  );

  ({String owner, _Phase phase, AccountQuestionnaireDraft? draft})? _account;
  _Local? _local;
  ({String? owner, String text, bool failed})? _message;
  ({String owner, CancelToken cancel})? _operation;

  bool _currentOwner(String? expected) =>
      mounted &&
      !widget.authLoading &&
      !_member.loading &&
      widget.owner == expected &&
      _member.owner == expected;

  bool _active(({String owner, CancelToken cancel}) op) =>
      identical(_operation, op) &&
      !op.cancel.isCancelled &&
      _currentOwner(op.owner);

  void _announce(String? owner, String text, [bool failed = false]) =>
      setState(() => _message = (owner: owner, text: text, failed: failed));

  _Local _readLocal(String? expected) {
    final own = _storage.read(expected);
    if (own.status == DraftReadStatus.saved) {
      return _Local(expected, expected, own.draft, false);
    }
    if (expected != null) {
      final guest = _storage.read(null);
      if (guest.status == DraftReadStatus.saved) {
        return _Local(expected, null, guest.draft, false);
      }
    }
    return _Local(
      expected,
      expected,
      null,
      own.status == DraftReadStatus.invalid,
    );
  }

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(SavedQuestionnaireControls old) {
    super.didUpdateWidget(old);
    if (old.owner != widget.owner || old.authLoading != widget.authLoading) {
      _start();
    }
  }

  @override
  void dispose() {
    _operation?.cancel.cancel();
    super.dispose();
  }

  void _start() {
    _operation?.cancel.cancel();
    _operation = null;
    _account = null;
    _local = null;
    _message = null;
    final owner = widget.owner;
    if (widget.authLoading || _member.loading || _member.owner != owner) {
      return;
    }
    _local = _readLocal(owner);
    if (owner != null) {
      scheduleMicrotask(() => _accountAction('check', silent: true));
    } else {
      final stored = _storage.read(null);
      if (stored.status == DraftReadStatus.invalid) {
        _message = (
          owner: null,
          text: '저장된 설문을 읽지 못했어요. 현재 답변을 다시 저장해 주세요.',
          failed: true,
        );
      } else if (stored.status == DraftReadStatus.unavailable) {
        _message = (
          owner: null,
          text: '이 브라우저에서 저장 공간을 사용할 수 없어요.',
          failed: true,
        );
      }
    }
  }

  Future<void> _accountAction(String kind, {bool silent = false}) async {
    if (!mounted) return;
    final view = widget;
    final expected = view.owner;
    if (expected == null ||
        !_currentOwner(expected) ||
        _operation != null ||
        (kind == 'restore' && view.busy)) {
      return;
    }
    final previous = _account?.owner == expected ? _account : null;
    if ((kind == 'save' || kind == 'delete') &&
        previous?.phase != _Phase.ready) {
      return;
    }
    if (kind == 'delete' && previous?.draft == null) return;
    final op = (owner: expected, cancel: CancelToken());
    _operation = op;
    final answers = view.answers, current = view.current;
    setState(() {
      _account = (
        owner: expected,
        draft: previous?.draft,
        phase: switch (kind) {
          'check' => _Phase.loading,
          'save' => _Phase.saving,
          'restore' => _Phase.restoring,
          _ => _Phase.deleting,
        },
      );
      _message = null;
    });
    try {
      AccountQuestionnaireDraft? draft;
      if (kind == 'save') {
        // revision null on create; otherwise the last confirmed revision.
        draft = await _client.save(
          expected,
          answers,
          current,
          previous?.draft?.revision,
          cancel: op.cancel,
        );
      } else if (kind == 'delete') {
        await _client.delete(
          expected,
          previous!.draft!.revision,
          cancel: op.cancel,
        );
        draft = null;
      } else {
        draft = await _client.get(expected, cancel: op.cancel);
      }
      if (!_active(op)) return;
      setState(
        () => _account = (owner: expected, phase: _Phase.ready, draft: draft),
      );
      if (kind == 'restore') {
        if (draft == null) {
          _announce(expected, '계정에 저장한 설문이 없어요. 작성 중인 답변은 그대로예요.');
        } else if (!identical(widget.answers, answers) ||
            widget.current != current ||
            widget.busy) {
          _announce(expected, '작성 중인 답변이 바뀌어 불러오기를 멈췄어요. 필요하면 다시 눌러 주세요.');
        } else {
          widget.onRestore(
            QuestionnaireDraft(
              answers: draft.answers,
              current: draft.current,
              savedAt: draft.savedAt,
            ),
          );
          _announce(expected, '계정 설문을 불러왔어요. 답변을 확인하고 이어서 작성해 주세요.');
        }
      } else if (kind == 'save') {
        _announce(
          expected,
          identical(widget.answers, answers) && widget.current == current
              ? '설문을 계정에 저장했어요. 다른 기기에서도 불러올 수 있어요.'
              : '요청한 설문을 계정에 저장했어요. 이후 수정한 답변은 다시 저장해 주세요.',
        );
      } else if (kind == 'delete') {
        _announce(expected, '계정에 저장한 설문을 삭제했어요. 작성 중인 답변과 기기 저장본은 그대로예요.');
      } else if (!silent) {
        _announce(expected, '계정 저장 상태를 확인했어요. 작성 중인 답변은 그대로예요.');
      }
    } catch (e) {
      if (!_active(op)) return;
      // A failed write may have reached the database: require a fresh GET.
      setState(
        () => _account = (owner: expected, phase: _Phase.error, draft: null),
      );
      _announce(
        expected,
        e is AccountQuestionnaireError
            ? e.message
            : '계정 설문을 확인하지 못했어요. 저장 상태를 다시 확인해 주세요.',
        true,
      );
    } finally {
      if (identical(_operation, op)) _operation = null;
    }
  }

  Future<void> _saveGuest() async {
    if (!_currentOwner(null)) return;
    try {
      final draft = await _storage.save(null, widget.answers, widget.current);
      if (!mounted) return;
      setState(() => _local = _Local(null, null, draft, false));
      _announce(null, '설문을 이 기기에 저장했어요. 다시 열어 불러올 수 있어요.');
    } catch (_) {
      if (!mounted) return;
      _announce(null, '설문을 저장하지 못했어요. 브라우저 저장 공간을 확인하고 다시 시도해 주세요.', true);
    }
  }

  void _restoreLocal() {
    final owner = widget.owner;
    if (!_currentOwner(owner) || widget.busy || _operation != null) return;
    final saved = _readLocal(owner);
    setState(() => _local = saved);
    if (saved.draft == null) {
      _announce(owner, '저장된 설문을 불러오지 못했어요.', true);
      return;
    }
    widget.onRestore(saved.draft!);
    _announce(
      owner,
      owner != null
          ? '이 기기 설문을 불러왔어요. 계정에 보관하려면 계정에 저장을 눌러 주세요.'
          : '저장한 설문을 불러왔어요. 답변을 확인하고 이어서 작성해 주세요.',
    );
  }

  Future<void> _removeGuest() async {
    if (!_currentOwner(null)) return;
    try {
      await _storage.delete(null);
      if (!mounted) return;
      setState(() => _local = const _Local(null, null, null, false));
      _announce(null, '기기에 저장한 설문을 삭제했어요. 작성 중인 답변은 그대로예요.');
    } catch (_) {
      if (!mounted) return;
      _announce(null, '저장한 설문을 삭제하지 못했어요. 다시 시도해 주세요.', true);
    }
  }

  String _time(int ms) => Kst.stamp(ms);

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final owner = widget.owner;
    final authLoading = widget.authLoading;
    final cloud = _account?.owner == owner ? _account : null;
    final device = _local?.owner == owner ? _local : null;
    final notice = _message?.owner == owner ? _message : null;
    final pending =
        cloud != null &&
        cloud.phase != _Phase.ready &&
        cloud.phase != _Phase.error;
    final stored = owner != null ? cloud?.draft : device?.draft;
    final savedAt = owner != null
        ? cloud?.draft?.savedAt
        : device?.draft?.savedAt;
    Widget btn(String label, ButtonVariant v, VoidCallback? on) => OreumButton(
      size: ButtonSize.sm,
      variant: v,
      onPressed: on,
      child: Text(t(label)),
    );
    return Container(
      key: const ValueKey('questionnaire-save'),
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: k.fillWeak,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: k.line),
      ),
      child: Semantics(
        label: t('설문 저장'),
        container: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(t('여행 설문 저장'), style: QText2.label(k, w: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(
              t(
                owner != null
                    ? '계정에 저장하면 다른 기기에서도 같은 계정으로 불러올 수 있어요.'
                    : '현재 기기의 이 브라우저에 저장돼요. 다른 기기에는 자동으로 동기화되지 않아요.',
              ),
              style: QText2.caption(k),
            ),
            if (stored != null && savedAt != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '${t('저장한 설문이 있어요.')} ${_time(savedAt)}',
                  style: QText2.caption(k),
                ),
              ),
            if (owner != null && cloud?.phase == _Phase.ready && stored == null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(t('계정에 저장한 설문이 아직 없어요.'), style: QText2.caption(k)),
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: owner != null
                  ? [
                      btn(
                        '계정에 저장',
                        ButtonVariant.secondary,
                        authLoading || cloud?.phase != _Phase.ready
                            ? null
                            : () => unawaited(_accountAction('save')),
                      ),
                      if (stored != null) ...[
                        btn(
                          '계정 설문 불러오기',
                          ButtonVariant.outline,
                          authLoading || pending || widget.busy
                              ? null
                              : () => unawaited(_accountAction('restore')),
                        ),
                        btn(
                          '계정 저장 삭제',
                          ButtonVariant.ghost,
                          authLoading || pending
                              ? null
                              : () => unawaited(_accountAction('delete')),
                        ),
                      ],
                      btn(
                        '계정 저장 상태 다시 확인',
                        ButtonVariant.ghost,
                        authLoading || pending
                            ? null
                            : () => unawaited(_accountAction('check')),
                      ),
                    ]
                  : [
                      btn(
                        '이 기기에 저장',
                        ButtonVariant.secondary,
                        authLoading ? null : () => unawaited(_saveGuest()),
                      ),
                      if (device?.draft != null)
                        btn(
                          '저장한 설문 불러오기',
                          ButtonVariant.outline,
                          authLoading || widget.busy ? null : _restoreLocal,
                        ),
                      if (device?.draft != null || (device?.invalid ?? false))
                        btn(
                          '저장 삭제',
                          ButtonVariant.ghost,
                          authLoading ? null : () => unawaited(_removeGuest()),
                        ),
                    ],
            ),
            if (owner != null && device?.draft != null)
              Container(
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.only(top: 12),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: k.line)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('이 기기에 남아 있는 설문도 불러올 수 있어요. 계정에는 자동으로 올리지 않아요.'),
                      style: QText2.caption(k),
                    ),
                    const SizedBox(height: 8),
                    btn(
                      '이 기기 설문 불러오기',
                      ButtonVariant.outline,
                      authLoading || pending || widget.busy
                          ? null
                          : _restoreLocal,
                    ),
                  ],
                ),
              ),
            if (authLoading || pending)
              StatusText(
                t(
                  authLoading
                      ? '로그인 상태를 확인하고 있어요.'
                      : cloud?.phase == _Phase.saving
                      ? '계정에 설문을 저장하고 있어요.'
                      : cloud?.phase == _Phase.deleting
                      ? '계정 저장본을 삭제하고 있어요.'
                      : '계정 설문을 확인하고 있어요.',
                ),
              ),
            if (notice != null)
              StatusText(t(notice.text), failed: notice.failed),
          ],
        ),
      ),
    );
  }
}
