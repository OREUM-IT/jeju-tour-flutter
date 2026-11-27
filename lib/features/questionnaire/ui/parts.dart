import 'package:flutter/material.dart';

import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/icons/oreum_icons.dart';
import '../../../ui/pressable.dart';

/// Small text helpers used across the questionnaire (web text-* classes).
abstract final class QText2 {
  static TextStyle label(OreumTokens k, {FontWeight? w, Color? c}) =>
      (w == null ? OreumType.label : OreumType.label.weight(w)).copyWith(
        color: c ?? k.fg,
      );
  static TextStyle caption(OreumTokens k, {FontWeight? w, Color? c}) =>
      (w == null ? OreumType.caption : OreumType.caption.weight(w)).copyWith(
        color: c ?? k.fgMuted,
        height: 1.625,
      );
  static TextStyle body(OreumTokens k, {FontWeight? w, Color? c}) =>
      (w == null ? OreumType.body : OreumType.body.weight(w)).copyWith(
        color: c ?? k.fg,
      );
}

/// `<details><summary>` — a tappable summary row that reveals [child].
class Disclosure extends StatefulWidget {
  const Disclosure({
    super.key,
    required this.summary,
    required this.child,
    this.initiallyOpen = false,
    this.onToggle,
    this.summaryStyle,
    this.boxed = true,
    this.padding = const EdgeInsets.all(16),
  });
  final String summary;
  final Widget child;
  final bool initiallyOpen;
  final ValueChanged<bool>? onToggle;
  final TextStyle? summaryStyle;
  final bool boxed;
  final EdgeInsetsGeometry padding;

  @override
  State<Disclosure> createState() => _DisclosureState();
}

class _DisclosureState extends State<Disclosure> {
  late bool _open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final head = Pressable(
      onTap: () {
        setState(() => _open = !_open);
        widget.onToggle?.call(_open);
      },
      borderRadius: BorderRadius.circular(8),
      semanticLabel: widget.summary,
      builder: (_, _) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 3, right: 6),
              child: OreumIcon(
                _open ? 'chevron-down' : 'chevron-right',
                size: 14,
                color: k.fgMuted,
              ),
            ),
            Expanded(
              child: Text(
                widget.summary,
                style:
                    widget.summaryStyle ?? QText2.label(k, w: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [head, if (_open) widget.child],
    );
    if (!widget.boxed) return content;
    return Container(
      padding: widget.padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: k.line),
      ),
      child: content,
    );
  }
}

/// A bulleted list (list-disc).
class Bullets extends StatelessWidget {
  const Bullets(this.items, {super.key, required this.style, this.gap = 8});
  final List<String> items;
  final TextStyle style;
  final double gap;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (i, s) in items.indexed)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : gap),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('•  ', style: style),
              Expanded(child: Text(s, style: style)),
            ],
          ),
        ),
    ],
  );
}

/// A tappable checkbox/radio row (rounded-xl ring, primary-weak when on).
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.multiple = false,
    this.disabled = false,
    this.trailing,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool multiple;
  final bool disabled;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Opacity(
      opacity: disabled ? .4 : 1,
      child: Semantics(
        checked: selected,
        inMutuallyExclusiveGroup: !multiple,
        enabled: !disabled,
        child: Pressable(
          onTap: disabled ? null : onTap,
          disabledOpacity: 1,
          borderRadius: BorderRadius.circular(12),
          semanticLabel: label,
          builder: (_, s) => AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: selected
                  ? k.primaryWeak
                  : s.hovered
                  ? k.fillWeak
                  : k.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: selected ? k.primary : k.line),
            ),
            child: Row(
              children: [
                CheckMark(on: selected, round: !multiple),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: QText2.label(
                      k,
                      c: selected ? k.primaryStrong : k.fg,
                    ),
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 8), trailing!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A 16 px checkbox / radio glyph (accent-primary).
class CheckMark extends StatelessWidget {
  const CheckMark({
    super.key,
    required this.on,
    this.round = false,
    this.size = 16,
  });
  final bool on;
  final bool round;
  final double size;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: on && !round ? k.primary : k.surface,
        shape: round ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: round ? null : BorderRadius.circular(3),
        border: Border.all(color: on ? k.primary : k.fgDisabled, width: 1.5),
      ),
      child: !on
          ? null
          : round
          ? Container(
              width: size * .45,
              height: size * .45,
              decoration: BoxDecoration(
                color: k.primary,
                shape: BoxShape.circle,
              ),
            )
          : OreumIcon('check', size: size * .8, color: Colors.white),
    );
  }
}

/// A checkbox line with a label (위 응답을 검토했습니다 …).
class CheckLine extends StatelessWidget {
  const CheckLine({
    super.key,
    required this.value,
    required this.onChanged,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.background,
    this.size = 20,
  });
  final bool value;
  final ValueChanged<bool> onChanged;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? background;
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(
    checked: value,
    child: Pressable(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(12),
      disabledOpacity: 1,
      builder: (_, _) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: CheckMark(on: value, size: size),
            ),
            const SizedBox(width: 12),
            Expanded(child: child),
          ],
        ),
      ),
    ),
  );
}

/// A status / alert line (role=status|alert).
class StatusText extends StatelessWidget {
  const StatusText(
    this.text, {
    super.key,
    this.failed = false,
    this.top = 8,
    this.style,
  });
  final String text;
  final bool failed;
  final double top;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: Semantics(
        liveRegion: true,
        child: Text(
          text,
          style: style ?? QText2.caption(k, c: failed ? k.danger : k.fgMuted),
        ),
      ),
    );
  }
}
