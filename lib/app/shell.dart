/// The page frame around every screen (App.tsx layout): header, the meta
/// error banner, the screen (with the 점검 notice strip at the start and the
/// footer at the end of its scroll via PageChrome) and the bottom nav below
/// 1280. Android back: a screen's own stack first, then 홈, then exit.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_exception.dart';
import '../core/maintenance.dart';
import '../data/providers.dart';
import '../i18n/i18n.dart';
import '../models/meta.dart';
import '../core/cache/memo_store.dart';
import '../theme/breakpoints.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import '../ui/page_scroll.dart';
import 'bottom_nav.dart';
import 'footer.dart';
import 'header.dart';
import 'intents.dart';
import 'locations.dart';
import 'menus.dart';
import 'shell_state.dart';

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.location, required this.child});

  /// The current router location (menuOf highlighting).
  final Uri location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.tokens;
    final view = viewOfLocation(location);
    final desktop = Breakpoints.desktopMenu(MediaQuery.sizeOf(context).width);
    final atHome = location.path == AppPaths.home;
    return PopScope(
      canPop: atHome,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) ref.read(appIntentsProvider).goHome();
      },
      child: Scaffold(
        backgroundColor: k.surface,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SafeArea(bottom: false, child: AppHeader(view: view)),
            _MetaErrorBanner(view: view),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: PageChrome(top: _top, footer: _footer, child: child),
              ),
            ),
          ],
        ),
        bottomNavigationBar: desktop ? null : AppBottomNav(view: view),
      ),
    );
  }

  static Widget _top(BuildContext context) => const _MaintenanceBanner();

  static Widget _footer(BuildContext context) => const AppFooter();
}

/// 점검 안내 띠 (src/shared/maintenance.ts maintenanceBannerHtml) while the
/// server says maintenance is on: the fixed Korean sentence and the fixed
/// English line, centred. Fixed text on the web too — not a dictionary key.
///
/// As on the web, where the strip is the first child of `<body>` above the
/// sticky header, it is in the page flow: the start of every page's scroll
/// ([PageChrome.top]), so it scrolls away and takes no room from a page
/// squeezed by large text, landscape or the keyboard. It is ordinary content
/// for a screen reader, not a live region — every page has its own strip, so
/// each move between pages would speak it again. The web's `role="status"`
/// (said once, when it appears) is the start-up layer's announcement
/// (lib/app/app.dart).
class _MaintenanceBanner extends ConsumerWidget {
  const _MaintenanceBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(maintenanceProvider.select((m) => m.on));
    if (!on) return const SizedBox.shrink();
    final k = context.tokens;
    final screen = context.screen;
    return Semantics(
      container: true,
      child: Container(
        key: const ValueKey('maintenance-banner'),
        width: double.infinity,
        decoration: BoxDecoration(
          color: k.warningWeak,
          border: Border(bottom: BorderSide(color: k.line)),
        ),
        padding: EdgeInsets.symmetric(horizontal: screen.gutter, vertical: 10),
        alignment: Alignment.center,
        // Landscape: the text keeps clear of a notch or a rounded corner; the
        // colour still runs from edge to edge.
        child: SafeArea(
          top: false,
          bottom: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: Breakpoints.contentMax),
            child: Text.rich(
              const TextSpan(
                children: [
                  TextSpan(
                    text: maintenanceMessage,
                    locale: Locale('ko', 'KR'),
                  ),
                  TextSpan(text: '\n'),
                  TextSpan(text: maintenanceMessageEn, locale: Locale('en')),
                ],
              ),
              textAlign: TextAlign.center,
              style: OreumType.caption.copyWith(color: k.fg),
            ),
          ),
        ),
      ),
    );
  }
}

/// 「서버 메타데이터를 불러오지 못했습니다: …」 once hike/data asked for /meta
/// — also when the app was opened straight on a hike tab or 데이터 출처 (a
/// deep link does not pass through AppIntents, which sets metaEnabled).
class _MetaErrorBanner extends ConsumerWidget {
  const _MetaErrorBanner({required this.view});
  final AppView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asked = ref.watch(shellStateProvider.select((s) => s.metaEnabled));
    final here = view == AppView.hike || view.isHikeTab || view == AppView.data;
    if (!asked && !here) return const SizedBox.shrink();
    final store = ref.watch(metaRepositoryProvider).store;
    return ValueListenableBuilder<MemoState<Meta>>(
      valueListenable: store,
      builder: (context, s, _) {
        final e = s.error;
        if (e == null) return const SizedBox.shrink();
        final k = context.tokens;
        final screen = context.screen;
        final msg = e is ApiException ? e.message : '요청 실패';
        return Semantics(
          liveRegion: true,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: Breakpoints.contentMax),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  screen.gutter,
                  16,
                  screen.gutter,
                  0,
                ),
                child: Text(
                  '${context.t('서버 메타데이터를 불러오지 못했습니다')}: ${context.t(msg)}',
                  style: OreumType.caption.copyWith(color: k.danger),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Wraps food/bike so the system back button returns to the side that
/// opened them (foodBack / bikeBack).
class BackToTarget extends ConsumerWidget {
  const BackToTarget({super.key, required this.target, required this.child});
  final BackTarget target;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) return;
      final intents = ref.read(appIntentsProvider);
      if (target == BackTarget.theme) {
        intents.go(AppView.theme);
      } else {
        intents.goHome();
      }
    },
    child: child,
  );
}
