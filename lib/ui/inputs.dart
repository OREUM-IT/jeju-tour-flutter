import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../i18n/locale_controller.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'icons/oreum_icons.dart';
import 'pressable.dart';

/// Field label — 13 semibold fg-muted, 6 px below (LABEL).
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: OreumType.caption
          .weight(FontWeight.w600)
          .copyWith(color: context.tokens.fgMuted),
    ),
  );
}

/// The accessible name of the text field under it — the web's `<label>`
/// text, `aria-label`, or else its placeholder (components/ui.tsx Input ·
/// SearchField · TagInput).
///
/// A plain label: it joins the text field's own semantics node, so the field
/// is one node that keeps its name after text is typed (a hint drawn by
/// [InputDecoration] is only part of the label while the field is empty).
/// Never `Semantics(textField: true)` here: the field's render object sets
/// that flag too, two configurations with a flag in common cannot share a
/// node, and the wrapper would become a second, inert text field.
class FieldName extends StatelessWidget {
  const FieldName(this.name, {super.key, required this.child});
  final String? name;
  final Widget child;

  /// The name a field takes: [given] (label / aria-label), else its [hint].
  static String? of(String? given, String? hint) {
    if (given != null && given.isNotEmpty) return given;
    return hint != null && hint.isNotEmpty ? hint : null;
  }

  @override
  Widget build(BuildContext context) =>
      name == null ? child : Semantics(label: name, child: child);
}

/// [hint] as `InputDecoration.hintText` draws it (input_decorator.dart
/// `_getInlineHintStyle` + the hint `Text`), but not spoken: for
/// `InputDecoration.hint` when the field's [FieldName] is the same sentence.
/// [style] is the text field's style, [maxLines] its maxLines.
Widget unspokenHint(
  BuildContext context,
  String hint, {
  TextStyle? style,
  TextStyle? hintStyle,
  int? maxLines = 1,
}) {
  final theme = Theme.of(context);
  final merged =
      (theme.useMaterial3
              ? theme.textTheme.bodyLarge!
              : theme.textTheme.titleMedium!)
          .merge(style)
          .merge(hintStyle);
  return ExcludeSemantics(
    child: Text(
      hint,
      style: merged,
      overflow:
          merged.overflow ?? (maxLines == null ? null : TextOverflow.ellipsis),
      textAlign: TextAlign.start,
      maxLines: maxLines,
    ),
  );
}

/// FIELD — fill background, no border, radius 12, 16×10 padding, 16 px text;
/// focus: surface + primary-bright border + 2 px primary-bright/30 ring
/// (approximated by a 2 px border); error: danger border.
///
/// [hintIsName]: the field's accessible name ([FieldName]) is the same
/// sentence as [hint] (the web's `placeholder` + equal `aria-label`, or a
/// placeholder alone). The hint is then drawn exactly as before but kept out
/// of the semantics tree, so the name is read once while the field is empty.
/// [style] and [maxLines] must be the text field's own in that case.
InputDecoration oreumFieldDecoration(
  BuildContext context, {
  String? hint,
  bool error = false,
  Widget? prefixIcon,
  Widget? suffixIcon,
  EdgeInsetsGeometry? contentPadding,
  double radius = 12,
  bool hintIsName = false,
  TextStyle? style,
  int? maxLines = 1,
}) {
  final k = context.tokens;
  OutlineInputBorder b(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(radius),
    borderSide: BorderSide(color: c, width: w),
  );
  final hintStyle = OreumType.body.copyWith(color: k.fgSubtle);
  final unspoken = hintIsName && hint != null;
  return InputDecoration(
    isDense: true,
    hintText: unspoken ? null : hint,
    hint: unspoken
        ? unspokenHint(
            context,
            hint,
            style: style,
            hintStyle: hintStyle,
            maxLines: maxLines,
          )
        : null,
    hintStyle: hintStyle,
    filled: true,
    fillColor: k.fill,
    hoverColor: Colors.transparent,
    contentPadding:
        contentPadding ??
        const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
    prefixIcon: prefixIcon,
    suffixIcon: suffixIcon,
    counterText: '',
    border: b(error ? k.danger : Colors.transparent),
    enabledBorder: b(error ? k.danger : Colors.transparent),
    disabledBorder: b(Colors.transparent),
    focusedBorder: b(error ? k.danger : k.primaryBright, 2),
    errorBorder: b(k.danger),
    focusedErrorBorder: b(k.danger, 2),
  );
}

/// 입력 칸 (Input) — label above, error message (13 px danger) below.
/// Controlled through [controller], or [initialValue] + [onChanged].
class OreumInput extends StatefulWidget {
  const OreumInput({
    super.key,
    this.label,
    this.controller,
    this.initialValue,
    this.onChanged,
    this.onSubmitted,
    this.hint,
    this.error,
    this.enabled = true,
    this.maxLength,
    this.keyboardType,
    this.obscureText = false,
    this.autofillHints,
    this.textInputAction,
    this.inputFormatters,
    this.suffix,
    this.maxLines = 1,
    this.focusNode,
    this.semanticLabel,
  });

  final String? label;

  /// The field's accessible name when it is not the visible [label] (the
  /// web's `aria-label`, or a `<label htmlFor>` drawn by the caller). Without
  /// it the field is named by [label], else by [hint].
  final String? semanticLabel;
  final TextEditingController? controller;
  final String? initialValue;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? hint;
  final String? error;
  final bool enabled;
  final int? maxLength;
  final TextInputType? keyboardType;
  final bool obscureText;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final Widget? suffix;
  final int? maxLines;
  final FocusNode? focusNode;

  @override
  State<OreumInput> createState() => _OreumInputState();
}

class _OreumInputState extends State<OreumInput> {
  TextEditingController? _own;
  TextEditingController get _c =>
      widget.controller ??
      (_own ??= TextEditingController(text: widget.initialValue));

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final err = widget.error;
    final name = FieldName.of(
      widget.semanticLabel ?? widget.label,
      widget.hint,
    );
    final style = OreumType.body.copyWith(color: k.fg);
    final maxLines = widget.obscureText ? 1 : widget.maxLines;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.label != null) FieldLabel(widget.label!),
        FieldName(
          name,
          child: Opacity(
            opacity: widget.enabled ? 1 : .5,
            child: TextField(
              controller: _c,
              focusNode: widget.focusNode,
              enabled: widget.enabled,
              onChanged: widget.onChanged,
              onSubmitted: widget.onSubmitted,
              maxLength: widget.maxLength,
              keyboardType: widget.keyboardType,
              obscureText: widget.obscureText,
              autofillHints: widget.autofillHints,
              textInputAction: widget.textInputAction,
              inputFormatters: widget.inputFormatters,
              maxLines: maxLines,
              style: style,
              decoration: oreumFieldDecoration(
                context,
                hint: widget.hint,
                error: err != null && err.isNotEmpty,
                suffixIcon: widget.suffix,
                hintIsName: name == widget.hint,
                style: style,
                maxLines: maxLines,
              ),
            ),
          ),
        ),
        if (err != null && err.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Semantics(
              liveRegion: true,
              child: Text(
                err,
                style: OreumType.caption.copyWith(color: k.danger),
              ),
            ),
          ),
      ],
    );
  }
}

/// `<option>` — [group] puts consecutive options under one heading
/// (optgroup).
class SelectOption<T> {
  const SelectOption(this.value, this.label, {this.group});
  final T value;
  final String label;
  final String? group;
}

/// 고르기 칸 (Select) — FIELD style with chevron-down 20 at right 14. Labels
/// are shown as given (translate before passing).
class OreumSelect<T> extends StatelessWidget {
  const OreumSelect({
    super.key,
    this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });
  final String? label;
  final T value;
  final List<SelectOption<T>> options;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final items = <DropdownMenuItem<T>>[];
    String? group;
    for (final o in options) {
      if (o.group != null && o.group != group) {
        items.add(
          DropdownMenuItem<T>(
            enabled: false,
            value: null,
            child: Text(
              o.group!,
              style: OreumType.caption
                  .weight(FontWeight.w700)
                  .copyWith(color: k.fgSubtle),
            ),
          ),
        );
      }
      group = o.group;
      items.add(
        DropdownMenuItem<T>(
          value: o.value,
          child: Text(
            o.label,
            overflow: TextOverflow.ellipsis,
            style: OreumType.body.copyWith(color: k.fg),
          ),
        ),
      );
    }
    final has = options.any((o) => o.value == value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) FieldLabel(label!),
        Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.only(left: 16, right: 14),
          decoration: BoxDecoration(
            color: k.fill,
            borderRadius: BorderRadius.circular(12),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: has ? value : null,
              isExpanded: true,
              dropdownColor: k.surface,
              borderRadius: BorderRadius.circular(12),
              icon: OreumIcon('chevron-down', size: 20, color: k.fgSubtle),
              items: items,
              onChanged: onChanged == null
                  ? null
                  : (v) {
                      if (v is T) onChanged!(v);
                    },
            ),
          ),
        ),
      ],
    );
  }
}

/// 검색 칸 (SearchField) — height 48, radius 16, fill, search icon 20 at
/// left 16, text from 44. Enter calls [onSubmitted] (callers decide whether
/// Enter searches; the explore AI search ignores it on purpose). Named by
/// [semanticLabel] (the web's `aria-label` / `<label htmlFor>`), else by
/// [hint] (its placeholder).
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    this.controller,
    this.onChanged,
    this.onSubmitted,
    this.hint,
    this.semanticLabel,
    this.focusNode,
    this.trailing,
    this.autofocus = false,
  });
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? hint;
  final String? semanticLabel;
  final FocusNode? focusNode;
  final Widget? trailing;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final name = FieldName.of(semanticLabel, hint);
    final style = OreumType.body.copyWith(color: k.fg);
    return FieldName(
      name,
      child: SizedBox(
        height: 48,
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          autofocus: autofocus,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          textInputAction: TextInputAction.search,
          style: style,
          decoration: oreumFieldDecoration(
            context,
            hint: hint,
            hintIsName: name == hint,
            style: style,
            radius: 16,
            contentPadding: const EdgeInsets.only(
              right: 16,
              top: 13,
              bottom: 13,
            ),
            prefixIcon: Padding(
              padding: const EdgeInsets.only(left: 16, right: 8),
              child: OreumIcon('search', size: 20, color: k.fgSubtle),
            ),
            suffixIcon: trailing,
          ).copyWith(prefixIconConstraints: const BoxConstraints(minWidth: 44)),
        ),
      ),
    );
  }
}

/// 태그 입력 (TagInput) — Enter or comma adds (comma-separated values split),
/// Backspace on an empty field removes the last tag, blur adds; max [max];
/// up to 6 '+ suggestion' chips. Suggestions are app strings (shown through
/// t(), stored in Korean); typed text is never sent to translation.
class TagInput extends StatefulWidget {
  const TagInput({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.hint,
    this.suggestions = const [],
    this.max = 8,
  });
  final String label;
  final List<String> value;
  final ValueChanged<List<String>> onChanged;
  final String? hint;
  final List<String> suggestions;
  final int max;

  /// The web's add(): split on , or ，, trim, de-duplicate, cap at [max].
  static List<String> addTo(List<String> value, String raw, int max) {
    final items = raw
        .split(RegExp('[,，]'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty);
    final out = <String>[];
    for (final v in [...value, ...items]) {
      if (!out.contains(v)) out.add(v);
    }
    return out.take(max).toList();
  }

  @override
  State<TagInput> createState() => _TagInputState();
}

class _TagInputState extends State<TagInput> {
  final _text = TextEditingController();
  late final FocusNode _focus = FocusNode(onKeyEvent: _onKey);

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus && _text.text.trim().isNotEmpty) _add(_text.text);
      setState(() {});
    });
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.backspace &&
        _text.text.isEmpty &&
        widget.value.isNotEmpty) {
      widget.onChanged(widget.value.sublist(0, widget.value.length - 1));
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _add(String raw) {
    widget.onChanged(TagInput.addTo(widget.value, raw, widget.max));
    _text.clear();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    String shown(String v) => widget.suggestions.contains(v) ? context.t(v) : v;
    final focused = _focus.hasFocus;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        FieldLabel(widget.label),
        AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: focused ? k.surface : k.fill,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: focused
                  ? k.primaryBright.withValues(alpha: .4)
                  : Colors.transparent,
              width: 2,
            ),
          ),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final v in widget.value)
                Container(
                  padding: const EdgeInsets.only(
                    left: 8,
                    right: 4,
                    top: 2,
                    bottom: 2,
                  ),
                  decoration: BoxDecoration(
                    color: k.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: k.line),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        shown(v),
                        style: OreumType.caption
                            .weight(FontWeight.w500)
                            .copyWith(color: k.fg),
                      ),
                      Pressable(
                        semanticLabel: context.t('{name} 삭제', {
                          'name': shown(v),
                        }),
                        borderRadius: BorderRadius.circular(6),
                        onTap: () => widget.onChanged(
                          widget.value.where((x) => x != v).toList(),
                        ),
                        builder: (_, s) => Container(
                          width: 20,
                          height: 20,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: s.hovered ? k.fill : null,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: OreumIcon('x', size: 14, color: k.fgSubtle),
                        ),
                      ),
                    ],
                  ),
                ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 128, maxWidth: 600),
                child: IntrinsicWidth(
                  // `<label htmlFor={id}>` — the label above names the input;
                  // the placeholder is only there while there is no tag.
                  child: FieldName(
                    widget.label,
                    child: TextField(
                      controller: _text,
                      focusNode: _focus,
                      style: OreumType.body.copyWith(color: k.fg),
                      onChanged: (v) {
                        if (v.endsWith(',') || v.endsWith('，')) {
                          if (v.substring(0, v.length - 1).trim().isNotEmpty) {
                            _add(v.substring(0, v.length - 1));
                          } else {
                            _text.clear();
                          }
                        }
                      },
                      onSubmitted: (v) {
                        if (v.trim().isNotEmpty) _add(v);
                        _focus.requestFocus();
                      },
                      decoration: InputDecoration.collapsed(
                        hintText: widget.value.isEmpty ? widget.hint : '',
                        hintStyle: OreumType.body.copyWith(color: k.fgSubtle),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (widget.suggestions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s
                    in widget.suggestions
                        .where((s) => !widget.value.contains(s))
                        .take(6))
                  Pressable(
                    onTap: () => _add(s),
                    borderRadius: BorderRadius.circular(8),
                    builder: (_, st) => Container(
                      constraints: const BoxConstraints(minHeight: 32),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: st.hovered ? k.line : k.fill,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          OreumIcon(
                            'plus',
                            size: 12,
                            strokeWidth: 2.4,
                            color: st.hovered ? k.fg : k.fgMuted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            context.t(s),
                            style: OreumType.caption
                                .weight(FontWeight.w500)
                                .copyWith(color: st.hovered ? k.fg : k.fgMuted),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
