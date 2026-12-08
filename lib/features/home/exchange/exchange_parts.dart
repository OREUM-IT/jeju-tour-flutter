/// Small exchange-screen parts — currency flag, 2-way segment, field box,
/// select, links.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../i18n/i18n.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/common.dart' show openLink;
import '../../../ui/pressable.dart';

const _currencyFlags = <String, String>{
  'USD': 'us',
  'EUR': 'eu',
  'JPY': 'jp',
  'CNY': 'cn',
  'GBP': 'gb',
  'AUD': 'au',
  'CAD': 'ca',
  'HKD': 'hk',
  'TWD': 'tw',
  'SGD': 'sg',
  'THB': 'th',
  'IDR': 'id',
  'MYR': 'my',
  'KRW': 'kr',
};

/// Decorative 24×18 flag (CurrencyFlag.tsx); null for an unknown code.
class CurrencyFlag extends StatelessWidget {
  const CurrencyFlag(this.currency, {super.key});
  final String currency;

  static String? assetFor(String currency) {
    final f = _currencyFlags[currency.trim().toUpperCase()];
    return f == null ? null : 'assets/images/currency-flags/$f.svg';
  }

  @override
  Widget build(BuildContext context) {
    final a = assetFor(currency);
    if (a == null) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: Container(
        width: 24,
        height: 18,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(2),
          border: Border.all(color: context.tokens.line),
        ),
        child: SvgPicture.asset(a, fit: BoxFit.cover),
      ),
    );
  }
}

/// A trough of equal pressed buttons (grid gap-1 rounded bg-fill p-1).
class PressGroup<T> extends StatelessWidget {
  const PressGroup({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.small = false,
    this.label,
  });
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;
  final bool small;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Semantics(
      label: label,
      container: true,
      child: Container(
        padding: EdgeInsets.all(small ? 2 : 4),
        decoration: BoxDecoration(
          color: k.fill,
          borderRadius: BorderRadius.circular(small ? 8 : 12),
        ),
        child: Row(
          mainAxisSize: small ? MainAxisSize.min : MainAxisSize.max,
          children: [
            for (var i = 0; i < options.length; i++) ...[
              if (i > 0) SizedBox(width: small ? 4 : 4),
              _wrap(
                small,
                Pressable(
                  onTap: () => onChanged(options[i].$1),
                  toggled: options[i].$1 == value,
                  borderRadius: BorderRadius.circular(small ? 6 : 8),
                  builder: (_, s) {
                    final on = options[i].$1 == value;
                    return Container(
                      constraints: BoxConstraints(minHeight: small ? 32 : 44),
                      alignment: Alignment.center,
                      padding: EdgeInsets.symmetric(
                        horizontal: small ? 8 : 6,
                        vertical: small ? 0 : 8,
                      ),
                      decoration: BoxDecoration(
                        color: on ? k.surface : Colors.transparent,
                        borderRadius: BorderRadius.circular(small ? 6 : 8),
                        border: on && !small ? Border.all(color: k.line) : null,
                      ),
                      child: Text(
                        options[i].$2,
                        textAlign: TextAlign.center,
                        style: (small ? OreumType.micro : OreumType.micro)
                            .weight(small ? FontWeight.w500 : FontWeight.w600)
                            .copyWith(
                              height: 1.375,
                              color: on
                                  ? k.primary
                                  : (s.hovered ? k.fg : k.fgMuted),
                            ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static Widget _wrap(bool small, Widget w) => small ? w : Expanded(child: w);
}

/// Bordered field look (rounded-lg border-line bg-surface).
BoxDecoration fieldBox(OreumTokens k) => BoxDecoration(
  color: k.surface,
  borderRadius: BorderRadius.circular(8),
  border: Border.all(color: k.line),
);

/// A compact native-like select (min-h-10, caption text).
class SmallSelect<T> extends StatelessWidget {
  const SmallSelect({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.semanticLabel,
  });
  final T value;
  final List<(T, String)> items;
  final ValueChanged<T> onChanged;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Semantics(
      label: semanticLabel,
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: fieldBox(k),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            value: value,
            isExpanded: true,
            isDense: true,
            dropdownColor: k.surface,
            borderRadius: BorderRadius.circular(8),
            style: OreumType.caption.copyWith(color: k.fg),
            items: [
              for (final (v, label) in items)
                DropdownMenuItem<T>(
                  value: v,
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) {
              if (v != null) onChanged(v);
            },
          ),
        ),
      ),
    );
  }
}

/// type=number amount field (min-h-10 rounded-lg border border-line
/// bg-surface px-3 text-caption tabular-nums; UI.focus).
///
/// One outline, drawn by the field itself. `border: InputBorder.none` alone
/// leaves the theme's enabled and focused outlines in place, which showed as
/// a second outline inside a box border.
///
/// The outline and the fill are as high as the content (line + padding);
/// `InputDecoration.constraints` only sizes the box around them. So the
/// 40 px of min-h-10 come from the padding, worked out from the line as the
/// field lays it out, and the field still grows with larger text.
///
/// The name is the web's `<label htmlFor>`: a Semantics label around the
/// field joins the text field's own node (`semanticCounterText` names only a
/// visible counter).
class AmountField extends StatelessWidget {
  const AmountField({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.invalid,
    this.semanticLabel,
  });
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final bool invalid;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    OutlineInputBorder outline(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: color, width: width),
        );
    final rest = outline(invalid ? k.danger : k.line);
    final focused = outline(invalid ? k.danger : k.primaryBright, 2);
    final style = OreumType.caption.copyWith(
      color: k.fg,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final line = _fieldLineHeight(context, style);
    return Semantics(
      label: semanticLabel,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-eE]')),
        ],
        style: style,
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: k.surface,
          hoverColor: Colors.transparent,
          constraints: const BoxConstraints(minHeight: _amountMinHeight),
          contentPadding: EdgeInsets.symmetric(
            horizontal: 12,
            vertical: math.max(10, (_amountMinHeight - line) / 2),
          ),
          border: rest,
          enabledBorder: rest,
          disabledBorder: rest,
          errorBorder: rest,
          focusedBorder: focused,
          focusedErrorBorder: focused,
        ),
      ),
    );
  }
}

/// min-h-10.
const double _amountMinHeight = 40;

/// The height of one line of [style] in a single-line text field at the
/// current text scale. EditableText forces a strut made from its style, and
/// the laid-out line is not always size × height (13 × 1.45 comes out as
/// 19 px, not 18.85).
double _fieldLineHeight(BuildContext context, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: ' ', style: style),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
    strutStyle: StrutStyle.fromTextStyle(style, forceStrutHeight: true),
    maxLines: 1,
  )..layout();
  final height = painter.height;
  painter.dispose();
  return height;
}

/// An underlined text link opening outside the app.
class ExternalLink extends StatelessWidget {
  const ExternalLink({
    super.key,
    required this.url,
    required this.label,
    this.color,
    this.bold = false,
    this.style,
  });
  final String url;
  final String label;
  final Color? color;
  final bool bold;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final base = style ?? OreumType.micro;
    return Pressable(
      onTap: () => openLink(context, url),
      semanticLabel: '$label (${context.t('새 창')})',
      builder: (_, _) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 32),
        child: Align(
          alignment: Alignment.centerLeft,
          widthFactor: 1,
          child: Text(
            label,
            style: base
                .weight(bold ? FontWeight.w600 : FontWeight.w400)
                .copyWith(
                  color: color ?? k.fgSubtle,
                  decoration: TextDecoration.underline,
                  decorationColor: color ?? k.fgSubtle,
                ),
          ),
        ),
      ),
    );
  }
}

/// A plain text action (다시 불러오기).
class TextAction extends StatelessWidget {
  const TextAction({super.key, required this.label, required this.onPressed});
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onPressed,
    borderRadius: BorderRadius.circular(8),
    builder: (_, _) => ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 36),
      child: Align(
        alignment: Alignment.centerLeft,
        widthFactor: 1,
        child: Text(
          label,
          style: OreumType.caption
              .weight(FontWeight.w600)
              .copyWith(color: context.tokens.primary),
        ),
      ),
    ),
  );
}

/// Rounded fill box with a message and actions (loading failed).
class FillNotice extends StatelessWidget {
  const FillNotice({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: k.fill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: DefaultTextStyle.merge(
        style: OreumType.caption.copyWith(color: k.fgMuted),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
      ),
    );
  }
}

/// Centred status line while loading (min height [height]).
class LoadingLine extends StatelessWidget {
  const LoadingLine(this.text, {super.key, this.height = 192});
  final String text;
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: SizedBox(
      height: height,
      child: Center(
        child: Text(
          text,
          style: OreumType.caption.copyWith(color: context.tokens.fgSubtle),
        ),
      ),
    ),
  );
}
