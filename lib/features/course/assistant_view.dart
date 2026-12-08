/// 💬 여행 비서 (Assistant.tsx) — floating button (hides while it overlaps the
/// map or the basket bar) and the chat panel (POST /api/assistant).
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/menus.dart';
import '../../core/api/api_client.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../stores/course_draft_store.dart' show CourseDraft;
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../ui/inputs.dart' show FieldName;
import '../../ui/modal.dart' show modalScrim;
import '../../ui/pressable.dart';
import '../../ui/wx_credit_widget.dart';
import 'course_ctx.dart';
import 'engine/assistant.dart';
import 'engine/schedule.dart';
import '../../ui/fab_avoid.dart';
import 'widgets.dart';

/// The conversation survives tab switches for this run.
List<AssistantTurn> _history = [];

@visibleForTesting
void resetAssistantHistory() => _history = [];

/// The floating ✨ 여행 비서 button.
class AssistantFab extends StatefulWidget {
  const AssistantFab({super.key, required this.ctx, required this.registry});
  final CourseCtx ctx;
  final FabAvoidRegistry registry;
  @override
  State<AssistantFab> createState() => AssistantFabState();
}

class AssistantFabState extends State<AssistantFab> {
  final _key = GlobalKey();
  Timer? _timer;
  bool covered = false;

  /// The latest CourseCtx, so an open panel (its own route) stays current.
  late final ValueNotifier<CourseCtx> _live = ValueNotifier(widget.ctx);

  @override
  void didUpdateWidget(covariant AssistantFab oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Listeners live in another route: notify after this frame's build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _live.value = widget.ctx;
    });
  }

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) => check());
    WidgetsBinding.instance.addPostFrameCallback((_) => check());
  }

  /// Re-measures the overlap (also called on scroll).
  void check() {
    if (!mounted) return;
    final box = _key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final hit = widget.registry.covers(rect);
    if (hit != covered) setState(() => covered = hit);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _live.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return AnimatedOpacity(
      key: _key,
      duration: reduce ? Duration.zero : const Duration(milliseconds: 200),
      opacity: covered ? 0 : 1,
      child: IgnorePointer(
        ignoring: covered,
        child: ExcludeSemantics(
          excluding: covered,
          child: Pressable(
            onTap: () => openAssistant(context, widget.ctx, live: _live),
            semanticLabel: context.t('여행 비서 열기'),
            borderRadius: BorderRadius.circular(999),
            builder: (_, s) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: s.hovered ? k.primaryStrong : k.primary,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '✨ ${context.t('여행 비서')}',
                style: label(context, color: Colors.white, w: FontWeight.w600),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the panel (sheet below 640, dialog from 640).
Future<void> openAssistant(
  BuildContext context,
  CourseCtx ctx, {
  ValueListenable<CourseCtx>? live,
}) {
  final wide = MediaQuery.sizeOf(context).width >= Breakpoints.sm;
  final h = MediaQuery.sizeOf(context).height;
  Widget panel(BuildContext c) => SizedBox(
    height: h * (wide ? .8 : .88),
    width: 560,
    child: AssistantPanel(ctx: ctx, live: live),
  );
  if (!wide) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      barrierColor: modalScrim,
      backgroundColor: context.tokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
        child: panel(c),
      ),
    );
  }
  return showDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierColor: modalScrim,
    builder: (c) => Dialog(
      insetPadding: const EdgeInsets.all(16),
      backgroundColor: c.tokens.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: panel(c),
    ),
  );
}

class AssistantPanel extends ConsumerStatefulWidget {
  const AssistantPanel({super.key, required this.ctx, this.live});
  final CourseCtx ctx;

  /// The page's current CourseCtx (the panel is its own route).
  final ValueListenable<CourseCtx>? live;
  @override
  ConsumerState<AssistantPanel> createState() => _AssistantPanelState();
}

class _AssistantPanelState extends ConsumerState<AssistantPanel> {
  late List<AssistantTurn> _turns = _history;
  final _text = TextEditingController();
  final _scroll = ScrollController();
  bool _busy = false, _slow = false;
  Timer? _slowTimer;

  /// byId / weather / callbacks as the page has them now.
  CourseCtx get ctx => widget.live?.value ?? widget.ctx;

  /// The live draft — never the snapshot the panel was opened with.
  CourseDraft get _draft => ref.read(courseDraftProvider).draft;

  @override
  void initState() {
    super.initState();
    widget.live?.addListener(_onLive);
  }

  @override
  void didUpdateWidget(covariant AssistantPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.live != widget.live) {
      oldWidget.live?.removeListener(_onLive);
      widget.live?.addListener(_onLive);
    }
  }

  void _onLive() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.live?.removeListener(_onLive);
    _slowTimer?.cancel();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _set(List<AssistantTurn> turns) {
    setState(() => _turns = turns);
    _history = turns;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Future<void> _send(String msg) async {
    final q = msg.trim();
    if (q.isEmpty || _busy) return;
    String t(String key) => context.t(key);
    final i18n = I18nScope.of(context);
    final next = [..._turns, AssistantTurn.user(q)];
    _text.clear();
    _set(next);
    setState(() => _busy = true);
    _slowTimer = Timer(const Duration(seconds: 8), () {
      if (mounted) setState(() => _slow = true);
    });
    final d = _draft;
    final dates = d.startDate != null
        ? tripDates(d, ctx.today)
        : const <String>[];
    final days = [
      for (final date in dates)
        if (ctx.weather?.zones['JC']?[date] case final w?)
          {
            'date': date,
            'rain': isRainy(w),
            'tmax': w.tmax,
            if (w.src != null) 'src': w.src,
          },
    ];
    try {
      final r = AssistantReply.fromJson(
        await ref.read(apiClientProvider).post('/assistant', {
          'messages': [
            for (final x in next) {'role': x.role, 'text': x.text},
          ],
          'locale': i18n.locale.code,
          'course': {
            'placeIds': d.placeIds,
            'startDate': d.startDate,
            'endDate': d.endDate,
          },
          'days': days,
        }, timeout: const Duration(seconds: 150)),
      );
      if (!mounted) return;
      _set([
        ...next,
        AssistantTurn.assistant(
          r.fallback != null ? assistantFallbackMessage(r, t) : r.reply,
          reply: r,
        ),
      ]);
    } catch (e) {
      if (!mounted) return;
      final m = e is ApiException ? e.message : ApiClient.fallbackMessage;
      _set([
        ...next,
        AssistantTurn.assistant('${t('답을 받지 못했어요')}: ${t(m)}', error: true),
      ]);
    } finally {
      _slowTimer?.cancel();
      if (mounted) {
        setState(() {
          _busy = false;
          _slow = false;
        });
      }
    }
  }

  Future<void> _apply(AssistantTurn turn) async {
    final a = turn.reply?.action;
    if (a == null || a.type == AssistantActionType.none) return;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    final d = _draft;
    if (assistantNeedsConfirm(d, a) &&
        !await confirmDialog(
          context,
          t('지금 코스 {n}곳을 비서가 짠 코스 {m}곳으로 바꿀까요?', {
            'n': d.placeIds.length,
            'm': a.placeIds.length,
          }),
        )) {
      return;
    }
    // Hub places are stored before their ids (safeStore).
    for (final id
        in a.type == AssistantActionType.remove
            ? const <String>[]
            : a.placeIds) {
      try {
        await ctx.store.retain(id);
      } catch (e) {
        ctx.flash(t(e is StateError ? e.message : '장소를 담지 못했습니다.'));
        return;
      }
    }
    ctx.store.patch((x) => applyAssistantAction(x, a));
    setState(() => turn.applied = true);
    _history = _turns;
    ctx.flash(t('비서 제안을 코스에 적용했어요'));
  }

  String _actionLabel(AssistantReply r) {
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    final n = r.action.placeIds.length;
    return switch (r.action.type) {
      AssistantActionType.replace => t('이 코스로 바꾸기 ({n}곳)', {'n': n}),
      AssistantActionType.add => t('{n}곳 코스에 더하기', {'n': n}),
      _ => t('{n}곳 코스에서 빼기', {'n': n}),
    };
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    final krw = context.translator.krw;
    final d = ref.watch(courseDraftProvider).draft;
    final groups = d.placeIds.isNotEmpty
        ? [assistantExamples[2], assistantExamples[0], assistantExamples[1]]
        : assistantExamples;
    final ai = _turns.any(
      (m) =>
          m.reply != null &&
          m.reply!.engine != 'keyword' &&
          m.reply!.engine != 'none',
    );
    return Semantics(
      label: t('여행 비서'),
      scopesRoute: true,
      explicitChildNodes: true,
      child: Material(
        color: k.surface,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: k.line)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '✨ ${t('여행 비서')}',
                          style: label(context, w: FontWeight.w700),
                        ),
                        Text(
                          t('앱에 있는 장소·날씨·혼잡 예측으로 코스를 짜고 고쳐요'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: micro(context),
                        ),
                      ],
                    ),
                  ),
                  if (_turns.isNotEmpty)
                    TextLink(
                      t('새 대화'),
                      small: true,
                      color: k.fgSubtle,
                      onPressed: () => _set([]),
                    ),
                  Pressable(
                    onTap: () => Navigator.of(context).maybePop(),
                    semanticLabel: t('닫기'),
                    borderRadius: BorderRadius.circular(36),
                    builder: (_, s) => SizedBox(
                      width: 36,
                      height: 36,
                      child: Center(
                        child: Text(
                          '✕',
                          style: label(context, color: k.fgSubtle),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                children: [
                  if (_turns.isEmpty) ...[
                    Text(
                      t('어떤 여행을 원하세요? 날짜·함께 가는 사람·하고 싶은 것을 말해 주세요.'),
                      style: label(context, color: k.fgMuted),
                    ),
                    for (final g in groups) ...[
                      const SizedBox(height: 8),
                      Text(
                        '${t(g.title)}${g.key == 'edit' && d.placeIds.isNotEmpty ? ' · ${t('지금 코스 {n}곳', {'n': d.placeIds.length})}' : ''}',
                        style: micro(context, w: FontWeight.w600),
                      ),
                      for (final x in g.items)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Opacity(
                            opacity: g.key == 'edit' && d.placeIds.isEmpty
                                ? 0.4
                                : 1,
                            child: Pressable(
                              onTap: g.key == 'edit' && d.placeIds.isEmpty
                                  ? null
                                  : () => _send(t(x)),
                              borderRadius: BorderRadius.circular(16),
                              builder: (_, s) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: s.hovered ? k.line : k.fill,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(
                                  t(x),
                                  style: caption(context, color: k.fg),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                    if (d.placeIds.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          t('코스 다듬기는 장소를 담은 뒤에 쓸 수 있어요'),
                          style: micro(context),
                        ),
                      ),
                  ],
                  for (final m in _turns) ...[
                    const SizedBox(height: 12),
                    if (m.role == 'user')
                      Align(
                        alignment: Alignment.centerRight,
                        child: FractionallySizedBox(
                          widthFactor: .85,
                          alignment: Alignment.centerRight,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: k.primary,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                m.text,
                                style: label(context, color: Colors.white),
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      _reply(context, m, krw),
                  ],
                  if (_busy)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: StatusLine(
                        '✨ ${_slow ? t('조건이 많아 꼼꼼히 생각하고 있어요 — 1분 넘게 걸릴 수 있어요') : t('코스를 생각하는 중…')}',
                      ),
                    ),
                ],
              ),
            ),
            if (ai)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                child: WxCredit(
                  spec: specFromSrc(
                    d.startDate != null
                        ? [
                            for (final x in tripDates(d, ctx.today))
                              ctx.weather?.zones['JC']?[x]?.src,
                          ]
                        : const [],
                    how: const [WxHow.ai],
                  ),
                ),
              ),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: k.line)),
              ),
              child: Row(
                children: [
                  Expanded(
                    // Assistant.tsx `aria-label` — the placeholder alone is
                    // gone once text is typed.
                    child: FieldName(
                      t('여행 비서에게 말하기'),
                      child: TextField(
                        controller: _text,
                        maxLength: 500,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: _send,
                        decoration: InputDecoration(
                          counterText: '',
                          isDense: true,
                          hintText: t('예: 둘째 날은 바다 말고 오름으로'),
                          hintStyle: body(context, color: k.fgDisabled),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(color: k.line),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(color: k.line),
                          ),
                        ),
                        style: body(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Opacity(
                    opacity: _busy || _text.text.trim().isEmpty ? 0.4 : 1,
                    child: Pressable(
                      onTap: _busy || _text.text.trim().isEmpty
                          ? null
                          : () => _send(_text.text),
                      semanticLabel: t('보내기'),
                      borderRadius: BorderRadius.circular(16),
                      disabledOpacity: 1,
                      builder: (_, s) => Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: k.primary,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          t('보내기'),
                          style: label(
                            context,
                            color: Colors.white,
                            w: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _reply(
    BuildContext context,
    AssistantTurn m,
    String Function(String) krw,
  ) {
    final k = context.tokens;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    final r = m.reply;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: m.error ? k.dangerWeak : k.fill,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            (m.error ? m.text : krw(m.text)).isNotEmpty
                ? (m.error ? m.text : krw(m.text))
                : t('알맞은 답을 찾지 못했어요. 조금 다르게 말해 주세요.'),
            style: label(context, color: m.error ? k.danger : k.fg),
          ),
        ),
        if (r?.level == 'deep' &&
            (r?.engine == 'openai' || r?.engine == 'gemini'))
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
            child: Text('✦ ${t('조건을 꼼꼼히 따져 답했어요')}', style: micro(context)),
          ),
        if (r != null && r.places.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final p in r.places)
                  MiniChip(
                    filled: false,
                    label:
                        '📍 ${ctx.byId[p.id]?.name ?? p.name}${p.reason.isNotEmpty ? ' · ${krw(p.reason)}' : ''}',
                    onPressed: () => ctx.openPlace(context, p.id),
                  ),
              ],
            ),
          ),
        if (r != null && r.action.type != AssistantActionType.none)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Opacity(
                  opacity: m.applied ? 0.7 : 1,
                  child: Pressable(
                    onTap: m.applied ? null : () => _apply(m),
                    borderRadius: BorderRadius.circular(12),
                    disabledOpacity: 1,
                    builder: (_, s) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: m.applied ? k.fill : k.primary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        m.applied
                            ? '✓ ${t('적용했어요')}'
                            : '${_actionLabel(r)}${r.action.startDate != null ? ' · ${r.action.startDate}~${r.action.endDate ?? ''}' : ''}',
                        style: caption(
                          context,
                          color: m.applied ? k.fgSubtle : Colors.white,
                          w: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                if (m.applied && r.action.type == AssistantActionType.replace)
                  TextLink(
                    t('생성된 일정 보기'),
                    small: true,
                    onPressed: () {
                      Navigator.of(context).maybePop();
                      ctx.goTab(CourseTab.itinerary);
                    },
                  ),
              ],
            ),
          ),
        if (r?.engine == 'keyword')
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(t('AI 없이 이름으로만 찾은 결과예요'), style: micro(context)),
          ),
      ],
    );
  }
}
