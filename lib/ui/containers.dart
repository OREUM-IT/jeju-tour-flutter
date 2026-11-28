import 'package:flutter/material.dart';

import '../models/categories.dart' show BadgeTone;
import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'icons/oreum_icons.dart';
import 'pressable.dart';

export '../models/categories.dart' show BadgeTone;

const _tabular = [FontFeature.tabularFigures()];

/// Shared text roles (components/ui.tsx UI.*).
abstract final class UiText {
  /// 쪽 제목 — title 26 bold, tight tracking.
  static TextStyle pageTitle(OreumTokens k) => OreumType.title
      .weight(FontWeight.w700)
      .copyWith(color: k.fg, letterSpacing: -0.025 * 26);

  /// 구획 제목 — headline 19 bold, tight tracking.
  static TextStyle sectionTitle(OreumTokens k) => OreumType.headline
      .weight(FontWeight.w700)
      .copyWith(color: k.fg, letterSpacing: -0.025 * 19);

  /// 카드 제목 — body-lg 17 bold.
  static TextStyle cardTitle(OreumTokens k) =>
      OreumType.bodyLg.weight(FontWeight.w700).copyWith(color: k.fg);

  /// 제목 옆 작은 정보 — caption fg-subtle tabular.
  static TextStyle meta(OreumTokens k) =>
      OreumType.caption.copyWith(color: k.fgSubtle, fontFeatures: _tabular);

  /// 제목 아래 한 줄 설명 — caption fg-muted.
  static TextStyle desc(OreumTokens k) =>
      OreumType.caption.copyWith(color: k.fgMuted);

  /// 본문 — label fg-muted.
  static TextStyle body(OreumTokens k) =>
      OreumType.label.copyWith(color: k.fgMuted);

  /// 작은 대문자 분류 — micro bold uppercase tracking .025em primary.
  static TextStyle kicker(OreumTokens k) => OreumType.micro
      .weight(FontWeight.w700)
      .copyWith(color: k.textPrimary, letterSpacing: 0.025 * 12);
}

/// A 1 px line "ring" (ring-1 ring-line) — the kit never uses shadows.
Border lineRing(OreumTokens k) => Border.all(color: k.line);

/// 흰 카드 (Card) — radius 16, surface, padding 20 (UI.card: 16), ring line.
class OreumCard extends StatelessWidget {
  const OreumCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  /// UI.card — padding 16.
  const OreumCard.compact({super.key, required this.child})
    : padding = const EdgeInsets.all(16);

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(16),
        border: lineRing(k),
      ),
      child: child,
    );
  }
}

/// 둥근 선 카드 (PanelCard, course/tn.tsx) — radius 20, padding 16, optional
/// bold title row with [right].
class PanelCard extends StatelessWidget {
  const PanelCard({super.key, this.title, this.right, required this.child});
  final String? title;
  final Widget? right;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(20),
        border: lineRing(k),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null || right != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 28),
                child: Row(
                  children: [
                    Expanded(
                      child: title == null
                          ? const SizedBox.shrink()
                          : Text(
                              title!,
                              style: OreumType.label
                                  .weight(FontWeight.w700)
                                  .copyWith(color: k.fg),
                            ),
                    ),
                    ?right,
                  ],
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}

/// 평평한 구획 (Section) — headline title (level 3: body-lg), [meta] and
/// [action] on the right, optional [desc]; 16 px below the header. Sections
/// are spaced 40 px apart by the parent.
class Section extends StatelessWidget {
  const Section({
    super.key,
    required this.title,
    this.meta,
    this.desc,
    this.action,
    this.level = 2,
    this.child,
  });
  final String title;
  final String? meta;
  final String? desc;
  final Widget? action;
  final int level;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 4,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: level == 3
                          ? UiText.cardTitle(k)
                          : UiText.sectionTitle(k),
                    ),
                  ),
                  if (meta != null || action != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (meta != null) Text(meta!, style: UiText.meta(k)),
                        if (meta != null && action != null)
                          const SizedBox(width: 12),
                        ?action,
                      ],
                    ),
                ],
              ),
              if (desc != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(desc!, style: UiText.desc(k)),
                ),
            ],
          ),
        ),
        ?child,
      ],
    );
  }
}

/// 쪽 머리 (PageHeader) — kicker + title 26 bold + desc 15 fg-muted; actions
/// on the right, wrapping.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.kicker,
    this.desc,
    this.actions = const [],
  });
  final String title;
  final String? kicker;
  final String? desc;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final head = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (kicker != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(kicker!, style: UiText.kicker(k)),
          ),
        Semantics(header: true, child: Text(title, style: UiText.pageTitle(k))),
        if (desc != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              desc!,
              style: OreumType.label.copyWith(color: k.fgMuted),
            ),
          ),
      ],
    );
    if (actions.isEmpty) return head;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 16,
      runSpacing: 12,
      children: [
        head,
        Wrap(spacing: 8, runSpacing: 8, children: actions),
      ],
    );
  }
}

/// 줄 목록 묶음 (ListCard) — radius 16, surface, ring, 1 px line dividers.
class ListCard extends StatelessWidget {
  const ListCard({super.key, required this.children, this.clip = true});
  final List<Widget> children;
  final bool clip;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      clipBehavior: clip ? Clip.antiAlias : Clip.none,
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(16),
        border: lineRing(k),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: k.line),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// 목록 한 줄 (UI.row / UI.rowButton) — padding 16×12, 12 px gap; tappable
/// rows get hover fill-weak and pressed fill.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.children,
    this.onTap,
    this.semanticLabel,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
  });
  final List<Widget> children;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          children[i],
        ],
      ],
    );
    if (onTap == null) return Padding(padding: padding, child: row);
    final k = context.tokens;
    return Pressable(
      onTap: onTap,
      focusInset: true,
      disabledOpacity: 1,
      semanticLabel: semanticLabel,
      builder: (_, s) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        color: s.pressed
            ? k.fill
            : s.hovered
            ? k.fillWeak
            : Colors.transparent,
        padding: padding,
        child: row,
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.title,
    this.sub,
    required this.onPressed,
    required this.icon,
    required this.soft,
  });
  final String title;
  final String? sub;
  final VoidCallback? onPressed;
  final String icon;
  final bool soft;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Pressable(
      onTap: onPressed,
      pressScale: .99,
      borderRadius: BorderRadius.circular(16),
      builder: (_, s) {
        final bg = soft
            ? (s.hovered ? k.line : k.fill)
            : (s.hovered
                  ? Color.lerp(k.primary, Colors.black, .05)!
                  : k.primary);
        final fg = soft ? k.fg : Colors.white;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: OreumType.bodyLg
                          .weight(FontWeight.w700)
                          .copyWith(color: fg),
                    ),
                    if (sub != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          sub!,
                          style: OreumType.caption.copyWith(
                            color: soft
                                ? k.fgMuted
                                : Colors.white.withValues(alpha: .8),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              OreumIcon(icon, size: 20, color: soft ? k.fgMuted : Colors.white),
            ],
          ),
        );
      },
    );
  }
}

/// 큰 파란 띠 버튼 (CtaBanner).
class CtaBanner extends StatelessWidget {
  const CtaBanner({
    super.key,
    required this.title,
    this.sub,
    required this.onPressed,
    this.icon = 'arrow-right',
  });
  final String title;
  final String? sub;
  final VoidCallback? onPressed;
  final String icon;
  @override
  Widget build(BuildContext context) => _Banner(
    title: title,
    sub: sub,
    onPressed: onPressed,
    icon: icon,
    soft: false,
  );
}

/// 회색 띠 버튼 (SoftBanner, home/HomeParts.tsx) — the 2nd-rank banner.
class SoftBanner extends StatelessWidget {
  const SoftBanner({
    super.key,
    required this.title,
    this.sub,
    required this.onPressed,
    this.icon = 'arrow-right',
  });
  final String title;
  final String? sub;
  final VoidCallback? onPressed;
  final String icon;
  @override
  Widget build(BuildContext context) => _Banner(
    title: title,
    sub: sub,
    onPressed: onPressed,
    icon: icon,
    soft: true,
  );
}

/// 포스터 칸 (PosterTile) — 3:4 photo (radius 12, fill fallback with
/// [placeholder]), title 15 semibold 2 lines, sub 13 fg-subtle.
class PosterTile extends StatelessWidget {
  const PosterTile({
    super.key,
    this.image,
    required this.title,
    this.sub,
    required this.onPressed,
    this.placeholder,
  });

  /// Asset path or network URL.
  final String? image;
  final String title;
  final String? sub;
  final VoidCallback? onPressed;
  final Widget? placeholder;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final img = image;
    return Pressable(
      onTap: onPressed,
      pressScale: .98,
      borderRadius: BorderRadius.circular(12),
      semanticLabel: title,
      builder: (_, s) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          AspectRatio(
            aspectRatio: 3 / 4,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: ColoredBox(
                color: k.fill,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (placeholder != null) Center(child: placeholder),
                    if (img != null)
                      AnimatedScale(
                        scale: s.hovered ? 1.03 : 1,
                        duration: const Duration(milliseconds: 300),
                        child: img.startsWith('http')
                            ? Image.network(
                                webHtmlElementStrategy:
                                    WebHtmlElementStrategy.fallback,
                                img,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    const SizedBox.shrink(),
                              )
                            : Image.asset(
                                img,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    const SizedBox.shrink(),
                              ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: OreumType.label
                .weight(FontWeight.w600)
                .copyWith(color: k.fg),
          ),
          if (sub != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                sub!,
                style: OreumType.caption.copyWith(color: k.fgSubtle),
              ),
            ),
        ],
      ),
    );
  }
}

/// 작은 대문자 분류 — "UNESCO" · "코스형" (Kicker).
class Kicker extends StatelessWidget {
  const Kicker(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), style: UiText.kicker(context.tokens));
}

/// 사진 위 흰 상자 윗글 (PhotoKicker) — always #fff box with ink text.
class PhotoKicker extends StatelessWidget {
  const PhotoKicker(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    child: Text(
      text.toUpperCase(),
      style: OreumType.micro
          .weight(FontWeight.w700)
          .copyWith(color: OreumTokens.ink, letterSpacing: 0.14 * 12),
    ),
  );
}

/// 회색 작은 태그 — "바다" · "체험" (Tag).
class OreumTag extends StatelessWidget {
  const OreumTag(this.text, {super.key, this.leading});
  final String text;
  final Widget? leading;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: k.fill,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 4)],
          Text(
            text,
            style: OreumType.micro
                .weight(FontWeight.w500)
                .copyWith(color: k.fgMuted),
          ),
        ],
      ),
    );
  }
}

/// 배지 (Badge) — radius 8, micro medium, tone colours.
class OreumBadge extends StatelessWidget {
  const OreumBadge(
    this.text, {
    super.key,
    this.tone = BadgeTone.slate,
    this.leading,
  });
  final String text;
  final BadgeTone tone;
  final Widget? leading;
  @override
  Widget build(BuildContext context) {
    final c = context.tokens.badge(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(8),
      ),
      // A loose Flexible: the label wraps inside a bounded parent (narrow
      // cards at 360 px) and keeps its natural width in an unbounded Row.
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[
            IconTheme.merge(
              data: IconThemeData(color: c.fg),
              child: leading!,
            ),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              style: OreumType.micro
                  .weight(FontWeight.w500)
                  .copyWith(color: c.fg),
            ),
          ),
        ],
      ),
    );
  }
}

/// 이모지 · 아이콘을 담는 작은 회색 원 (IconCircle, 36 px, 17 px emoji).
class IconCircle extends StatelessWidget {
  const IconCircle({super.key, this.emoji, this.child, this.size = 36});
  final String? emoji;
  final Widget? child;
  final double size;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.tokens.fill,
        shape: BoxShape.circle,
      ),
      child:
          child ??
          Text(emoji ?? '', style: const TextStyle(fontSize: 17, height: 1)),
    ),
  );
}

/// 순위 숫자 (Rank) — 24 wide, 17 bold primary, tabular.
class Rank extends StatelessWidget {
  const Rank(this.n, {super.key});
  final int n;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 24,
    child: Text(
      '$n',
      textAlign: TextAlign.center,
      style: OreumType.bodyLg
          .weight(FontWeight.w700)
          .copyWith(color: context.tokens.textPrimary, fontFeatures: _tabular),
    ),
  );
}

/// 얇은 진행 막대 (barTrack/barFill) — 6 px fill track, primary-bright bar.
class ProgressBar extends StatelessWidget {
  const ProgressBar(this.value, {super.key, this.height = 6, this.color});

  /// 0..1.
  final double value;
  final double height;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: k.fill),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: value.clamp(0, 1).toDouble(),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: color ?? k.primaryBright,
                  borderRadius: BorderRadius.circular(height),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 숫자 한 칸 (Stat) — label 13 fg-subtle above, value 17 bold tabular.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.sub,
  });
  final String label;
  final String value;
  final String? sub;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: OreumType.caption.copyWith(color: k.fgSubtle)),
          const SizedBox(height: 2),
          Text(
            value,
            style: OreumType.bodyLg
                .weight(FontWeight.w700)
                .copyWith(color: k.fg, fontFeatures: _tabular),
          ),
          if (sub != null)
            Text(sub!, style: OreumType.micro.copyWith(color: k.fgSubtle)),
        ],
      ),
    );
  }
}

/// 날짜 칸 (DateBox, course/tn.tsx) — small label over a bold value.
class DateBox extends StatelessWidget {
  const DateBox({
    super.key,
    required this.label,
    required this.value,
    this.active = false,
  });
  final String label;
  final String value;
  final bool active;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: active ? k.primaryWeak : k.fill,
        borderRadius: BorderRadius.circular(12),
        border: active ? Border.all(color: k.primary) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: OreumType.micro.copyWith(color: k.fgMuted)),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: OreumType.label
                .weight(FontWeight.w700)
                .copyWith(color: k.fg),
          ),
        ],
      ),
    );
  }
}
