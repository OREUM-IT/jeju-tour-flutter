import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/tokens.dart';

/// Interaction state handed to [Pressable.builder].
class PressState {
  const PressState({
    required this.hovered,
    required this.pressed,
    required this.focused,
    required this.enabled,
  });
  final bool hovered;
  final bool pressed;

  /// Keyboard focus (focus-visible) — draw the focus ring.
  final bool focused;
  final bool enabled;
}

/// Shared tap target behind the kit's buttons, chips and rows: hover/pressed
/// states, keyboard activation (Enter/Space), the web's 2 px primary-bright
/// focus ring (UI.focus / UI.focusInset), `active:scale-[0.98]` and
/// `disabled:opacity-40`. Respects reduced motion for the press scale.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.builder,
    this.onTap,
    this.onLongPress,
    this.borderRadius = BorderRadius.zero,
    this.pressScale = 1,
    this.disabledOpacity = 0.4,
    this.focusInset = false,
    this.semanticLabel,
    this.selected,
    this.toggled,
    this.button = true,
    this.tooltip,
    this.focusNode,
    this.autofocus = false,
  });

  final Widget Function(BuildContext context, PressState state) builder;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final BorderRadius borderRadius;

  /// 0.98 for buttons/tiles, 1 for rows.
  final double pressScale;
  final double disabledOpacity;

  /// Draw the focus ring inside the bounds (-outline-offset-2).
  final bool focusInset;
  final String? semanticLabel;

  /// aria-selected / aria-current.
  final bool? selected;

  /// aria-pressed (toggle chips).
  final bool? toggled;
  final bool button;
  final String? tooltip;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _hover = false, _down = false, _focus = false;

  bool get _enabled => widget.onTap != null || widget.onLongPress != null;

  @override
  Widget build(BuildContext context) {
    final enabled = _enabled;
    final state = PressState(
      hovered: enabled && _hover,
      pressed: enabled && _down,
      focused: enabled && _focus,
      enabled: enabled,
    );
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    Widget child = widget.builder(context, state);
    if (state.focused) {
      final ring = context.tokens.primaryBright;
      final r = widget.borderRadius;
      child = Stack(
        clipBehavior: Clip.none,
        children: [
          child,
          Positioned.fill(
            left: widget.focusInset ? 0 : -4,
            top: widget.focusInset ? 0 : -4,
            right: widget.focusInset ? 0 : -4,
            bottom: widget.focusInset ? 0 : -4,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: widget.focusInset
                      ? r
                      : r + BorderRadius.circular(4),
                  border: Border.all(color: ring, width: 2),
                ),
              ),
            ),
          ),
        ],
      );
    }
    if (widget.pressScale != 1 && !reduce) {
      child = AnimatedScale(
        scale: state.pressed ? widget.pressScale : 1,
        duration: const Duration(milliseconds: 150),
        child: child,
      );
    }
    if (!enabled && widget.disabledOpacity < 1) {
      child = Opacity(opacity: widget.disabledOpacity, child: child);
    }
    child = FocusableActionDetector(
      enabled: enabled,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      mouseCursor: enabled
          ? SystemMouseCursors.click
          : SystemMouseCursors.forbidden,
      onShowHoverHighlight: (v) => setState(() => _hover = v),
      onShowFocusHighlight: (v) => setState(() => _focus = v),
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onTap?.call();
            return null;
          },
        ),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        child: child,
      ),
    );
    child = Semantics(
      button: widget.button,
      enabled: enabled,
      selected: widget.selected,
      toggled: widget.toggled,
      label: widget.semanticLabel,
      child: child,
    );
    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      child = Tooltip(message: widget.tooltip!, child: child);
    }
    return child;
  }
}
