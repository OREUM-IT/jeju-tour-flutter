/// Course builder parts (tn.tsx · CourseTab ActionButton · Disclosure).
library;

import 'package:flutter/material.dart';

import '../../i18n/i18n.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/common.dart' show openLink;
import '../../ui/containers.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/pressable.dart';

/// PAD — px-4 sm:px-5.
class Pad extends StatelessWidget {
  const Pad({super.key, required this.child, this.top = 0, this.bottom = 0});
  final Widget child;
  final double top;
  final double bottom;
  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final h = w >= Breakpoints.sm ? 20.0 : 16.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(h, top, h, bottom),
      child: child,
    );
  }
}

TextStyle sectionTitle(BuildContext c) => UiText.sectionTitle(c.tokens);
TextStyle pageTitle(BuildContext c) => UiText.pageTitle(c.tokens);
TextStyle caption(BuildContext c, {Color? color, FontWeight? w}) =>
    (w == null ? OreumType.caption : OreumType.caption.weight(w)).copyWith(
      color: color ?? c.tokens.fgMuted,
    );
TextStyle micro(BuildContext c, {Color? color, FontWeight? w}) =>
    (w == null ? OreumType.micro : OreumType.micro.weight(w)).copyWith(
      color: color ?? c.tokens.fgSubtle,
    );
TextStyle label(BuildContext c, {Color? color, FontWeight? w}) =>
    (w == null ? OreumType.label : OreumType.label.weight(w)).copyWith(
      color: color ?? c.tokens.fg,
    );
TextStyle body(BuildContext c, {Color? color, FontWeight? w}) =>
    (w == null ? OreumType.body : OreumType.body.weight(w)).copyWith(
      color: color ?? c.tokens.fg,
    );

/// Rounded line card (rounded-[20px] ring-1 ring-line).
BoxDecoration panelBox(BuildContext c, {Color? color}) => BoxDecoration(
  color: color ?? c.tokens.surface,
  borderRadius: BorderRadius.circular(20),
  border: Border.all(color: c.tokens.line),
);

/// A small grey/filled chip-like button.
class MiniChip extends StatelessWidget {
  const MiniChip({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.filled = true,
    this.semanticLabel,
  });
  final String label;
  final VoidCallback? onPressed;
  final String? icon;
  final String? trailingIcon;
  final bool filled;
  final String? semanticLabel;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Pressable(
      onTap: onPressed,
      semanticLabel: semanticLabel,
      borderRadius: BorderRadius.circular(8),
      builder: (_, s) => Container(
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: filled ? (s.hovered ? k.line : k.fill) : k.surface,
          borderRadius: BorderRadius.circular(8),
          border: filled ? null : Border.all(color: k.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              OreumIcon(icon!, size: 14, strokeWidth: 2.4, color: k.primary),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: caption(context, color: k.fg, w: FontWeight.w500),
              ),
            ),
            if (trailingIcon != null) ...[
              const SizedBox(width: 4),
              OreumIcon(trailingIcon!, size: 14, color: k.fgSubtle),
            ],
          ],
        ),
      ),
    );
  }
}

/// An external link chip (opens the system browser).
class LinkChip extends StatelessWidget {
  const LinkChip(this.text, this.href, {super.key, this.filled = true});
  final String text;
  final String href;
  final bool filled;
  @override
  Widget build(BuildContext context) => MiniChip(
    label: text,
    filled: filled,
    trailingIcon: 'external-link',
    semanticLabel: '$text (${context.t('새 창')})',
    onPressed: () => openLink(context, href),
  );
}

/// A primary text link (UI.textLink).
class TextLink extends StatelessWidget {
  const TextLink(
    this.text, {
    super.key,
    required this.onPressed,
    this.icon,
    this.external = false,
    this.small = false,
    this.color,
  });
  final String text;
  final VoidCallback? onPressed;
  final String? icon;
  final bool external;
  final bool small;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final c = color ?? k.textPrimary;
    final style = (small ? OreumType.caption : OreumType.label)
        .weight(FontWeight.w600)
        .copyWith(color: c);
    return Pressable(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(8),
      semanticLabel: external ? '$text (${context.t('새 창')})' : null,
      builder: (_, s) => ConstrainedBox(
        constraints: BoxConstraints(minHeight: small ? 36 : 44),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              OreumIcon(icon!, size: 16, color: c, strokeWidth: 2.2),
              const SizedBox(width: 4),
            ],
            Flexible(child: Text(text, style: style)),
            if (external) ...[
              const SizedBox(width: 2),
              OreumIcon('external-link', size: 14, color: c),
            ],
          ],
        ),
      ),
    );
  }
}

/// External text link.
class ExternalLink extends StatelessWidget {
  const ExternalLink(this.text, this.href, {super.key, this.small = true});
  final String text;
  final String href;
  final bool small;
  @override
  Widget build(BuildContext context) => TextLink(
    text,
    small: small,
    external: true,
    onPressed: () => openLink(context, href),
  );
}

/// 넓은 동작 버튼 + 한 줄 설명 (CourseTab ActionButton).
class ActionButton extends StatelessWidget {
  const ActionButton({
    super.key,
    required this.tone,
    required this.icon,
    required this.label,
    required this.desc,
    required this.onPressed,
  });

  /// 'primary' | 'neutral' | 'danger'.
  final String tone;
  final String icon;
  final String label;
  final String desc;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final primary = tone == 'primary';
    final fg = primary
        ? Colors.white
        : tone == 'danger'
        ? k.danger
        : k.fg;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Opacity(
          opacity: onPressed == null ? 0.4 : 1,
          child: Pressable(
            onTap: onPressed,
            semanticLabel: '$label. $desc',
            borderRadius: BorderRadius.circular(16),
            builder: (_, s) => Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: primary
                    ? k.primary
                    : (s.hovered && onPressed != null ? k.line : k.fill),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OreumIcon(icon, size: 18, color: fg),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      style: body(context, color: fg, w: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
          child: Text(desc, style: caption(context, color: k.fgSubtle)),
        ),
      ],
    );
  }
}

/// 접는 상자 (CourseTransport Disclosure / `details`).
class Disclosure extends StatefulWidget {
  const Disclosure({
    super.key,
    required this.title,
    required this.child,
    this.icon,
    this.boxed = true,
    this.initiallyOpen = false,
  });
  final String title;
  final String? icon;
  final Widget child;

  /// false = plain summary row (`details` without the line box).
  final bool boxed;
  final bool initiallyOpen;
  @override
  State<Disclosure> createState() => _DisclosureState();
}

class _DisclosureState extends State<Disclosure> {
  late bool _open = widget.initiallyOpen;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final head = Pressable(
      onTap: () => setState(() => _open = !_open),
      selected: _open,
      borderRadius: BorderRadius.circular(20),
      builder: (_, s) => Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: EdgeInsets.symmetric(horizontal: widget.boxed ? 16 : 0),
        child: Row(
          children: [
            if (widget.icon != null) ...[
              OreumIcon(widget.icon!, size: 18, color: k.primary),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(
                widget.title,
                style: label(
                  context,
                  w: widget.boxed ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
            AnimatedRotation(
              turns: _open ? 0.5 : 0,
              duration: const Duration(milliseconds: 150),
              child: OreumIcon('chevron-down', size: 20, color: k.fgSubtle),
            ),
          ],
        ),
      ),
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        head,
        if (_open)
          Padding(
            padding: EdgeInsets.fromLTRB(
              widget.boxed ? 16 : 0,
              0,
              widget.boxed ? 16 : 0,
              widget.boxed ? 16 : 0,
            ),
            child: widget.child,
          ),
      ],
    );
    return widget.boxed
        ? Container(decoration: panelBox(context), child: content)
        : content;
  }
}

/// window.confirm — 취소 / 확인.
Future<bool> confirmDialog(BuildContext context, String message) async {
  final k = context.tokens;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: k.surface,
      content: Text(message, style: body(ctx)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(ctx.t('취소'), style: label(ctx, color: k.fgMuted)),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(
            ctx.t('확인'),
            style: label(ctx, color: k.textPrimary, w: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// A small spinner + text status line.
class StatusLine extends StatelessWidget {
  const StatusLine(this.text, {super.key, this.leading, this.color});
  final String text;
  final Widget? leading;
  final Color? color;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 6)],
        Expanded(
          child: Text(text, style: micro(context, color: color)),
        ),
      ],
    ),
  );
}
