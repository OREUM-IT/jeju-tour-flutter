/// 홈 화면 작은 부품 (client/features/home/HomeParts.tsx) — 테마 칸 · 원 아이콘
/// · 담기 네모 버튼 · 담은 장소 띠 · 사진 칸.
library;

import 'package:flutter/material.dart';

import '../../i18n/i18n.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/pressable.dart';

/// 가운뎃점 뒤에서 줄이 바뀔 수 있게.
String softBreak(String s) => s.replaceAll('·', '·​');

/// 회색 원(36) 안의 아이콘.
class HomeCircle extends StatelessWidget {
  const HomeCircle({super.key, required this.child, this.background});
  final Widget child;
  final Color? background;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background ?? context.tokens.fill,
        shape: BoxShape.circle,
      ),
      child: child,
    ),
  );
}

/// 테마 칸 — 흰 면 + 얇은 선, 왼쪽 아이콘 원 · 이름(3줄까지)과 곳 수.
/// [strong]: 옅은 포인트 바탕.
class ThemeTile extends StatelessWidget {
  const ThemeTile({
    super.key,
    required this.icon,
    required this.label,
    required this.sub,
    required this.onPressed,
    this.strong = false,
  });
  final Widget icon;
  final String label;
  final String sub;
  final VoidCallback onPressed;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final sm = context.screen.sm;
    return Pressable(
      onTap: onPressed,
      pressScale: .98,
      borderRadius: BorderRadius.circular(16),
      semanticLabel: '$label, $sub',
      builder: (_, s) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        constraints: const BoxConstraints(minHeight: 76),
        padding: EdgeInsets.all(sm ? 16 : 12),
        decoration: BoxDecoration(
          color: strong
              ? (s.hovered
                    ? Color.lerp(k.primaryWeak, k.fg, .03)
                    : k.primaryWeak)
              : (s.hovered ? k.fillWeak : k.surface),
          borderRadius: BorderRadius.circular(16),
          border: strong ? null : Border.all(color: k.line),
        ),
        child: Row(
          children: [
            icon,
            SizedBox(width: sm ? 12 : 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    softBreak(label),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: OreumType.label
                        .weight(FontWeight.w700)
                        .copyWith(
                          height: 1.375,
                          color: strong ? k.primaryStrong : k.fg,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    style: OreumType.caption.copyWith(
                      color: strong
                          ? k.primaryStrong.withValues(alpha: .8)
                          : k.fgSubtle,
                      fontFeatures: const [FontFeature.tabularFigures()],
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
}

/// 담기 네모 버튼 — 회색 40 · 담으면 파란 면 ✓ (홈 인기 목록 · 맛집 목록).
class AddSquare extends StatelessWidget {
  const AddSquare({
    super.key,
    required this.on,
    required this.label,
    required this.onPressed,
  });
  final bool on;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final sm = context.screen.sm;
    return Padding(
      padding: EdgeInsets.only(right: sm ? 16 : 12),
      child: Pressable(
        onTap: onPressed,
        toggled: on,
        semanticLabel: label,
        borderRadius: BorderRadius.circular(12),
        builder: (_, s) => AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? k.primary : (s.hovered ? k.line : k.fill),
            borderRadius: BorderRadius.circular(12),
          ),
          child: OreumIcon(
            on ? 'check' : 'plus',
            size: 20,
            strokeWidth: 2.2,
            color: on ? Colors.white : (s.hovered ? k.fg : k.fgMuted),
          ),
        ),
      ),
    );
  }
}

/// 담은 장소 띠 — 「담은 장소 {n}곳」 + 「담은 장소·일정 생성」.
class BasketBar extends StatelessWidget {
  const BasketBar({super.key, required this.count, required this.onPressed});
  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 456),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: k.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: k.line),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1A000000),
                blurRadius: 15,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  context.t('담은 장소 {n}곳', {'n': count}),
                  style: OreumType.label
                      .weight(FontWeight.w600)
                      .copyWith(color: k.fg),
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: OreumButton(
                  onPressed: onPressed,
                  child: Text(
                    context.t('담은 장소·일정 생성'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 사진 왼쪽 · 이름 · 화살표 — 홈의 여행정보 칸.
class InfoCard extends StatelessWidget {
  const InfoCard({
    super.key,
    required this.image,
    required this.label,
    this.sub,
    required this.onPressed,
  });
  final String image;
  final String label;
  final String? sub;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final sm = context.screen.sm;
    final lg = context.screen.lg;
    return Pressable(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(16),
      semanticLabel: label,
      builder: (_, s) => Container(
        padding: EdgeInsets.all(sm ? 14 : 12),
        decoration: BoxDecoration(
          color: s.hovered ? k.fillWeak : k.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: k.line),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(
                image,
                width: lg ? 208 : 112,
                height: lg ? 88 : 64,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  width: lg ? 208 : 112,
                  height: lg ? 88 : 64,
                  color: k.fill,
                ),
              ),
            ),
            SizedBox(width: sm ? 16 : 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: OreumType.bodyLg
                        .weight(FontWeight.w700)
                        .copyWith(color: k.fg),
                  ),
                  if (sub != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        sub!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: OreumType.caption.copyWith(color: k.fgMuted),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            OreumIcon('chevron-right', size: 20, color: k.primary),
          ],
        ),
      ),
    );
  }
}

/// A simple responsive grid: [columns] equal columns, rows sized to content,
/// [span] per item (defaults to 1).
class SimpleGrid extends StatelessWidget {
  const SimpleGrid({
    super.key,
    required this.columns,
    required this.children,
    this.spans,
    this.gap = 12,
    this.rowGap,
    this.stretch = true,
  });
  final int columns;
  final List<Widget> children;
  final List<int>? spans;
  final double gap;
  final double? rowGap;

  /// Items in a row share the tallest height.
  final bool stretch;

  @override
  Widget build(BuildContext context) {
    final rows = <List<(Widget, int)>>[];
    var cur = <(Widget, int)>[];
    var used = 0;
    for (var i = 0; i < children.length; i++) {
      final span = (spans != null && i < spans!.length ? spans![i] : 1).clamp(
        1,
        columns,
      );
      if (used + span > columns) {
        rows.add(cur);
        cur = [];
        used = 0;
      }
      cur.add((children[i], span));
      used += span;
    }
    if (cur.isNotEmpty) rows.add(cur);
    return LayoutBuilder(
      builder: (context, c) {
        final col = (c.maxWidth - gap * (columns - 1)) / columns;
        double w(int span) => col * span + gap * (span - 1);
        Widget row(List<(Widget, int)> items) {
          final r = Row(
            crossAxisAlignment: stretch
                ? CrossAxisAlignment.stretch
                : CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) SizedBox(width: gap),
                SizedBox(width: w(items[i].$2), child: items[i].$1),
              ],
            ],
          );
          return stretch ? IntrinsicHeight(child: r) : r;
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var r = 0; r < rows.length; r++) ...[
              if (r > 0) SizedBox(height: rowGap ?? gap),
              row(rows[r]),
            ],
          ],
        );
      },
    );
  }
}

/// 회색 작은 태그 (Tag) whose text may wrap inside narrow rows.
class WrapTag extends StatelessWidget {
  const WrapTag(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: k.fill,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: OreumType.micro
            .weight(FontWeight.w500)
            .copyWith(color: k.fgMuted),
      ),
    );
  }
}
