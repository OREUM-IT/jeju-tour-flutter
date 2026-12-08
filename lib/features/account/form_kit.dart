/// Small form pieces shared by the WP9 screens (account, 내 여행, tickets,
/// community). They follow the web's FIELD / label / underline-link classes
/// (components/ui.tsx), which the foundation kit draws slightly differently
/// (its FieldLabel is the 13 px fg-muted LABEL).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/feedback.dart';
import '../../ui/inputs.dart';
import '../../ui/modal.dart';
import '../../ui/pressable.dart';

/// `<label class="block text-label font-semibold">` + the field 4 px below.
/// [small] is the caption label used by tickets and the community board.
///
/// As the web's `<label>` names the input inside it, the block names the
/// [OreumField] under it ([nameOf]): by [label] alone, without the
/// [trailing] '(필수)' / '(선택)'. The label stays a text of its own.
class FieldBlock extends StatelessWidget {
  const FieldBlock({
    super.key,
    required this.label,
    required this.child,
    this.trailing,
    this.small = false,
    this.weight = FontWeight.w600,
    this.gap = 4,
  });
  final String label;
  final Widget child;

  /// Text after the label ('(필수)' / '(선택)').
  final Widget? trailing;
  final bool small;
  final FontWeight weight;
  final double gap;

  /// The label of the nearest [FieldBlock] above [context], if any.
  static String? nameOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_FieldBlockName>()?.name;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final style = (small ? OreumType.caption : OreumType.label)
        .weight(weight)
        .copyWith(color: k.fg);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text.rich(
          TextSpan(
            text: label,
            children: [
              if (trailing != null) ...[
                const TextSpan(text: ' '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: trailing!,
                ),
              ],
            ],
          ),
          style: style,
        ),
        SizedBox(height: gap),
        _FieldBlockName(name: label, child: child),
      ],
    );
  }
}

class _FieldBlockName extends InheritedWidget {
  const _FieldBlockName({required this.name, required super.child});
  final String name;

  @override
  bool updateShouldNotify(_FieldBlockName old) => old.name != name;
}

/// The web's FIELD input (fill, radius 12, 16 px text). Its accessible name
/// is [semanticLabel], else the label of the [FieldBlock] it is in, else its
/// [hint] — one text-field node that keeps the name after text is typed.
class OreumField extends StatelessWidget {
  const OreumField({
    super.key,
    required this.controller,
    this.onChanged,
    this.onSubmitted,
    this.hint,
    this.enabled = true,
    this.readOnly = false,
    this.maxLength,
    this.keyboardType,
    this.obscureText = false,
    this.autofillHints,
    this.inputFormatters,
    this.minLines,
    this.maxLines = 1,
    this.focusNode,
    this.textCapitalization = TextCapitalization.none,
    this.semanticLabel,
    this.error = false,
    this.prefixIcon,
    this.textInputAction,
  });

  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? hint;
  final bool enabled;
  final bool readOnly;
  final int? maxLength;
  final TextInputType? keyboardType;
  final bool obscureText;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final int? minLines;
  final int? maxLines;
  final FocusNode? focusNode;
  final TextCapitalization textCapitalization;
  final String? semanticLabel;
  final bool error;
  final Widget? prefixIcon;
  final TextInputAction? textInputAction;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final name = FieldName.of(
      semanticLabel ?? FieldBlock.nameOf(context),
      hint,
    );
    final style = OreumType.body.copyWith(color: k.fg);
    final lines = obscureText ? 1 : maxLines;
    return FieldName(
      name,
      child: Opacity(
        opacity: enabled ? 1 : .6,
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          enabled: enabled,
          readOnly: readOnly,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          maxLength: maxLength,
          keyboardType: keyboardType,
          obscureText: obscureText,
          autofillHints: autofillHints,
          inputFormatters: inputFormatters,
          textCapitalization: textCapitalization,
          textInputAction: textInputAction,
          minLines: obscureText ? 1 : minLines,
          maxLines: lines,
          style: style,
          decoration: oreumFieldDecoration(
            context,
            hint: hint,
            error: error,
            prefixIcon: prefixIcon,
            hintIsName: name == hint,
            style: style,
            maxLines: lines,
          ),
        ),
      ),
    );
  }
}

/// `min-h-11 text-caption underline` text button.
class UnderlineButton extends StatelessWidget {
  const UnderlineButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color,
    this.bold = false,
    this.minHeight = 44,
    this.style,
  });
  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final bool bold;
  final double minHeight;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final c = color ?? k.fg;
    return Pressable(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(8),
      disabledOpacity: .5,
      button: true,
      builder: (_, s) => ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: (style ?? OreumType.caption)
                  .weight(bold ? FontWeight.w600 : FontWeight.w400)
                  .copyWith(
                    color: c,
                    decoration: TextDecoration.underline,
                    decorationColor: c,
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A rounded note box (`rounded-xl bg-… p-3 text-caption`), announced as a
/// live region (role=status / role=alert).
class NoteBox extends StatelessWidget {
  const NoteBox(
    this.text, {
    super.key,
    this.kind = NoticeKind.info,
    this.padding = 12,
    this.action,
  });
  final String text;
  final NoticeKind kind;
  final double padding;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final (fg, bg) = switch (kind) {
      NoticeKind.error => (k.danger, k.dangerWeak),
      NoticeKind.info => (k.textPrimary, k.primaryWeak),
      NoticeKind.success => (k.success, k.successWeak),
      NoticeKind.warning => (k.warning, k.warningWeak),
    };
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(padding),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text, style: OreumType.caption.copyWith(color: fg)),
            ?action,
          ],
        ),
      ),
    );
  }
}

/// Spinner + text on one line (role=status).
class StatusLine extends StatelessWidget {
  const StatusLine(
    this.text, {
    super.key,
    this.style,
    this.center = false,
    this.padding = EdgeInsets.zero,
  });
  final String text;
  final TextStyle? style;
  final bool center;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final s = style ?? OreumType.caption.copyWith(color: k.fgSubtle);
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: padding,
        child: Row(
          mainAxisAlignment: center
              ? MainAxisAlignment.center
              : MainAxisAlignment.start,
          children: [
            Spinner(color: s.color),
            const SizedBox(width: 8),
            Flexible(child: Text(text, style: s)),
          ],
        ),
      ),
    );
  }
}

/// window.confirm — a small modal with 취소 / [confirmLabel]. True on confirm.
Future<bool> confirmAction(
  BuildContext context,
  String message, {
  String confirmLabel = '확인',
  bool danger = false,
  String? title,
}) async {
  final ok = await showOreumModal<bool>(
    context,
    title: title ?? context.t('확인'),
    size: ModalSize.sm,
    builder: (ctx) {
      final k = ctx.tokens;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, style: OreumType.label.copyWith(color: k.fgMuted)),
          const SizedBox(height: 20),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              OreumButton(
                variant: ButtonVariant.secondary,
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(ctx.t('취소')),
              ),
              OreumButton(
                variant: danger ? ButtonVariant.danger : ButtonVariant.primary,
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(ctx.t(confirmLabel)),
              ),
            ],
          ),
        ],
      );
    },
  );
  return ok ?? false;
}

/// A two-column grid that collapses to one column below [breakpoint].
class TwoColumns extends StatelessWidget {
  const TwoColumns({
    super.key,
    required this.children,
    this.breakpoint = 0,
    this.gap = 12,
    this.runGap,
    this.columns = 2,
  });
  final List<Widget> children;

  /// Container width below which items stack (0 = always side by side).
  final double breakpoint;
  final double gap;
  final double? runGap;
  final int columns;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final cols = c.maxWidth < breakpoint ? 1 : columns;
      final rows = <Widget>[];
      for (var i = 0; i < children.length; i += cols) {
        final cells = <Widget>[];
        for (var j = 0; j < cols; j++) {
          if (j > 0) cells.add(SizedBox(width: gap));
          final idx = i + j;
          cells.add(
            Expanded(
              child: idx < children.length
                  ? children[idx]
                  : const SizedBox.shrink(),
            ),
          );
        }
        if (rows.isNotEmpty) rows.add(SizedBox(height: runGap ?? gap));
        rows.add(
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: cells),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: rows,
      );
    },
  );
}
