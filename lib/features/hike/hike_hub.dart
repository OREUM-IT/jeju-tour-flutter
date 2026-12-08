/// ⛰️ 한라산 테마 허브 (client/features/hike/HikeHub.tsx) — 등반 플래너 ·
/// 0 to 1947 챌린지 · 코스 그리기 · 실시간 기상 as segmented tabs.
///
/// - ‹ 테마로 돌아가기, PageHeader (kicker · 한라산 · desc), the tab strip:
///   short names below 640 px, icon + long name from 640.
/// - The planner and 코스 그리기 stay mounted while hidden (IndexedStack), so
///   the form, the plan and a drawn route survive; 챌린지 and 실시간 기상 are
///   rebuilt on every visit.
/// - Every tab is one page flow, as on the web: the hub header scrolls with
///   the tab's content. The planner has it as the first child of its own
///   scroll; the other tabs (WP6 / WP7 entries bring their own PageScroll)
///   get it as the start of that scroll, after what the shell puts there
///   (the 점검 안내 띠) — see [_HubChrome].
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/intents.dart';
import '../../app/menus.dart';
import '../../app/shell_state.dart';
import '../../i18n/i18n.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/containers.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/page_scroll.dart';
import '../../ui/pressable.dart';
import '../challenge/entry.dart';
import '../route/entry.dart';
import '../weather/entry.dart';
import 'plan/plan_page.dart';

class HikeHub extends ConsumerStatefulWidget {
  const HikeHub({
    super.key,
    required this.tab,
    required this.planKey,
    required this.alive,
  });
  final HikeTab tab;
  final int planKey;

  /// Tabs that were opened and stay mounted (plan, route).
  final Set<HikeTab> alive;

  @override
  ConsumerState<HikeHub> createState() => _HikeHubState();
}

class _HikeHubState extends ConsumerState<HikeHub> {
  final _planScroll = ScrollController();

  /// [ShellState.hikeVisit] as the last build saw it.
  int _visit = 0;

  @override
  void initState() {
    super.initState();
    _visit = ref.read(shellStateProvider).hikeVisit;
  }

  @override
  void didUpdateWidget(HikeHub old) {
    super.didUpdateWidget(old);
    // Tab tap → go(tab) scrolls to the top (App.tsx go()).
    if (old.tab != widget.tab && widget.tab == HikeTab.plan) _planToTop();
  }

  /// After the frame: the planner may be laid out in it for the first time.
  void _planToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_planScroll.hasClients) _planScroll.jumpTo(0);
    });
  }

  @override
  void dispose() {
    _planScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shell = ref.watch(shellStateProvider);
    final tab = widget.tab;
    // 한라산 opened again from another menu (App.tsx go() scrolls to the top
    // every time): the hub was kept, so the pane on stage goes back to its
    // top — the planner here, the other tabs in [_HubChrome]. Not at the
    // first build, and not for the shell's other changes.
    final visit = shell.hikeVisit;
    if (visit != _visit) {
      _visit = visit;
      if (tab == HikeTab.plan) _planToTop();
    }
    Widget pane(HikeTab t) => switch (t) {
      HikeTab.plan =>
        widget.alive.contains(t)
            ? PageScroll(
                controller: _planScroll,
                padding: EdgeInsets.only(
                  top: context.screen.md ? 32 : 24,
                  bottom: 48,
                ),
                children: [
                  HikeHubHeader(tab: tab),
                  PlanPage(key: ValueKey('plan-${widget.planKey}')),
                ],
              )
            : const SizedBox.shrink(),
      HikeTab.route =>
        widget.alive.contains(t)
            ? _HubChrome(
                tab: t,
                active: tab == t,
                visit: visit,
                child: RouteEntry(lastPlan: shell.lastPlan),
              )
            : const SizedBox.shrink(),
      HikeTab.cert =>
        tab == t
            ? _HubChrome(
                tab: t,
                active: true,
                visit: visit,
                child: CertEntry(prefill: shell.certPrefill),
              )
            : const SizedBox.shrink(),
      HikeTab.weather =>
        tab == t
            ? _HubChrome(
                tab: t,
                active: true,
                visit: visit,
                child: const WeatherLiveEntry(),
              )
            : const SizedBox.shrink(),
    };
    return IndexedStack(
      index: HikeTab.values.indexOf(tab),
      sizing: StackFit.expand,
      children: [for (final t in HikeTab.values) pane(t)],
    );
  }
}

/// A tab whose entry brings its own [PageScroll]: the hub header becomes the
/// start of that scroll, so the tab is one page like HikeHub.tsx — the 점검
/// 안내 띠 first, directly under the app header as on the planner tab, then
/// the hub header, the entry's content and the footer at the end.
///
/// Done through [PageChrome]: the entry's PageScroll takes its start from
/// the nearest one, and this one's [PageChrome.top] is the shell's own start
/// followed by the header. The builder is kept for as long as what it shows
/// is the same, so a rebuild of the hub does not rebuild the page.
class _HubChrome extends StatefulWidget {
  const _HubChrome({
    required this.tab,
    required this.active,
    required this.visit,
    required this.child,
  });

  /// The tab this pane is.
  final HikeTab tab;

  /// This pane is the one on stage (a kept-alive pane can be hidden).
  final bool active;

  /// [ShellState.hikeVisit]: another value means 한라산 was opened again.
  final int visit;
  final Widget child;

  @override
  State<_HubChrome> createState() => _HubChromeState();
}

class _HubChromeState extends State<_HubChrome> {
  /// On the header inside the pane's scroll: the way to that scroll.
  final _header = GlobalKey();
  WidgetBuilder? _shellTop;
  WidgetBuilder? _top;

  @override
  void didUpdateWidget(_HubChrome old) {
    super.didUpdateWidget(old);
    if (old.tab != widget.tab) _top = null;
    // Tab tap → go(tab) scrolls to the top (App.tsx go()): a kept-alive pane
    // keeps its offset while hidden, and the tab strip is in its scroll. The
    // same when 한라산 is opened again from another menu: the whole hub was
    // kept meanwhile, every tab with its offset.
    if (widget.active && (!old.active || old.visit != widget.visit)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final header = _header.currentContext;
        if (header == null) return;
        Scrollable.maybeOf(header, axis: Axis.vertical)?.position.jumpTo(0);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final shell = PageChrome.maybeOf(context);
    if (_top == null || shell?.top != _shellTop) {
      final shellTop = _shellTop = shell?.top;
      final tab = widget.tab;
      _top = (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (shellTop != null) Builder(builder: shellTop),
          _Centered(
            key: _header,
            child: Padding(
              padding: EdgeInsets.only(top: context.screen.md ? 32 : 24),
              child: HikeHubHeader(tab: tab),
            ),
          ),
        ],
      );
    }
    return PageChrome(top: _top, footer: shell?.footer, child: widget.child);
  }
}

class _Centered extends StatelessWidget {
  const _Centered({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: Breakpoints.contentMax),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: context.screen.gutter),
        child: child,
      ),
    ),
  );
}

/// ‹ 테마로 돌아가기 · PageHeader · tab strip.
class HikeHubHeader extends ConsumerWidget {
  const HikeHubHeader({super.key, required this.tab});
  final HikeTab tab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.tokens;
    final t = context.t;
    final intents = ref.read(appIntentsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Pressable(
            onTap: () => intents.go(AppView.theme),
            borderRadius: BorderRadius.circular(8),
            semanticLabel: t('테마로 돌아가기'),
            builder: (context, s) {
              final c = s.hovered ? k.primaryStrong : k.textPrimary;
              return ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 40),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OreumIcon('chevron-left', size: 16, color: c),
                    const SizedBox(width: 2),
                    Text(
                      t('테마로 돌아가기'),
                      style: OreumType.label
                          .weight(FontWeight.w600)
                          .copyWith(color: c),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        PageHeader(
          kicker: t('테마 · 등반·챌린지'),
          title: t('한라산'),
          desc: t(
            '날씨와 탐방 시간에 맞춘 완봉 일정, 0 to 1947 챌린지 인증, 직접 그리는 코스, 실시간 기상까지 — 제주 여행 속 등산 테마예요.',
          ),
        ),
        const SizedBox(height: 24),
        HikeTabs(
          value: tab,
          onChanged: (v) => ref.read(appIntentsProvider).goHike(v),
        ),
      ],
    );
  }
}

/// role=tablist 「한라산 테마 기능」 — cells grow evenly but never narrower
/// than their text (the strip scrolls sideways when it overflows).
class HikeTabs extends StatelessWidget {
  const HikeTabs({super.key, required this.value, required this.onChanged});
  final HikeTab value;
  final ValueChanged<HikeTab> onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final screen = context.screen;
    final style = screen.atLeast(Breakpoints.xs390)
        ? OreumType.label
        : OreumType.caption;
    return Semantics(
      container: true,
      label: t('한라산 테마 기능'),
      child: Container(
        decoration: BoxDecoration(
          color: k.fill,
          borderRadius: BorderRadius.circular(16),
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            const gap = 4.0, pad = 4.0;
            final n = hikeMenus.length;
            final min = box.maxWidth.isFinite
                ? ((box.maxWidth - pad * 2 - gap * (n - 1)) / n).clamp(
                    0.0,
                    double.infinity,
                  )
                : 0.0;
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(pad),
              child: Row(
                children: [
                  for (var i = 0; i < n; i++) ...[
                    if (i > 0) const SizedBox(width: gap),
                    ConstrainedBox(
                      constraints: BoxConstraints(minWidth: min),
                      child: _Tab(
                        menu: hikeMenus[i],
                        on: hikeMenus[i].view.hikeTab == value,
                        style: style,
                        wide: screen.sm,
                        onTap: () => onChanged(hikeMenus[i].view.hikeTab!),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.menu,
    required this.on,
    required this.style,
    required this.wide,
    required this.onTap,
  });
  final MenuItem menu;
  final bool on;
  final TextStyle style;
  final bool wide;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final label = t(wide ? menu.label : menu.short);
    return Pressable(
      onTap: onTap,
      selected: on,
      focusInset: true,
      borderRadius: BorderRadius.circular(12),
      semanticLabel: label,
      builder: (context, s) {
        final fg = on ? k.fg : (s.hovered ? k.fg : k.fgMuted);
        return AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: const BoxConstraints(minHeight: 44),
          padding: EdgeInsets.symmetric(horizontal: wide ? 12 : 10),
          decoration: BoxDecoration(
            color: on ? k.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: on ? k.line : Colors.transparent),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (wide) ...[
                OreumIcon(
                  navIcon[menu.view.id] ?? 'planner',
                  size: 16,
                  color: fg,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: style
                    .weight(on ? FontWeight.w600 : FontWeight.w500)
                    .copyWith(color: fg),
              ),
            ],
          ),
        );
      },
    );
  }
}
