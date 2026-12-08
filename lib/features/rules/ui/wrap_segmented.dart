/// 세그먼트 (components/ui.tsx Segmented) whose labels may wrap onto a second
/// line instead of being cut — the web's report-scope / audience / map-layer
/// segments (buttons without `whitespace-nowrap`) must fit at 360 px in all
/// twelve languages.
library;

import 'package:flutter/material.dart';

import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/inputs.dart';
import '../../../ui/pressable.dart';

class WrapSegmented<T> extends StatelessWidget {
  const WrapSegmented({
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
    return Semantics(
      container: true,
      label: label,
      child: Column(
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
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < options.length; i++) ...[
                    if (i > 0) const SizedBox(width: 4),
                    Expanded(
                      child: _Item(
                        label: options[i].label,
                        on: options[i].value == value,
                        onTap: () => onChanged(options[i].value),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: on,
      child: Pressable(
        onTap: onTap,
        selected: on,
        focusInset: true,
        borderRadius: BorderRadius.circular(12),
        builder: (context, s) => AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: const BoxConstraints(minHeight: 44),
          // The web lets a long word run into the px-2 padding; 4 px keeps
          // the same text width inside the cell. The ring is painted over
          // (ring-1, no layout) like the web.
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? k.surface : null,
            borderRadius: BorderRadius.circular(12),
          ),
          foregroundDecoration: on
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: k.line),
                )
              : null,
          child: Text(
            label,
            textAlign: TextAlign.center,
            softWrap: true,
            style: OreumType.label
                .weight(on ? FontWeight.w600 : FontWeight.w500)
                .copyWith(
                  color: on || s.hovered ? k.fg : k.fgMuted,
                  height: 1.3,
                ),
          ),
        ),
      ),
    );
  }
}
