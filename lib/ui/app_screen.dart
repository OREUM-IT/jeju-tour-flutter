import 'package:flutter/material.dart';

import '../theme/breakpoints.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'icons/oreum_icons.dart';
import 'page_scroll.dart';
import 'pressable.dart';

/// 앱 화면 틀 (components/AppShell.tsx AppScreen) — full-bleed below 640;
/// from 640 a centred 480 px column (pt 8). Surface background, 32 px
/// bottom padding. Used as the page root by the course builder and the food
/// tour; it includes the shell footer like [PageScroll].
class AppScreen extends StatelessWidget {
  const AppScreen({super.key, required this.children, this.controller});
  final List<Widget> children;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final sm = context.screen.sm;
    return PageScroll(
      controller: controller,
      gutters: false,
      maxWidth: sm ? Breakpoints.appColumn : double.infinity,
      padding: EdgeInsets.only(top: sm ? 8 : 0, bottom: 32),
      background: context.tokens.surface,
      children: children,
    );
  }
}

/// ‹ 제목 머리줄 (AppTopBar) — grid 44 | 1fr | 44 with a 44 px back button
/// and a centred 17 bold title.
class AppTopBar extends StatelessWidget {
  const AppTopBar({
    super.key,
    required this.title,
    required this.backLabel,
    this.onBack,
    this.right,
  });
  final String title;
  final String backLabel;
  final VoidCallback? onBack;
  final Widget? right;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      color: k.surface,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            height: 44,
            child: onBack == null
                ? null
                : Pressable(
                    onTap: onBack,
                    semanticLabel: backLabel,
                    tooltip: backLabel,
                    borderRadius: BorderRadius.circular(44),
                    builder: (_, s) => Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: s.pressed
                            ? k.line
                            : s.hovered
                            ? k.fill
                            : null,
                      ),
                      child: OreumIcon('chevron-left', size: 24, color: k.fg),
                    ),
                  ),
          ),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: OreumType.bodyLg
                    .weight(FontWeight.w700)
                    .copyWith(color: k.fg, letterSpacing: -0.025 * 17),
              ),
            ),
          ),
          SizedBox(width: 44, height: 44, child: right),
        ],
      ),
    );
  }
}

/// 회색 요약줄 (AppSummary) — fill-weak strip, 16×10, label fg-muted;
/// radius 12 from 640.
class AppSummary extends StatelessWidget {
  const AppSummary(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final sm = context.screen.sm;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: sm ? 20 : 16, vertical: 10),
      decoration: BoxDecoration(
        color: k.fillWeak,
        borderRadius: sm ? BorderRadius.circular(12) : null,
      ),
      child: Text(text, style: OreumType.label.copyWith(color: k.fgMuted)),
    );
  }
}

/// A tab of [AppTabBar].
class AppTab<K> {
  const AppTab({
    required this.key,
    required this.label,
    required this.icon,
    this.badge,
  });
  final K key;
  final String label;
  final String icon;
  final int? badge;
}

/// 아이콘 탭 줄 (AppTabBar) — equal columns, min-height 56, icon 22 + 12 px
/// label. Active: primary + a 2 px bar inset 16. Badge: 18 px primary pill,
/// white 10 px bold, '99+' cap.
class AppTabBar<K> extends StatelessWidget {
  const AppTabBar({
    super.key,
    required this.tabs,
    required this.value,
    required this.onChanged,
    required this.label,
    this.badgeLabel,
  });
  final List<AppTab<K>> tabs;
  final K value;
  final ValueChanged<K> onChanged;

  /// nav aria-label.
  final String label;

  /// Spoken badge text (`n => '담은 장소 n곳'`).
  final String Function(int n)? badgeLabel;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Semantics(
      label: label,
      container: true,
      child: Container(
        decoration: BoxDecoration(
          color: k.surface,
          border: Border(bottom: BorderSide(color: k.line)),
        ),
        child: Row(
          children: [
            for (final x in tabs)
              Expanded(
                child: Pressable(
                  onTap: () => onChanged(x.key),
                  selected: x.key == value,
                  focusInset: true,
                  disabledOpacity: 1,
                  builder: (_, s) {
                    final on = x.key == value;
                    final c = on
                        ? k.textPrimary
                        : (s.hovered ? k.fg : k.fgSubtle);
                    final n = x.badge ?? 0;
                    return ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 56),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 4,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    OreumIcon(
                                      x.icon,
                                      size: 22,
                                      strokeWidth: 1.8,
                                      color: c,
                                    ),
                                    if (n > 0)
                                      Positioned(
                                        right: -12,
                                        top: -6,
                                        child: Semantics(
                                          label: badgeLabel?.call(n),
                                          child: Container(
                                            height: 18,
                                            constraints: const BoxConstraints(
                                              minWidth: 18,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 4,
                                            ),
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: k.primary,
                                              borderRadius:
                                                  BorderRadius.circular(18),
                                            ),
                                            child: Text(
                                              n > 99 ? '99+' : '$n',
                                              style: const TextStyle(
                                                fontFamily: OreumType.family,
                                                fontSize: 10,
                                                height: 1,
                                                fontWeight: FontWeight.w700,
                                                fontVariations: [
                                                  FontVariation.weight(700),
                                                ],
                                                color: Colors.white,
                                                fontFeatures: [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  x.label,
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: OreumType.micro
                                      .weight(
                                        on ? FontWeight.w600 : FontWeight.w500,
                                      )
                                      .copyWith(color: c, height: 1.25),
                                ),
                              ],
                            ),
                          ),
                          if (on)
                            Positioned(
                              left: 16,
                              right: 16,
                              bottom: 0,
                              child: Container(
                                height: 2,
                                decoration: BoxDecoration(
                                  color: k.primary,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
