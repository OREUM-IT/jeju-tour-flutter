import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart' show CancelToken;
import '../../../core/kst.dart';
import '../../../i18n/locale_controller.dart';
import '../../../models/course_place.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/buttons.dart';
import '../data/agent_history.dart';
import '../data/transport.dart';
import '../logic/agent_place_reasons.dart';
import '../logic/trip_questionnaire.dart';
import 'agent_result_summary.dart';
import 'parts.dart';

const _short = {
  'recommend': 'AI 장소 후보',
  'cannot_confirm': '조건 확인이 필요한 장소 후보',
  'ask_clarification': '여행 조건 확인 요청',
  'impossible': '제안한 장소 없음',
};

enum _Phase { loading, ready, error }

/// AgentHistoryPanel.tsx — the member's automatically recorded AI results:
/// newest first, individually deletable. Give it `key: ValueKey(owner)` so
/// an account switch starts from an empty, unloaded panel.
class AgentHistoryPanel extends ConsumerStatefulWidget {
  const AgentHistoryPanel({
    super.key,
    required this.owner,
    required this.places,
    this.placesLoading = false,
    this.placesError,
    this.collapsible = false,
    this.refreshKey,
    this.onRestore,
    this.restoreDisabled = false,
  });
  final String owner;
  final List<CoursePlace> places;
  final bool placesLoading;
  final Object? placesError;

  /// Collapsed disclosure that loads when first opened (questionnaire);
  /// otherwise an open section (account page).
  final bool collapsible;

  /// Changes when the server saved a new record.
  final String? refreshKey;

  /// Returns whether the answers were loaded into the questionnaire.
  final bool Function(QuestionnaireAnswers answers)? onRestore;
  final bool restoreDisabled;

  @override
  ConsumerState<AgentHistoryPanel> createState() => _AgentHistoryPanelState();
}

class _AgentHistoryPanelState extends ConsumerState<AgentHistoryPanel> {
  late bool _opened = !widget.collapsible;
  _Phase? _phase;
  List<AgentHistoryItem> _items = const [];
  String? _error;
  String? _confirming;
  String? _deleting;
  ({String text, bool failed})? _notice;
  CancelToken? _listing;
  CancelToken? _removal;
  late final MemberAccess _member = ref.read(questionnaireMemberProvider);
  late final AgentHistoryClient _client = AgentHistoryClient(
    _member,
    ref.read(questionnaireTransportProvider),
  );
  final Set<String> _expanded = {};

  bool get _signedIn => !_member.loading && _member.owner == widget.owner;
  bool get _catalogReady =>
      !widget.placesLoading &&
      widget.placesError == null &&
      widget.places.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (_opened) _load();
  }

  @override
  void didUpdateWidget(AgentHistoryPanel old) {
    super.didUpdateWidget(old);
    // Only a newly saved record reloads; clearing the live result does not.
    if (widget.refreshKey != null && widget.refreshKey != old.refreshKey) {
      if (_opened) _load();
    }
  }

  @override
  void dispose() {
    _listing?.cancel();
    _removal?.cancel();
    super.dispose();
  }

  void _load() {
    if (!_opened || !_signedIn) return;
    _listing?.cancel();
    final cancel = _listing = CancelToken();
    setState(() {
      _phase = _Phase.loading;
      _error = null;
    });
    _client
        .list(widget.owner, cancel: cancel)
        .then(
          (items) {
            if (!mounted || cancel.isCancelled || !_signedIn) return;
            setState(() {
              _phase = _Phase.ready;
              _items = items;
            });
          },
          onError: (Object e) {
            if (!mounted || cancel.isCancelled || !_signedIn) return;
            if (e is ObsoleteOperation) return;
            setState(() {
              _phase = _Phase.error;
              _error = e is AgentHistoryError
                  ? e.message
                  : 'AI 추천 기록을 불러오지 못했어요. 다시 불러와 주세요.';
            });
          },
        );
  }

  Future<void> _remove(String id) async {
    if (_deleting != null || !_signedIn) return;
    final cancel = _removal = CancelToken();
    setState(() {
      _deleting = id;
      _notice = null;
    });
    try {
      final outcome = await _client.delete(widget.owner, id, cancel: cancel);
      if (!mounted || cancel.isCancelled || !_signedIn) return;
      setState(() {
        _items = _items.where((i) => i.id != id).toList();
        _confirming = null;
        _notice = (
          text: outcome == 'deleted'
              ? 'AI 추천 기록을 삭제했어요.'
              : '이미 삭제된 기록이라 목록에서 뺐어요.',
          failed: false,
        );
      });
    } catch (e) {
      if (!mounted || cancel.isCancelled || !_signedIn) return;
      if (e is ObsoleteOperation) return;
      // An unconfirmed delete may have reached the database; reload
      // explicitly, never retry.
      setState(
        () => _notice = (
          text: e is AgentHistoryError
              ? e.message
              : '기록을 삭제하지 못했어요. 목록을 다시 불러와 확인해 주세요.',
          failed: true,
        ),
      );
    } finally {
      if (_removal == cancel) _removal = null;
      if (mounted) setState(() => _deleting = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          t(
            'AI 장소 후보를 받으면 이 계정에 자동으로 기록돼요. 최근 {n}개까지 보관하고 하나씩 삭제할 수 있어요. 받은 결과와 요청에 쓴 설문 답변이 함께 저장돼요.',
            {'n': agentHistoryLimit},
          ),
          style: QText2.caption(k),
        ),
        if (_phase == _Phase.loading)
          StatusText(t('AI 추천 기록을 불러오고 있어요.'), top: 12),
        if (_phase == _Phase.error)
          StatusText(t(_error ?? ''), failed: true, top: 12),
        if (_phase == _Phase.ready && _items.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              t('아직 기록된 AI 추천이 없어요.'),
              style: QText2.label(k, c: k.fgMuted),
            ),
          ),
        for (final item in _items) _item(k, t, item),
        if (_notice != null)
          StatusText(t(_notice!.text), failed: _notice!.failed, top: 12),
        if (_phase != null && _phase != _Phase.loading)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: OreumButton(
                size: ButtonSize.sm,
                variant: ButtonVariant.ghost,
                onPressed: _deleting != null ? null : _load,
                child: Text(t('기록 다시 불러오기')),
              ),
            ),
          ),
      ],
    );
    if (widget.collapsible) {
      return Container(
        key: const ValueKey('agent-history'),
        margin: const EdgeInsets.only(bottom: 20),
        child: Disclosure(
          padding: const EdgeInsets.all(12),
          summary: t('내 AI 추천 기록'),
          initiallyOpen: _opened,
          onToggle: (open) {
            setState(() => _opened = open);
            // Like the web effect keyed on `opened`, every open reloads, so a
            // record saved while the list was closed shows up.
            if (open) {
              _load();
            } else {
              _listing?.cancel();
            }
          },
          child: Padding(padding: const EdgeInsets.only(top: 8), child: body),
        ),
      );
    }
    final wide = MediaQuery.sizeOf(context).width >= 640;
    return Container(
      key: const ValueKey('agent-history'),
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
          Semantics(
            header: true,
            child: Text(
              t('AI 추천 기록'),
              style: OreumType.body
                  .weight(FontWeight.w700)
                  .copyWith(color: k.fg),
            ),
          ),
          const SizedBox(height: 8),
          body,
        ],
      ),
    );
  }

  Widget _item(
    OreumTokens k,
    String Function(String, [Map<String, Object?>?]) t,
    AgentHistoryItem item,
  ) {
    final stamp = Kst.stamp(item.savedAt);
    final resolved = item.readable && _catalogReady
        ? historyPlaces(item.response!.placeIds, widget.places, item.answers)
        : null;
    final count = item.readable ? item.response!.placeIds.length : 0;
    final names = resolved?.places.map((p) => t(p.name)).toList() ?? const [];
    final preview = !item.readable
        ? t('이 기록은 지금 화면에서 표시할 수 없어요. 삭제할 수 있어요.')
        : count == 0
        ? t(_short[item.response!.action]!)
        : names.isNotEmpty
        ? '${t(_short[item.response!.action]!)} · ${names[0]}${names.length > 1 ? t(' 외 {n}곳', {'n': names.length - 1}) : ''}'
        : '${t(_short[item.response!.action]!)} · ${t('{n}곳', {'n': count})}';
    final restore = widget.onRestore;
    return Container(
      key: ValueKey('agent-history-item-${item.id}'),
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(stamp, style: QText2.label(k, w: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(preview, style: QText2.caption(k)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              OreumButton(
                size: ButtonSize.sm,
                variant: ButtonVariant.ghost,
                semanticLabel: t('{time} AI 추천 기록 삭제', {'time': stamp}),
                onPressed: _deleting != null
                    ? null
                    : () => setState(() {
                        _confirming = item.id;
                        _notice = null;
                      }),
                child: Text(t('삭제')),
              ),
            ],
          ),
          if (_confirming == item.id)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: k.fill,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    t('이 AI 추천 기록을 삭제할까요? 삭제하면 되돌릴 수 없어요.'),
                    style: QText2.caption(k, c: k.fg),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OreumButton(
                        size: ButtonSize.sm,
                        variant: ButtonVariant.danger,
                        onPressed: _deleting != null
                            ? null
                            : () => unawaited(_remove(item.id)),
                        child: Text(
                          t(_deleting == item.id ? '삭제하는 중…' : '삭제하기'),
                        ),
                      ),
                      OreumButton(
                        size: ButtonSize.sm,
                        variant: ButtonVariant.ghost,
                        onPressed: _deleting != null
                            ? null
                            : () => setState(() => _confirming = null),
                        child: Text(t('취소')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          if (item.readable)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Disclosure(
                boxed: false,
                initiallyOpen: _expanded.contains(item.id),
                onToggle: (o) =>
                    o ? _expanded.add(item.id) : _expanded.remove(item.id),
                summary: t('결과 자세히 보기'),
                summaryStyle: QText2.caption(
                  k,
                  w: FontWeight.w600,
                  c: k.textPrimary,
                ),
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (resolved != null)
                        AgentResultSummary(
                          response: item.response!,
                          metadata: item.metadata!,
                          places: resolved.places,
                          notes: resolved.notes,
                          omittedCount: resolved.omittedCount,
                          missingCount: resolved.missingCount,
                        )
                      else
                        Text(
                          t(
                            widget.placesLoading
                                ? '장소 목록을 불러오는 중이에요.'
                                : '장소 목록을 확인하지 못해 후보 이름을 표시하지 않았어요.',
                          ),
                          style: QText2.caption(k),
                        ),
                      if (restore != null && item.answers != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: OreumButton(
                              size: ButtonSize.sm,
                              variant: ButtonVariant.outline,
                              onPressed: widget.restoreDisabled
                                  ? null
                                  : () => setState(
                                      () => _notice = restore(item.answers!)
                                          ? (
                                              text:
                                                  '이 기록의 설문 답변을 불러왔어요. 아래에서 응답을 확인한 뒤 다시 요청할 수 있어요.',
                                              failed: false,
                                            )
                                          : (
                                              text:
                                                  '지금은 설문 답변을 불러올 수 없어요. 로그인 상태를 확인해 주세요.',
                                              failed: true,
                                            ),
                                    ),
                              child: Text(t('이 기록의 설문 답변 불러오기')),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
