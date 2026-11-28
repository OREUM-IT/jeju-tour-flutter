import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'icons/oreum_icons.dart';
import 'pressable.dart';

/// Button variants (components/ui.tsx BUTTON_VARIANT). `ai` is the old name
/// of [outline].
enum ButtonVariant { primary, secondary, danger, ghost, outline, soft, link }

/// sm 36 / md 44 / lg 48 (BUTTON_SIZE); link: 36/40/44 (LINK_SIZE).
enum ButtonSize { sm, md, lg }

/// `brightness(0.95)` / `brightness(0.90)` on a solid colour.
Color dim(Color c, double factor) =>
    Color.lerp(c, const Color(0xFF000000), 1 - factor)!;

({Color bg, Color fg, Color? ring}) _variantColors(
  OreumTokens k,
  ButtonVariant v,
  PressState s,
) {
  final hover = s.hovered || s.pressed;
  switch (v) {
    case ButtonVariant.primary:
      return (
        bg: s.pressed
            ? dim(k.primary, .9)
            : (hover ? dim(k.primary, .95) : k.primary),
        fg: const Color(0xFFFFFFFF),
        ring: null,
      );
    case ButtonVariant.danger:
      return (
        bg: s.pressed
            ? dim(k.danger, .9)
            : (hover ? dim(k.danger, .95) : k.danger),
        fg: const Color(0xFFFFFFFF),
        ring: null,
      );
    case ButtonVariant.secondary:
      return (bg: hover ? k.line : k.fill, fg: k.fg, ring: null);
    case ButtonVariant.ghost:
      return (
        bg: hover ? k.fill : const Color(0x00000000),
        fg: hover ? k.fg : k.fgMuted,
        ring: null,
      );
    case ButtonVariant.outline:
      return (bg: hover ? k.fill : k.surface, fg: k.fg, ring: k.line);
    case ButtonVariant.soft:
      return (
        bg: hover ? dim(k.primaryWeak, .97) : k.primaryWeak,
        fg: k.primaryStrong,
        ring: null,
      );
    case ButtonVariant.link:
      return (
        bg: const Color(0x00000000),
        fg: hover ? k.primaryStrong : k.textPrimary,
        ring: null,
      );
  }
}

/// The web's `<Button>` — semibold label, 6 px gap, press scale 0.98,
/// disabled opacity 0.4, `block` = full width.
///
/// ```dart
/// OreumButton(onPressed: save, child: Text(context.t('저장')))
/// OreumButton.icon(icon: 'plus', variant: ButtonVariant.soft, ...)
/// ```
class OreumButton extends StatelessWidget {
  const OreumButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.variant = ButtonVariant.primary,
    this.size = ButtonSize.md,
    this.block = false,
    this.icon,
    this.trailingIcon,
    this.semanticLabel,
  });

  /// Convenience: leading icon + label.
  const OreumButton.icon({
    super.key,
    required this.onPressed,
    required String this.icon,
    required this.child,
    this.variant = ButtonVariant.primary,
    this.size = ButtonSize.md,
    this.block = false,
    this.trailingIcon,
    this.semanticLabel,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final ButtonVariant variant;
  final ButtonSize size;
  final bool block;

  /// OreumIcon names.
  final String? icon;
  final String? trailingIcon;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final link = variant == ButtonVariant.link;
    final (minH, radius, padH, padV, text) = switch ((size, link)) {
      (ButtonSize.sm, false) => (36.0, 12.0, 12.0, 6.0, OreumType.caption),
      (ButtonSize.md, false) => (44.0, 16.0, 16.0, 8.0, OreumType.label),
      (ButtonSize.lg, false) => (48.0, 16.0, 20.0, 10.0, OreumType.body),
      (ButtonSize.sm, true) => (36.0, 8.0, 4.0, 0.0, OreumType.caption),
      (ButtonSize.md, true) => (40.0, 8.0, 4.0, 0.0, OreumType.label),
      (ButtonSize.lg, true) => (44.0, 8.0, 4.0, 0.0, OreumType.body),
    };
    final iconSize = size == ButtonSize.sm ? 16.0 : 18.0;
    final br = BorderRadius.circular(radius);
    return Pressable(
      onTap: onPressed,
      borderRadius: br,
      pressScale: 0.98,
      semanticLabel: semanticLabel,
      builder: (context, s) {
        final c = _variantColors(k, variant, s);
        final style = text.weight(FontWeight.w600).copyWith(color: c.fg);
        return AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: BoxConstraints(minHeight: minH),
          width: block ? double.infinity : null,
          padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
          decoration: BoxDecoration(
            color: c.bg,
            borderRadius: br,
            border: c.ring == null ? null : Border.all(color: c.ring!),
          ),
          child: IconTheme.merge(
            data: IconThemeData(color: c.fg, size: iconSize),
            child: DefaultTextStyle.merge(
              style: style,
              textAlign: TextAlign.center,
              child: Row(
                mainAxisSize: block ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    OreumIcon(icon!, size: iconSize, color: c.fg),
                    const SizedBox(width: 6),
                  ],
                  // A loose Flexible in a min-size Row keeps the natural
                  // width in horizontal scrollers (unbounded: no flex) and
                  // lets the label wrap or ellipsize when the button is
                  // squeezed (the home basket bar at 360 px).
                  Flexible(child: child),
                  if (trailingIcon != null) ...[
                    const SizedBox(width: 6),
                    OreumIcon(trailingIcon!, size: iconSize, color: c.fg),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 글자 링크 버튼 — "전체 보기 ›" (TextButton). [icon] null hides the chevron.
class OreumTextButton extends StatelessWidget {
  const OreumTextButton({
    super.key,
    required this.onPressed,
    required this.label,
    this.icon = 'chevron-right',
  });
  final VoidCallback? onPressed;
  final String label;
  final String? icon;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Pressable(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(8),
      builder: (context, s) {
        final color = s.hovered ? k.primaryStrong : k.textPrimary;
        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          // A loose Flexible: a long label wraps at 360 px instead of
          // overflowing, and keeps its natural width in an unbounded Row.
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: OreumType.label
                      .weight(FontWeight.w600)
                      .copyWith(color: color),
                ),
              ),
              if (icon != null) ...[
                const SizedBox(width: 2),
                OreumIcon(icon!, size: 16, color: color),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// 아이콘만 있는 둥근 버튼 — 44 (sm 36), icon 20 (16). [label] is required
/// (aria-label) and also the tooltip.
class OreumIconButton extends StatelessWidget {
  const OreumIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.small = false,
    this.color,
    this.background,
  });
  final String icon;
  final String label;
  final VoidCallback? onPressed;
  final bool small;
  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final box = small ? 36.0 : 44.0;
    return Pressable(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(box),
      disabledOpacity: 0.3,
      semanticLabel: label,
      tooltip: label,
      builder: (context, s) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: box,
        height: box,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: s.pressed
              ? k.line
              : s.hovered
              ? k.fill
              : (background ?? const Color(0x00000000)),
        ),
        child: OreumIcon(
          icon,
          size: small ? 16 : 20,
          color: color ?? (s.hovered ? k.fg : k.fgMuted),
        ),
      ),
    );
  }
}
