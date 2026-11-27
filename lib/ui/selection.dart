import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'icons/oreum_icons.dart';
import 'inputs.dart';
import 'pressable.dart';

/// 칩(필터) — min-height 40, radius 12, px 14, 15 px. On: primary-weak +
/// semibold primary-strong; off: fill + medium fg-muted (hover line/fg).
/// [count] follows in normal weight at 80% opacity ("성산·우도 18").
class OreumChip extends StatelessWidget {
  const OreumChip({
    super.key,
    required this.label,
    required this.onPressed,
    this.active = false,
    this.count,
    this.leading,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool active;
  final String? count;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Pressable(
      onTap: onPressed,
      toggled: active,
      focusInset: true,
      borderRadius: BorderRadius.circular(12),
      builder: (context, s) {
        final fg = active ? k.primaryStrong : (s.hovered ? k.fg : k.fgMuted);
        final bg = active ? k.primaryWeak : (s.hovered ? k.line : k.fill);
        final style = OreumType.label
            .weight(active ? FontWeight.w600 : FontWeight.w500)
            .copyWith(color: fg);
        return AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 6)],
              // No Flexible: chips usually sit in horizontal scrollers.
              Text(label, style: style, maxLines: 1, softWrap: false),
              if (count != null && count!.isNotEmpty) ...[
                const SizedBox(width: 6),
                Opacity(
                  opacity: .8,
                  child: Text(
                    count!,
                    style: style
                        .weight(FontWeight.w400)
                        .copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

BoxDecoration _segOn(OreumTokens k) => BoxDecoration(
  color: k.surface,
  borderRadius: BorderRadius.circular(12),
  border: Border.all(color: k.line),
);

/// 세그먼트 (Segmented, role=radiogroup) — fill trough radius 16, padding 4,
/// gap 4; items min-height 44, radius 12; on: surface + ring + semibold fg.
/// Items share the width equally.
class Segmented<T> extends StatelessWidget {
  const Segmented({
    super.key,
    this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });
  final String? label;
  final T value;
  final List<SelectOption<T>> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) FieldLabel(label!),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: k.fill,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              for (var i = 0; i < options.length; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  child: _SegItem(
                    label: options[i].label,
                    on: options[i].value == value,
                    onTap: () => onChanged(options[i].value),
                    padH: 8,
                    centered: true,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SegItem extends StatelessWidget {
  const _SegItem({
    required this.label,
    required this.on,
    required this.onTap,
    this.padH = 16,
    this.centered = false,
    this.icon,
    this.flexible = true,
  });
  final String label;
  final bool on;
  final VoidCallback onTap;
  final double padH;
  final bool centered;
  final Widget? icon;

  /// False inside a horizontal scroller (unbounded width).
  final bool flexible;

  Widget _text(OreumTokens k, PressState s) => Text(
    label,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    textAlign: centered ? TextAlign.center : TextAlign.start,
    style: OreumType.label
        .weight(on ? FontWeight.w600 : FontWeight.w500)
        .copyWith(color: on || s.hovered ? k.fg : k.fgMuted),
  );

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Pressable(
      onTap: onTap,
      selected: on,
      focusInset: true,
      borderRadius: BorderRadius.circular(12),
      builder: (context, s) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        constraints: const BoxConstraints(minHeight: 44),
        padding: EdgeInsets.symmetric(horizontal: padH, vertical: 6),
        alignment: Alignment.center,
        decoration: on
            ? _segOn(k)
            : BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.transparent),
              ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[icon!, const SizedBox(width: 6)],
            if (flexible) Flexible(child: _text(k, s)) else _text(k, s),
          ],
        ),
      ),
    );
  }
}

/// A tab for [OreumTabs].
class TabItem<T> {
  const TabItem(this.value, this.label, {this.icon});
  final T value;
  final String label;

  /// Optional OreumIcon name shown before the label.
  final String? icon;
}

/// 세그먼트 탭 (Tabs, role=tablist) — items stretch evenly and scroll
/// horizontally when they do not fit.
class OreumTabs<T> extends StatelessWidget {
  const OreumTabs({
    super.key,
    required this.tabs,
    required this.value,
    required this.onChanged,
    this.iconSize = 16,
  });
  final List<TabItem<T>> tabs;
  final T value;
  final ValueChanged<T> onChanged;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return LayoutBuilder(
      builder: (context, box) => Container(
        decoration: BoxDecoration(
          color: k.fill,
          borderRadius: BorderRadius.circular(16),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < tabs.length; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                ConstrainedBox(
                  // Stretch evenly when the tabs fit; natural width otherwise.
                  constraints: BoxConstraints(
                    minWidth: box.maxWidth.isFinite
                        ? ((box.maxWidth - 8 - 4 * (tabs.length - 1)) /
                                  tabs.length)
                              .clamp(0, double.infinity)
                        : 0,
                  ),
                  child: _SegItem(
                    label: tabs[i].label,
                    on: tabs[i].value == value,
                    onTap: () => onChanged(tabs[i].value),
                    flexible: false,
                    icon: tabs[i].icon == null
                        ? null
                        : OreumIcon(
                            tabs[i].icon!,
                            size: iconSize,
                            color: tabs[i].value == value ? k.fg : k.fgMuted,
                          ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 선택 버튼 (OptionButton, course/tn.tsx) — on: primary-weak + 2 px primary
/// ring + ✓; optional [sub] line.
class OptionButton extends StatelessWidget {
  const OptionButton({
    super.key,
    required this.on,
    required this.onPressed,
    required this.label,
    this.sub,
    this.icon,
  });
  final bool on;
  final VoidCallback onPressed;
  final String label;
  final String? sub;
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Pressable(
      onTap: onPressed,
      selected: on,
      borderRadius: BorderRadius.circular(12),
      builder: (context, s) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? k.primaryWeak : (s.hovered ? k.fillWeak : k.surface),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: on ? k.primary : k.line, width: on ? 2 : 1),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (on)
                  OreumIcon(
                    'check',
                    size: 16,
                    strokeWidth: 2.4,
                    color: k.primaryStrong,
                  )
                else
                  ?icon,
                if (on || icon != null) const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: OreumType.label
                        .weight(FontWeight.w600)
                        .copyWith(
                          color: on ? k.primaryStrong : k.fg,
                          height: 1.25,
                        ),
                  ),
                ),
              ],
            ),
            if (sub != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  sub!,
                  textAlign: TextAlign.center,
                  style: OreumType.micro.copyWith(
                    color: on ? k.primaryStrong : k.fgMuted,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 넘기기 — "‹ 1 / 2 ›" right-aligned. Hidden when [total] < 2.
class Pager extends StatelessWidget {
  const Pager({
    super.key,
    required this.index,
    required this.total,
    required this.onChanged,
    required this.prevLabel,
    required this.nextLabel,
  });
  final int index;
  final int total;
  final ValueChanged<int> onChanged;
  final String prevLabel;
  final String nextLabel;

  @override
  Widget build(BuildContext context) {
    if (total < 2) return const SizedBox.shrink();
    final k = context.tokens;
    final atStart = index <= 0, atEnd = index >= total - 1;
    Widget btn(String icon, String label, bool off, VoidCallback go) =>
        Pressable(
          onTap: () {
            if (!off) go();
          },
          semanticLabel: label,
          borderRadius: BorderRadius.circular(44),
          builder: (_, s) => Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: s.hovered && !off ? k.fill : null,
            ),
            child: OreumIcon(icon, size: 20, color: off ? k.fgDisabled : k.fg),
          ),
        );
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        btn('chevron-left', prevLabel, atStart, () => onChanged(index - 1)),
        const SizedBox(width: 4),
        Semantics(
          liveRegion: true,
          child: Text(
            '${index + 1} / $total',
            style: OreumType.label.copyWith(
              color: k.fgMuted,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(width: 4),
        btn('chevron-right', nextLabel, atEnd, () => onChanged(index + 1)),
      ],
    );
  }
}

/// 둥근 담기 버튼 — 회색 원 + / 담으면 파란 원 ✓ (44 px).
class RoundAdd extends StatelessWidget {
  const RoundAdd({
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
    return Pressable(
      onTap: onPressed,
      toggled: on,
      semanticLabel: label,
      borderRadius: BorderRadius.circular(44),
      builder: (_, s) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: on ? k.primary : (s.hovered ? k.line : k.fill),
        ),
        child: OreumIcon(
          on ? 'check' : 'plus',
          size: 20,
          strokeWidth: 2.2,
          color: on ? Colors.white : k.fg,
        ),
      ),
    );
  }
}

/// A chip for [ChipsMore].
class ChipItem {
  const ChipItem({
    required this.key,
    required this.label,
    required this.active,
    required this.onPressed,
    this.count,
  });
  final String key;
  final String label;
  final String? count;
  final bool active;
  final VoidCallback onPressed;
}

/// 더보기 칩 줄 (ChipsMore) — only the first [first] chips plus active /
/// pinned ones show on a single scrolling line with 「더보기 ⌄」 at the end;
/// open, all chips wrap.
class ChipsMore extends StatefulWidget {
  const ChipsMore({
    super.key,
    required this.items,
    required this.moreLabel,
    required this.lessLabel,
    this.first = 2,
  });
  final List<ChipItem> items;
  final int first;
  final String moreLabel;
  final String lessLabel;

  @override
  State<ChipsMore> createState() => _ChipsMoreState();
}

class _ChipsMoreState extends State<ChipsMore> {
  bool _open = false;
  late Set<String> _pinned = _activeNow();

  Set<String> _activeNow() =>
      widget.items.where((x) => x.active).map((x) => x.key).toSet();

  @override
  void didUpdateWidget(ChipsMore old) {
    super.didUpdateWidget(old);
    final add = _activeNow().difference(_pinned);
    if (add.isNotEmpty) _pinned = {..._pinned, ...add};
  }

  void _toggle() => setState(() {
    if (_open) _pinned = _activeNow();
    _open = !_open;
  });

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    Widget chip(ChipItem x) => OreumChip(
      key: ValueKey(x.key),
      label: x.label,
      count: x.count,
      active: x.active,
      onPressed: x.onPressed,
    );
    final more = Pressable(
      onTap: _toggle,
      borderRadius: BorderRadius.circular(12),
      builder: (_, s) {
        final c = s.hovered ? k.fg : k.fgMuted;
        return Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _open ? widget.lessLabel : widget.moreLabel,
                style: OreumType.label
                    .weight(FontWeight.w500)
                    .copyWith(color: c),
              ),
              const SizedBox(width: 4),
              OreumIcon(
                _open ? 'chevron-up' : 'chevron-down',
                size: 16,
                color: c,
              ),
            ],
          ),
        );
      },
    );
    if (_open) {
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [...widget.items.map(chip), more],
      );
    }
    final items = widget.items;
    final shown = [
      for (var i = 0; i < items.length; i++)
        if (i < widget.first ||
            items[i].active ||
            _pinned.contains(items[i].key))
          items[i],
    ];
    final hidden = items.length - shown.length;
    return Row(
      children: [
        Expanded(
          child: ShaderMask(
            shaderCallback: (r) => const LinearGradient(
              colors: [Colors.black, Colors.black, Colors.transparent],
              stops: [0, .92, 1],
            ).createShader(r),
            blendMode: BlendMode.dstIn,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(1),
              child: Row(
                children: [
                  for (var i = 0; i < shown.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    chip(shown[i]),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (hidden > 0) ...[const SizedBox(width: 4), more],
      ],
    );
  }
}
