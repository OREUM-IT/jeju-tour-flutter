/// 취향 상담 (client/features/taste/TasteChat.tsx) — 띠 · 떠 있는 버튼 · 창.
/// POST /api/taste-chat/:theme. Replies are formatted lightly: **bold**,
/// | tables |, and only the cards' own URLs become links.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../data/providers.dart';
import '../../../i18n/i18n.dart';
import '../../../theme/breakpoints.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/bilingual.dart';
import '../../../ui/common.dart' show openLink;
import '../../../ui/icons/oreum_icons.dart';
import '../../../ui/pressable.dart';
import 'taste_logic.dart';

/// Links a card to the app's place list (when the screen knows the place).
class TastePlaceActions {
  const TastePlaceActions({
    required this.has,
    required this.inCourse,
    required this.onOpen,
    required this.onToggle,
  });
  final bool Function(String placeId) has;
  final bool Function(String placeId) inCourse;
  final void Function(String placeId) onOpen;
  final void Function(String placeId) onToggle;
}

/// 테마 화면 안의 띠 — 연결된 상담마다 여는 버튼.
class TasteChatBanner extends StatelessWidget {
  const TasteChatBanner({
    super.key,
    required this.themes,
    required this.onOpen,
  });
  final List<TasteTheme> themes;
  final ValueChanged<TasteTheme> onOpen;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final ready = themes.where(tasteUi.containsKey).toList();
    if (ready.isEmpty) return const SizedBox.shrink();
    return Semantics(
      label: t('취향 상담'),
      container: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: k.fill,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                OreumIcon('chat', size: 20, color: k.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    t('취향 상담'),
                    style: OreumType.body
                        .weight(FontWeight.w700)
                        .copyWith(color: k.fg),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              t('유튜버 소개와 네이버 방문자 리뷰로, 취향에 맞는 곳을 대화로 같이 찾아요'),
              style: OreumType.caption.copyWith(color: k.fgMuted),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (var i = 0; i < ready.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: Pressable(
                      key: ValueKey('taste-open-${ready[i].name}'),
                      onTap: () => onOpen(ready[i]),
                      pressScale: .98,
                      borderRadius: BorderRadius.circular(12),
                      builder: (_, s) => Container(
                        constraints: const BoxConstraints(minHeight: 44),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: s.hovered ? k.fillWeak : k.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: k.line),
                        ),
                        child: Text(
                          '${tasteUi[ready[i]]!.icon} ${t(tasteUi[ready[i]]!.title)}',
                          textAlign: TextAlign.center,
                          style: OreumType.label
                              .weight(FontWeight.w600)
                              .copyWith(color: k.fg),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 화면 오른쪽 아래에 떠 있는 버튼 — 마지막에 보던 상담을 연다.
class TasteChatFab extends StatelessWidget {
  const TasteChatFab({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    return Pressable(
      key: const ValueKey('taste-fab'),
      onTap: onPressed,
      semanticLabel: t('{name} 열기', {'name': t('취향 상담')}),
      borderRadius: BorderRadius.circular(999),
      builder: (_, s) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: s.hovered ? k.primaryStrong : k.primary,
          borderRadius: BorderRadius.circular(999),
          boxShadow: const [
            BoxShadow(
              color: Color(0x26000000),
              blurRadius: 15,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const OreumIcon('chat', size: 20, color: Colors.white),
            const SizedBox(width: 6),
            Text(
              t('취향 상담'),
              style: OreumType.label
                  .weight(FontWeight.w600)
                  .copyWith(color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens the consultation panel (sheet below 640, centred window above);
/// [themes] can be switched inside — each keeps its own history.
Future<void> showTasteChat(
  BuildContext context, {
  required TasteTheme theme,
  required List<TasteTheme> themes,
  required TastePlaceActions place,
  ValueChanged<TasteTheme>? onTheme,
}) {
  final wide = MediaQuery.sizeOf(context).width >= Breakpoints.sm;
  Widget panel(BuildContext _) => _TasteSwitcher(
    initial: theme,
    themes: themes,
    place: place,
    onTheme: onTheme,
  );
  if (!wide) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: context.tokens.surface,
      barrierColor: const Color(0x66191F28),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      builder: (c) =>
          SizedBox(height: MediaQuery.sizeOf(c).height * .88, child: panel(c)),
    );
  }
  return showDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierColor: const Color(0x66191F28),
    builder: (c) => Dialog(
      insetPadding: const EdgeInsets.all(16),
      backgroundColor: context.tokens.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: MediaQuery.sizeOf(c).height * .8,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(c).height * .8,
          child: panel(c),
        ),
      ),
    ),
  );
}

class _TasteSwitcher extends StatefulWidget {
  const _TasteSwitcher({
    required this.initial,
    required this.themes,
    required this.place,
    this.onTheme,
  });
  final TasteTheme initial;
  final List<TasteTheme> themes;
  final TastePlaceActions place;
  final ValueChanged<TasteTheme>? onTheme;

  @override
  State<_TasteSwitcher> createState() => _TasteSwitcherState();
}

class _TasteSwitcherState extends State<_TasteSwitcher> {
  late TasteTheme _theme = widget.initial;

  @override
  Widget build(BuildContext context) => IndexedStack(
    index: widget.themes.indexOf(_theme).clamp(0, widget.themes.length - 1),
    children: [
      for (final th in widget.themes)
        TasteChatPanel(
          key: ValueKey('taste-panel-${th.name}'),
          theme: th,
          themes: widget.themes,
          place: widget.place,
          onClose: () => Navigator.of(context).maybePop(),
          onTheme: (next) {
            setState(() => _theme = next);
            widget.onTheme?.call(next);
          },
        ),
    ],
  );
}

/// One consultation (TasteChatPanel). Its turns live in [tasteHistories], so
/// an answer that arrives after closing is kept.
class TasteChatPanel extends ConsumerStatefulWidget {
  const TasteChatPanel({
    super.key,
    required this.theme,
    required this.place,
    required this.onClose,
    this.themes = const [],
    this.onTheme,
  });
  final TasteTheme theme;
  final TastePlaceActions place;
  final VoidCallback onClose;
  final List<TasteTheme> themes;
  final ValueChanged<TasteTheme>? onTheme;

  @override
  ConsumerState<TasteChatPanel> createState() => _TasteChatPanelState();
}

/// Requests in flight per theme (start time), kept outside the panel so a
/// closed and reopened panel still shows 기다리는 중 and refuses a second send
/// (TasteChat.tsx keeps each panel mounted while closed).
final Map<TasteTheme, DateTime> tastePending = {};

/// Notifies open panels when [tasteHistories] or [tastePending] change.
final TasteSessions tasteSessions = TasteSessions();

class TasteSessions extends ChangeNotifier {
  void changed() => notifyListeners();
}

void _notifyTaste() => tasteSessions.changed();

const _tasteSlowAfter = Duration(seconds: 8);

/// px-3 py-2.5 inside the web's 1 px border. The outline here is painted
/// over the field's edge and takes no room, so the border's pixel is part of
/// the padding.
const _inputPadding = EdgeInsets.symmetric(horizontal: 13, vertical: 11);

class _TasteChatPanelState extends ConsumerState<TasteChatPanel> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  final _lastAnswer = GlobalKey();
  Timer? _slowTimer;

  List<TasteTurn> get _turns => tasteHistories[widget.theme] ?? const [];
  DateTime? get _pendingSince => tastePending[widget.theme];
  bool get _busy => _pendingSince != null;
  bool get _slow {
    final since = _pendingSince;
    return since != null && DateTime.now().difference(since) >= _tasteSlowAfter;
  }

  @override
  void initState() {
    super.initState();
    tasteSessions.addListener(_onSessions);
    _armSlowTimer();
  }

  @override
  void didUpdateWidget(TasteChatPanel old) {
    super.didUpdateWidget(old);
    if (old.theme != widget.theme) _onSessions();
  }

  void _onSessions() {
    if (!mounted) return;
    setState(() {});
    _armSlowTimer();
    _scrollAfterChange();
  }

  /// Shows the slow line once the pending request passes 8 s, counted from
  /// the request start so a reopened panel restores it.
  void _armSlowTimer() {
    _slowTimer?.cancel();
    final since = _pendingSince;
    if (since == null) return;
    final left = _tasteSlowAfter - DateTime.now().difference(since);
    if (left <= Duration.zero) return;
    _slowTimer = Timer(left, () {
      if (mounted) setState(() {});
    });
  }

  /// TasteChat.tsx:189-193 — a new answer is shown from its first line; the
  /// user's turn and the busy line scroll to the end.
  void _scrollAfterChange() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final turns = _turns;
      final answerCtx = _lastAnswer.currentContext;
      if (turns.isNotEmpty &&
          !turns.last.isUser &&
          !_busy &&
          answerCtx != null) {
        Scrollable.ensureVisible(
          answerCtx,
          alignment: 0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
        return;
      }
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  void _update(List<TasteTurn> next) {
    tasteHistories[widget.theme] = next;
    _notifyTaste();
  }

  @override
  void dispose() {
    tasteSessions.removeListener(_onSessions);
    _slowTimer?.cancel();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send(String raw) async {
    final q = tasteQuestion(raw);
    final theme = widget.theme;
    if (q.isEmpty || tastePending.containsKey(theme)) return;
    final next = [
      ...tasteHistories[theme] ?? const <TasteTurn>[],
      TasteTurn.user(q),
    ];
    tasteHistories[theme] = next;
    tastePending[theme] = DateTime.now();
    _text.clear();
    _notifyTaste();
    final messages = tasteRequestMessages(next);
    final locale = I18nScope.of(context).locale.code;
    final t = context.translator;
    final api = ref.read(apiClientProvider);
    List<TasteTurn> current() => tasteHistories[theme] ?? const [];
    try {
      final data = await api.post('/taste-chat/${theme.name}', {
        'messages': messages,
        'locale': locale,
      });
      final r = TasteChatReply.fromJson(data);
      tasteHistories[theme] = [
        ...current(),
        TasteTurn.assistant(r.reply, reply: r),
      ];
    } catch (e) {
      final m = e is ApiException ? e.message : ApiClient.fallbackMessage;
      tasteHistories[theme] = [
        ...current(),
        TasteTurn.assistant('${t('답을 받지 못했어요')}: ${t(m)}', error: true),
      ];
    } finally {
      tastePending.remove(theme);
      _notifyTaste();
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final ui = tasteUi[widget.theme];
    if (ui == null) return const SizedBox.shrink();
    // Card buttons show whether the place is in the course.
    ref.watch(courseDraftProvider);
    final turns = _turns;
    final switchable =
        widget.onTheme != null &&
        widget.themes.where(tasteUi.containsKey).length > 1;
    // The message input (rounded-2xl border border-line bg-surface ·
    // focus:ring-2 focus:ring-primary-bright/40) draws its one outline
    // itself: every state is set, or the theme's enabled and focused
    // outlines show as a second one.
    OutlineInputBorder inputOutline(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: color, width: width),
          gapPadding: 0,
        );
    final inputRest = inputOutline(k.line);
    final inputFocused = inputOutline(k.primaryBright.withValues(alpha: .4), 2);
    return Semantics(
      label: t(ui.title),
      scopesRoute: true,
      explicitChildNodes: true,
      child: Material(
        color: k.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
                        Row(
                          children: [
                            OreumIcon('chat', size: 16, color: k.primary),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                t(ui.title),
                                style: OreumType.label
                                    .weight(FontWeight.w700)
                                    .copyWith(color: k.fg),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          t(ui.sub),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: OreumType.micro.copyWith(color: k.fgSubtle),
                        ),
                      ],
                    ),
                  ),
                  if (turns.isNotEmpty)
                    Pressable(
                      onTap: _busy ? null : () => _update(const []),
                      builder: (_, _) => Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 8,
                        ),
                        child: Text(
                          t('새 대화'),
                          style: OreumType.caption.copyWith(
                            color: k.fgSubtle,
                            decoration: TextDecoration.underline,
                            decorationColor: k.fgSubtle,
                          ),
                        ),
                      ),
                    ),
                  Pressable(
                    onTap: widget.onClose,
                    semanticLabel: t('닫기'),
                    borderRadius: BorderRadius.circular(999),
                    builder: (_, s) => Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: s.hovered ? k.fill : null,
                        shape: BoxShape.circle,
                      ),
                      child: OreumIcon('x', size: 20, color: k.fgSubtle),
                    ),
                  ),
                ],
              ),
            ),
            if (switchable)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: _Segment(
                  value: widget.theme,
                  options: [
                    for (final th in widget.themes.where(tasteUi.containsKey))
                      (th, '${tasteUi[th]!.icon} ${t(tasteUi[th]!.short)}'),
                  ],
                  onChanged: (th) {
                    if (th != widget.theme) widget.onTheme!(th);
                  },
                ),
              ),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  children: [
                    if (turns.isEmpty) ..._intro(context, ui),
                    for (final (i, m) in turns.indexed)
                      if (i == turns.length - 1 && !m.isUser)
                        KeyedSubtree(
                          key: _lastAnswer,
                          child: _turn(context, ui, m),
                        )
                      else
                        _turn(context, ui, m),
                    if (_busy)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Row(
                          children: [
                            OreumIcon('sparkles', size: 16, color: k.fgSubtle),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                _slow
                                    ? t('자료를 꼼꼼히 읽고 있어요 — 30초쯤 걸릴 수 있어요')
                                    : t(ui.busy),
                                style: OreumType.caption.copyWith(
                                  color: k.fgSubtle,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: k.line)),
              ),
              child: Text(
                t(ui.notice),
                style: OreumType.micro.copyWith(color: k.fgSubtle),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                12,
                6,
                12,
                12 + MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: Row(
                children: [
                  Expanded(
                    // aria-label; the placeholder stays the hint.
                    child: Semantics(
                      label: t('{name}에 말하기', {'name': t(ui.title)}),
                      child: TextField(
                        key: const ValueKey('taste-input'),
                        controller: _text,
                        maxLength: TasteLimits.userChars,
                        textInputAction: TextInputAction.send,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: _send,
                        style: OreumType.body.copyWith(color: k.fg),
                        decoration: InputDecoration(
                          isDense: true,
                          filled: true,
                          fillColor: k.surface,
                          hoverColor: Colors.transparent,
                          contentPadding: _inputPadding,
                          border: inputRest,
                          enabledBorder: inputRest,
                          disabledBorder: inputRest,
                          errorBorder: inputRest,
                          focusedBorder: inputFocused,
                          focusedErrorBorder: inputFocused,
                          counterText: '',
                          hintText: t(ui.placeholder),
                          hintStyle: OreumType.body.copyWith(
                            color: k.fgDisabled,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Pressable(
                    key: const ValueKey('taste-send'),
                    onTap: _busy || _text.text.trim().isEmpty
                        ? null
                        : () => _send(_text.text),
                    borderRadius: BorderRadius.circular(16),
                    builder: (_, _) => Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: k.primary,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        t('보내기'),
                        style: OreumType.label
                            .weight(FontWeight.w600)
                            .copyWith(color: Colors.white),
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

  List<Widget> _intro(BuildContext context, TasteThemeUi ui) {
    final k = context.tokens;
    final t = context.t;
    return [
      Text(t(ui.intro), style: OreumType.label.copyWith(color: k.fgMuted)),
      for (final g in ui.examples) ...[
        const SizedBox(height: 12),
        Text(
          t(g.title),
          style: OreumType.micro
              .weight(FontWeight.w600)
              .copyWith(color: k.fgSubtle),
        ),
        for (final x in g.items)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Pressable(
              onTap: () => _send(t(x)),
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
                  style: OreumType.caption.copyWith(color: k.fg),
                ),
              ),
            ),
          ),
      ],
    ];
  }

  Widget _turn(BuildContext context, TasteThemeUi ui, TasteTurn m) {
    final k = context.tokens;
    final t = context.t;
    if (m.isUser) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Align(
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
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                    bottomLeft: Radius.circular(16),
                    bottomRight: Radius.circular(6),
                  ),
                ),
                child: Text(
                  m.text,
                  style: OreumType.label.copyWith(color: Colors.white),
                ),
              ),
            ),
          ),
        ),
      );
    }
    final cards = m.reply?.cards ?? const <TasteChatCard>[];
    final notice = tasteTurnNotice(m, empty: ui.empty, t: t);
    const bubble = BorderRadius.only(
      topLeft: Radius.circular(16),
      topRight: Radius.circular(16),
      bottomRight: Radius.circular(16),
      bottomLeft: Radius.circular(6),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: FractionallySizedBox(
        widthFactor: .94,
        alignment: Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (m.text.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: m.error ? k.dangerWeak : k.fill,
                  borderRadius: bubble,
                ),
                child: m.error
                    ? Text(
                        m.text,
                        style: OreumType.label.copyWith(color: k.danger),
                      )
                    : ReplyText(
                        text: context.translator.krw(m.text),
                        links: cardLinks(cards),
                      ),
              ),
            if (notice.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(color: k.fill, borderRadius: bubble),
                child: Text(
                  notice,
                  style: OreumType.label.copyWith(color: k.fgMuted),
                ),
              ),
            if (cards.isNotEmpty)
              Semantics(
                label: t('답에 나온 곳'),
                container: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final c in cards)
                      _PlaceCard(
                        card: c,
                        leadLabel: ui.leadLabel,
                        place: widget.place,
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Segment<T> extends StatelessWidget {
  const _Segment({
    required this.value,
    required this.options,
    required this.onChanged,
  });
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: k.fill,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: Pressable(
                onTap: () => onChanged(options[i].$1),
                toggled: options[i].$1 == value,
                borderRadius: BorderRadius.circular(12),
                builder: (_, _) {
                  final on = options[i].$1 == value;
                  return Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: on ? k.surface : null,
                      borderRadius: BorderRadius.circular(12),
                      border: on ? Border.all(color: k.line) : null,
                    ),
                    child: Text(
                      options[i].$2,
                      style: OreumType.label
                          .weight(on ? FontWeight.w600 : FontWeight.w500)
                          .copyWith(color: on ? k.fg : k.fgMuted),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Reply text — line breaks kept, # headings bold, consecutive | rows as a
/// sideways-scrolling table.
class ReplyText extends StatelessWidget {
  const ReplyText({super.key, required this.text, required this.links});
  final String text;
  final Set<String> links;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final base = OreumType.label.copyWith(color: k.fg);
    List<InlineSpan> spans(String line, {bool bold = false}) => [
      for (final part in inlineParts(line, links))
        switch (part.kind) {
          InlineKind.bold => TextSpan(
            text: part.text,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          InlineKind.link => WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: GestureDetector(
              onTap: () => openLink(context, part.text),
              child: Text(
                part.text,
                style: base
                    .weight(FontWeight.w600)
                    .copyWith(
                      color: k.primary,
                      decoration: TextDecoration.underline,
                      decorationColor: k.primary,
                    ),
              ),
            ),
          ),
          InlineKind.text => TextSpan(
            text: part.text,
            style: bold ? const TextStyle(fontWeight: FontWeight.w600) : null,
          ),
        },
    ];
    final blocks = replyBlocks(text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var b = 0; b < blocks.length; b++) ...[
          if (b > 0) const SizedBox(height: 8),
          if (blocks[b].table case final rows?)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Table(
                defaultColumnWidth: const IntrinsicColumnWidth(),
                border: TableBorder(
                  horizontalInside: BorderSide(color: k.line),
                ),
                children: [
                  for (var r = 0; r < rows.length; r++)
                    TableRow(
                      children: [
                        for (var c = 0; c < _cols(rows); c++)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            child: Text.rich(
                              TextSpan(
                                children: spans(
                                  c < rows[r].length ? rows[r][c] : '',
                                ),
                                style: r == 0
                                    ? const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      )
                                    : null,
                              ),
                              style: OreumType.caption.copyWith(color: k.fg),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            )
          else
            Text.rich(
              TextSpan(
                children: [
                  for (var i = 0; i < blocks[b].lines!.length; i++) ...[
                    if (i > 0) const TextSpan(text: '\n'),
                    if (headingText(blocks[b].lines![i]) case final h?)
                      ...spans(h, bold: true)
                    else
                      ...spans(blocks[b].lines![i]),
                  ],
                ],
              ),
              style: base,
            ),
        ],
      ],
    );
  }

  static int _cols(List<List<String>> rows) =>
      rows.fold(0, (m, r) => r.length > m ? r.length : m);
}

class _PlaceCard extends StatelessWidget {
  const _PlaceCard({
    required this.card,
    required this.leadLabel,
    required this.place,
  });
  final TasteChatCard card;
  final String leadLabel;
  final TastePlaceActions place;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final linked = card.placeId != null && place.has(card.placeId!)
        ? card.placeId
        : null;
    final added = linked != null && place.inCourse(linked);
    Widget chip(
      String label,
      VoidCallback onTap, {
      String? icon,
      bool primary = false,
      bool weak = false,
    }) => Pressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      builder: (_, s) => Container(
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: primary
              ? (weak ? k.primaryWeak : k.primary)
              : (s.hovered ? k.line : k.fill),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              OreumIcon(
                icon,
                size: 14,
                strokeWidth: 2.2,
                color: primary ? (weak ? k.primaryStrong : Colors.white) : k.fg,
              ),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: OreumType.caption
                  .weight(FontWeight.w600)
                  .copyWith(
                    color: primary
                        ? (weak ? k.primaryStrong : Colors.white)
                        : k.fg,
                  ),
            ),
          ],
        ),
      ),
    );
    final dt = OreumType.caption.weight(FontWeight.w600).copyWith(color: k.fg);
    final dd = OreumType.caption.copyWith(color: k.fgMuted);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DefaultTextStyle.merge(
            style: OreumType.label
                .weight(FontWeight.w700)
                .copyWith(color: k.fg),
            child: Bilingual(card.name),
          ),
          const SizedBox(height: 2),
          Text(
            '${t(card.region)} · ${Bilingual.label(context, card.address)}',
            style: dd,
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t(leadLabel), style: dt),
              const SizedBox(width: 8),
              Expanded(child: Text(t(card.lead), style: dd)),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('유튜버 소개'), style: dt),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${card.youtuber}${card.reviews > 0 ? ' · ${t('네이버 리뷰 {n}건', {'n': card.reviews})}' : ''}',
                  style: dd,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (linked != null) ...[
                chip(
                  added ? t('코스에 담았어요') : t('코스에 담기'),
                  () => place.onToggle(linked),
                  icon: added ? 'check' : 'plus',
                  primary: true,
                  weak: added,
                ),
                chip(t('장소 정보'), () => place.onOpen(linked)),
              ],
              if (card.videoUrl.isNotEmpty)
                chip(
                  t('소개 영상'),
                  () => openLink(context, card.videoUrl),
                  icon: 'play',
                ),
              if (card.naverUrl.isNotEmpty)
                chip(t('네이버 리뷰'), () => openLink(context, card.naverUrl)),
              chip(
                t('지도에서 찾기'),
                () => openLink(context, mapSearchUrl(card.name)),
                icon: 'map-pin',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
