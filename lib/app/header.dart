/// 머리줄 (components/Header.tsx) — 로고 · 메뉴(≥1280) · 언어 · 계정 ·
/// 화면 모드 · 설명. 56 px, 64 px from 1024; sticky with a line under it.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../i18n/i18n.dart';
import '../theme/breakpoints.dart';
import '../theme/theme_controller.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import '../ui/icons/brand_marks.dart';
import '../ui/icons/oreum_icons.dart';
import '../ui/pressable.dart';
import 'intents.dart';
import 'menus.dart';
import 'saved_products.dart';

/// ENGINE_LABEL — the server's first translation engine.
const mtEngineLabel = {'google': 'Google', 'gemini': 'Gemini', 'openai': 'GPT'};

class AppHeader extends ConsumerWidget {
  const AppHeader({super.key, required this.view});

  /// The current view (menuOf highlights the menu).
  final AppView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.tokens;
    final w = MediaQuery.sizeOf(context).width;
    final intents = ref.read(appIntentsProvider);
    final signedIn = ref.watch(
      authControllerProvider.select((a) => a.state.signedIn),
    );
    final nickname = ref.watch(
      memberNicknameProvider.select((m) => m.nickname),
    );
    final savedCount = ref.watch(savedProductsProvider.select((s) => s.count));
    final accountLabel = signedIn && nickname.isNotEmpty
        ? context.t('{nickname} 님', {'nickname': nickname})
        : context.t(signedIn ? '내 계정' : '로그인');
    final h = Breakpoints.headerHeight(w);
    final padL = w >= Breakpoints.md
        ? 24.0
        : w >= Breakpoints.xs400
        ? 16.0
        : 12.0;
    final padR = w >= Breakpoints.md
        ? 16.0
        : w >= Breakpoints.xs400
        ? 8.0
        : 4.0;
    final sm = w >= Breakpoints.sm;
    final current = menuOf(view);

    final logo = Pressable(
      onTap: intents.goHome,
      semanticLabel: context.t('오름잇 첫 화면'),
      borderRadius: BorderRadius.circular(12),
      builder: (_, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const OreumLogo(),
          const SizedBox(width: 8),
          if (!signedIn || w >= Breakpoints.xs400)
            Text(
              '오름잇',
              style: OreumType.headline
                  .weight(FontWeight.w700)
                  .copyWith(color: k.fg),
            ),
          if (sm) ...[
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                'OREUM IT',
                style: OreumType.micro
                    .weight(FontWeight.w700)
                    .copyWith(color: k.fgSubtle, letterSpacing: 12 * .14),
              ),
            ),
          ],
        ],
      ),
    );

    Widget menuButton(MenuItem m) {
      final on = current == m.view;
      final course = m.view == AppView.course;
      return Padding(
        padding: const EdgeInsets.only(right: 4),
        child: Pressable(
          onTap: () => intents.goMenu(m.view),
          selected: on,
          semanticLabel: context.t(m.label),
          borderRadius: BorderRadius.circular(12),
          builder: (_, s) {
            final bg = course
                ? (on ? k.primaryStrong : k.primary)
                : on
                ? k.primaryWeak
                : s.hovered
                ? k.fill
                : null;
            final fg = course
                ? Colors.white
                : on
                ? k.primaryStrong
                : s.hovered
                ? k.fg
                : k.fgMuted;
            return Container(
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.t(m.label),
                    style: OreumType.label
                        .weight(
                          on || course ? FontWeight.w600 : FontWeight.w500,
                        )
                        .copyWith(color: fg),
                  ),
                  if (m.view == AppView.saved && savedCount > 0) ...[
                    const SizedBox(width: 6),
                    Opacity(
                      opacity: .8,
                      child: Text(
                        '$savedCount',
                        style: OreumType.label
                            .weight(FontWeight.w600)
                            .copyWith(
                              color: fg,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      );
    }

    final account = Pressable(
      onTap: intents.openAccount,
      semanticLabel: signedIn && nickname.isNotEmpty
          ? '$accountLabel · ${context.t('내 계정')}'
          : accountLabel,
      tooltip: accountLabel,
      borderRadius: BorderRadius.circular(12),
      builder: (_, s) => Container(
        constraints: BoxConstraints(
          minHeight: 44,
          minWidth: signedIn || sm ? 0 : 44,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: signedIn && !sm ? 4 : (sm ? 8 : 0),
        ),
        decoration: BoxDecoration(
          color: s.hovered ? k.fill : null,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            OreumIcon('user', size: 20, color: k.fg),
            if (signedIn || sm) ...[
              const SizedBox(width: 4),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: signedIn ? 112 : double.infinity,
                ),
                child: Text(
                  accountLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: OreumType.caption
                      .weight(FontWeight.w600)
                      .copyWith(color: k.fg),
                ),
              ),
            ],
          ],
        ),
      ),
    );

    final guide = sm
        ? Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Pressable(
              onTap: intents.openGuide,
              semanticLabel: context.t('설명'),
              borderRadius: BorderRadius.circular(12),
              pressScale: .98,
              builder: (_, s) => Container(
                constraints: const BoxConstraints(minHeight: 40),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: k.primaryWeak,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GuideIcon(size: 18, color: k.primaryStrong),
                    const SizedBox(width: 6),
                    Text(
                      context.t('설명'),
                      style: OreumType.label
                          .weight(FontWeight.w600)
                          .copyWith(color: k.primaryStrong),
                    ),
                  ],
                ),
              ),
            ),
          )
        : _Ctrl(
            onTap: intents.openGuide,
            semanticLabel: context.t('설명 · 이용안내'),
            children: [
              GuideIcon(size: 20, color: k.primary),
              Text(
                context.t('설명'),
                style: OreumType.micro
                    .weight(FontWeight.w700)
                    .copyWith(color: k.fgMuted, height: 1.25),
              ),
            ],
          );

    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Container(
        height: h + 1,
        decoration: BoxDecoration(
          color: k.surface.withValues(alpha: .95),
          border: Border(bottom: BorderSide(color: k.line)),
        ),
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Breakpoints.contentMax),
          child: SizedBox(
            height: h,
            child: Padding(
              padding: EdgeInsets.only(left: padL, right: padR),
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(child: logo),
                        if (Breakpoints.desktopMenu(w)) ...[
                          const SizedBox(width: 24),
                          for (final m in menus) menuButton(m),
                        ],
                      ],
                    ),
                  ),
                  const LocaleSwitch(),
                  const SizedBox(width: 2),
                  account,
                  const SizedBox(width: 2),
                  const ThemeSwitch(),
                  const SizedBox(width: 2),
                  guide,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// CTRL — 44 px high grey control, label column from 640.
class _Ctrl extends StatelessWidget {
  const _Ctrl({
    required this.onTap,
    required this.children,
    this.semanticLabel,
    this.expanded,
  });
  final VoidCallback onTap;
  final List<Widget> children;
  final String? semanticLabel;
  final bool? expanded;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final sm = context.screen.sm;
    return Semantics(
      expanded: expanded,
      child: Pressable(
        onTap: onTap,
        semanticLabel: semanticLabel,
        borderRadius: BorderRadius.circular(12),
        builder: (_, s) => Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: EdgeInsets.symmetric(horizontal: sm ? 8 : 4),
          decoration: BoxDecoration(
            color: s.hovered || s.pressed ? k.fill : null,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) SizedBox(width: sm ? 6 : 4),
                children[i],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// CTRL_LABEL — two stacked uppercase micro words (≥640 only).
Widget _ctrlLabel(BuildContext context, List<String> words) {
  final k = context.tokens;
  return ExcludeSemantics(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final w in words)
          Text(
            w.toUpperCase(),
            style: OreumType.micro
                .weight(FontWeight.w700)
                .copyWith(color: k.fgMuted, height: 1.25, letterSpacing: .3),
          ),
      ],
    ),
  );
}

/// A small menu under its button (usePopover): Esc and an outside tap close
/// it. Below 640 [narrowRight] pins it to the header's right edge.
///
/// From the keyboard it behaves as the web's list, which follows its button
/// in the page (Header.tsx: Escape on `window`, the list right after the
/// button): the open menu takes the focus, Tab goes from the button through
/// the menu's rows in reading order and on to the next header control
/// (it is not kept inside), Esc closes it from the button or from a row, and
/// the focus is then back on the button.
class HeaderPopover extends StatefulWidget {
  const HeaderPopover({
    super.key,
    required this.anchor,
    required this.menu,
    required this.width,
    this.narrowRight = false,
    this.onOpen,
  });

  final Widget Function(BuildContext context, bool open, VoidCallback toggle)
  anchor;
  final Widget Function(BuildContext context, VoidCallback close) menu;
  final double width;
  final bool narrowRight;
  final VoidCallback? onOpen;

  @override
  State<HeaderPopover> createState() => _HeaderPopoverState();
}

class _HeaderPopoverState extends State<HeaderPopover> {
  final _controller = OverlayPortalController();
  final _link = LayerLink();
  final _group = Object();

  /// The panel itself: it takes the focus when the menu opens, so that Esc
  /// and Tab start from the menu and no row is activated by a stray Enter.
  final _panelFocus = FocusNode(debugLabel: 'header menu', skipTraversal: true);

  /// Around the button, to know whether it holds the focus and to find it.
  final _anchorFocus = FocusNode(
    debugLabel: 'header menu button',
    canRequestFocus: false,
    skipTraversal: true,
  );

  /// Whether the button held the focus when the menu opened (Enter / Space).
  bool _openedByKey = false;

  @override
  void dispose() {
    _panelFocus.dispose();
    _anchorFocus.dispose();
    super.dispose();
  }

  void _toggle() {
    if (_controller.isShowing) {
      _close();
      return;
    }
    _openedByKey = _anchorFocus.hasFocus;
    setState(() {
      _controller.show();
      widget.onOpen?.call();
    });
    // The panel's node joins the focus tree when the overlay child is
    // built: ask after this frame, never during a build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _controller.isShowing && _panelFocus.context != null) {
        _panelFocus.requestFocus();
      }
    });
  }

  void _close({bool byKey = false}) {
    if (!mounted || !_controller.isShowing) return;
    // The focus moves only while it is still inside the menu (an outside tap
    // on a field keeps the focus that tap gives). It returns to the button
    // for a keyboard user: Esc, a menu opened from the focused button, or a
    // row reached with Tab. After pointer-only use nothing stays focused, so
    // no focus ring appears on the button.
    final inside = _panelFocus.hasFocus;
    final keyboard = byKey || _openedByKey || !_panelFocus.hasPrimaryFocus;
    setState(_controller.hide);
    if (!inside) return;
    final button = keyboard
        ? _anchorFocus.traversalDescendants.firstOrNull
        : null;
    if (button != null) {
      button.requestFocus();
    } else {
      FocusManager.instance.primaryFocus?.unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    // One traversal group for the button and its menu (the overlay child
    // keeps this place in the focus tree): Tab reaches the rows right after
    // the button and leaves for the next header control after the last row.
    return FocusTraversalGroup(
      child: CallbackShortcuts(
        bindings: {
          if (_controller.isShowing)
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                _close(byKey: true),
        },
        child: CompositedTransformTarget(
          link: _link,
          child: OverlayPortal(
            controller: _controller,
            overlayChildBuilder: (ctx) {
              final k = ctx.tokens;
              final size = MediaQuery.sizeOf(ctx);
              final header = Breakpoints.headerHeight(size.width);
              final panel = TapRegion(
                groupId: _group,
                onTapOutside: (_) => _close(),
                child: FocusTraversalGroup(
                  child: Focus(
                    focusNode: _panelFocus,
                    child: Material(
                      type: MaterialType.transparency,
                      child: Container(
                        width: widget.width,
                        constraints: BoxConstraints(
                          maxHeight: size.height - 72,
                        ),
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: k.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: k.line),
                        ),
                        child: SingleChildScrollView(
                          child: widget.menu(ctx, _close),
                        ),
                      ),
                    ),
                  ),
                ),
              );
              if (widget.narrowRight && size.width < Breakpoints.sm) {
                return Positioned(right: 12, top: header, child: panel);
              }
              return Positioned(
                left: 0,
                top: 0,
                child: CompositedTransformFollower(
                  link: _link,
                  targetAnchor: Alignment.bottomRight,
                  followerAnchor: Alignment.topRight,
                  offset: const Offset(0, 4),
                  child: panel,
                ),
              );
            },
            child: TapRegion(
              groupId: _group,
              child: Focus(
                focusNode: _anchorFocus,
                includeSemantics: false,
                child: widget.anchor(context, _controller.isShowing, _toggle),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One menu row — 44 px, selected = primary-weak with a check. [dense]: a
/// cell of the two-column language grid (`px-2.5 text-caption leading-tight`,
/// a 14 px check).
class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.onTap,
    required this.child,
    this.selected = false,
    this.leading,
    this.locale,
    this.dense = false,
  });
  final VoidCallback onTap;
  final Widget child;
  final bool selected;
  final Widget? leading;
  final Locale? locale;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Pressable(
      onTap: onTap,
      selected: selected,
      borderRadius: BorderRadius.circular(12),
      builder: (_, s) => Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: EdgeInsets.symmetric(horizontal: dense ? 10 : 12),
        decoration: BoxDecoration(
          color: selected
              ? k.primaryWeak
              : s.hovered
              ? k.fill
              : null,
          borderRadius: BorderRadius.circular(12),
        ),
        child: DefaultTextStyle.merge(
          style: (dense ? OreumType.caption : OreumType.label)
              .weight(selected ? FontWeight.w600 : FontWeight.w500)
              .copyWith(
                color: selected ? k.primaryStrong : k.fg,
                height: dense ? 1.25 : null,
              ),
          child: Row(
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 8)],
              Expanded(
                child: locale == null
                    ? child
                    : Localizations.override(
                        context: context,
                        locale: locale,
                        child: child,
                      ),
              ),
              if (selected) ...[
                if (dense) const SizedBox(width: 4),
                OreumIcon(
                  'check',
                  size: dense ? 14 : 16,
                  color: k.primaryStrong,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 화면 모드 — 화이트 · 블랙 · 한라봉.
class ThemeSwitch extends ConsumerWidget {
  const ThemeSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final choice = ref.watch(themeControllerProvider);
    return HeaderPopover(
      width: 176,
      anchor: (context, open, toggle) => _Ctrl(
        onTap: toggle,
        expanded: open,
        semanticLabel: context.t('화면 모드 · 지금 {mode}', {
          'mode': context.t(choice.label),
        }),
        children: [
          ThemeIcon(choice),
          if (context.screen.sm)
            _ctrlLabel(context, context.t('화면 모드').split(' ')),
        ],
      ),
      menu: (context, close) => Semantics(
        label: context.t('화면 모드'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final c in ThemeChoice.values)
              _MenuRow(
                selected: c == choice,
                leading: ThemeIcon(c),
                onTap: () {
                  ref.read(themeControllerProvider.notifier).set(c);
                  close();
                },
                child: Text(context.t(c.label)),
              ),
          ],
        ),
      ),
    );
  }
}

/// 언어 선택 (components/Header.tsx LocaleSwitch) — a 288 px panel with the
/// twelve languages in two equal columns of small-type rows, in row-major
/// order (한국어 | English, 日本語 | 简体中文 …), so all of them show even on a
/// phone held sideways; the divider and the 자동 번역 switch with its status
/// line use both columns. On a very short screen the panel scrolls inside
/// [HeaderPopover].
class LocaleSwitch extends ConsumerWidget {
  const LocaleSwitch({super.key});

  static String mtStatus(Translator t, MtInfo? mt) {
    if (mt == null) return '';
    if (mt.configured == false) return t('서버에 번역 키가 없어 사전 번역만 보여요');
    if (mt.state == MtState.busy || mt.pending > 0) return t('번역 중…');
    if (mt.state == MtState.error) return t('번역 서버에 연결하지 못했어요');
    return t('사전에 없는 문구를 {engine} 번역으로 채워요', {
      'engine': mtEngineLabel[mt.engine ?? 'google'] ?? 'Google',
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final i18n = ref.read(i18nProvider);
    return HeaderPopover(
      width: 288,
      narrowRight: true,
      onOpen: () => i18n.mt?.probe(),
      anchor: (context, open, toggle) => _Ctrl(
        onTap: toggle,
        expanded: open,
        semanticLabel: context.t('언어 선택, 지금 {name}', {
          'name': locale.nativeName,
        }),
        children: [
          OreumIcon(
            'globe',
            size: 20,
            strokeWidth: 1.8,
            color: context.tokens.fgMuted,
          ),
          if (context.screen.sm)
            _ctrlLabel(context, const ['Multi', 'Language']),
        ],
      ),
      menu: (context, close) => Consumer(
        builder: (context, ref, _) {
          final k = context.tokens;
          final t = ref.watch(translatorProvider);
          final mt = ref.watch(mtInfoProvider);
          final on = mt?.on ?? false;
          Widget languageRow(AppLocale l) => _MenuRow(
            dense: true,
            selected: l == locale,
            locale: l.flutterLocale,
            onTap: () {
              ref.read(localeProvider.notifier).set(l);
              close();
            },
            child: Text(l.nativeName, locale: l.flutterLocale),
          );
          return Semantics(
            label: t('언어'),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // `grid-cols-2 gap-0.5`: two languages a row.
                for (var i = 0; i < AppLocale.values.length; i += 2) ...[
                  if (i > 0) const SizedBox(height: 2),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var j = i; j < i + 2; j++) ...[
                        if (j > i) const SizedBox(width: 2),
                        Expanded(
                          child: j < AppLocale.values.length
                              ? languageRow(AppLocale.values[j])
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  ),
                ],
                // `col-span-2 my-1 border-t` between two 2 px grid gaps.
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Divider(height: 1, thickness: 1, color: k.line),
                ),
                Semantics(
                  toggled: on,
                  child: _MenuRow(
                    onTap: () => i18n.mt?.setPref(!on),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${t('자동 번역')}'
                                '${mt?.engine != null ? ' (${mtEngineLabel[mt!.engine] ?? mt.engine})' : ''}',
                              ),
                              Text(
                                mtStatus(t, mt),
                                style: OreumType.micro.copyWith(
                                  color: k.fgSubtle,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        ExcludeSemantics(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            width: 36,
                            height: 20,
                            padding: const EdgeInsets.all(2),
                            alignment: on
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            decoration: BoxDecoration(
                              color: on ? k.primary : k.line,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Container(
                              width: 16,
                              height: 16,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
