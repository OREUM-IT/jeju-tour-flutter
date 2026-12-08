/// 좁은 화면의 하단 탭 (components/BottomNav.tsx) — the same five menus, the
/// centre 코스 만들기 cell on primary-weak (primary when current). Hidden from
/// 1280. At least 56 px (`min-h-14`) + the bottom safe area; max width 640.
/// A label that does not fit its cell wraps as on the web (the cell has no
/// truncation there; Russian 'Составить маршрут', Vietnamese
/// 'Chuyến đi của tôi' …): two 15 px lines under the 22 px icon are exactly
/// 56 px; a third or fourth line (a larger system text size, a 320 px
/// screen) makes the bar grow with its tallest cell. Only a fifth line is cut.
/// The toast reads the bar's height and stays above it ([ToastClearance]).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../i18n/i18n.dart';
import '../theme/breakpoints.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import '../ui/icons/oreum_icons.dart';
import '../ui/pressable.dart';
import '../ui/toast.dart';
import 'intents.dart';
import 'menus.dart';

class AppBottomNav extends ConsumerWidget {
  const AppBottomNav({super.key, required this.view});
  final AppView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ToastClearance(child: _bar(context, ref));

  Widget _bar(BuildContext context, WidgetRef ref) {
    final k = context.tokens;
    final intents = ref.read(appIntentsProvider);
    final current = menuOf(view);
    return Semantics(
      container: true,
      label: context.t('메뉴'),
      child: Container(
        decoration: BoxDecoration(
          color: k.surface,
          border: Border(top: BorderSide(color: k.line)),
        ),
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 640,
              minHeight: Breakpoints.bottomNavHeight,
            ),
            // The Scaffold offers the bar any height: the row takes the
            // tallest cell's (never less than the minimum) and stretches the
            // other cells to it.
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final m in menus)
                    Expanded(
                      child: _NavCell(
                        item: m,
                        on: current == m.view,
                        onTap: () => intents.goMenu(m.view),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavCell extends StatelessWidget {
  const _NavCell({required this.item, required this.on, required this.onTap});
  final MenuItem item;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final course = item.view == AppView.course;
    return Pressable(
      onTap: onTap,
      selected: on,
      focusInset: true,
      disabledOpacity: 1,
      semanticLabel: context.t(item.short),
      builder: (_, s) {
        final Color? bg = course
            ? (on ? k.primary : k.primaryWeak)
            : (s.pressed ? k.fill : null);
        final fg = course
            ? (on ? Colors.white : k.primaryStrong)
            : on
            ? k.primary
            : s.hovered
            ? k.fgMuted
            : k.fgSubtle;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          color: bg,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OreumIcon(
                navIcon[item.view.id] ?? 'planner',
                size: 22,
                color: fg,
                strokeWidth: on ? 2.1 : 1.8,
              ),
              const SizedBox(height: 4),
              // `max-w-full text-center`, wrapping (body: overflow-wrap
              // break-word). The web has no line limit; four lines cover
              // the measured languages up to text scale 1.5 from 320 px, and
              // the ellipsis is only the last resort beyond them.
              Text(
                context.t(item.short),
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: OreumType.micro
                    .weight(on || course ? FontWeight.w600 : FontWeight.w500)
                    .copyWith(color: fg, height: 1.25),
              ),
            ],
          ),
        );
      },
    );
  }
}
