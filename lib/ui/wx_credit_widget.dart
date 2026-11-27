import 'package:flutter/material.dart';

import '../i18n/locale_controller.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'wx_credit.dart';

export 'wx_credit.dart';

/// caption (12 px fg-muted) · footer (top border) · inline (' · ' prefix) ·
/// overlay (map chip).
enum WxCreditVariant { caption, footer, inline, overlay }

/// 날씨 출처 한 줄 (WxCredit) — the legally required KMA attribution on every
/// view that shows KMA values. Always fg-muted (contrast on painted
/// backgrounds). Renders nothing when no source is visible, unless [reserve]
/// keeps a one-line slot for late data.
///
/// ```dart
/// WxCredit(spec: specFromSrc([day.src]))
/// WxCredit(parts: [WxCreditPart(summit, label: t('정상부')), ...])
/// ```
class WxCredit extends StatelessWidget {
  const WxCredit({
    super.key,
    this.spec,
    this.parts,
    this.variant = WxCreditVariant.caption,
    this.brief = false,
    this.note,
    this.reserve = false,
    this.margin,
  });
  final WxCreditSpec? spec;
  final List<WxCreditPart>? parts;
  final WxCreditVariant variant;
  final bool brief;
  final String? note;
  final bool reserve;

  /// Replaces the default outer spacing (caption mt-1.5 · footer mt-3).
  final EdgeInsetsGeometry? margin;

  /// The text this widget shows (tests, inline use).
  static List<String>? linesFor(
    BuildContext context, {
    WxCreditSpec? spec,
    List<WxCreditPart>? parts,
    bool brief = false,
  }) => wxCreditLines(
    parts ?? [WxCreditPart(spec)],
    context.translator.fn,
    context.appLocale,
    brief: brief,
  );

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final lines = linesFor(context, spec: spec, parts: parts, brief: brief);
    final style = OreumType.micro.copyWith(color: k.fgMuted);
    final space =
        margin ??
        switch (variant) {
          WxCreditVariant.caption => const EdgeInsets.only(top: 6),
          WxCreditVariant.footer => const EdgeInsets.only(top: 12),
          _ => EdgeInsets.zero,
        };
    if (lines == null) {
      if (reserve && variant != WxCreditVariant.inline) {
        return Padding(
          padding: space,
          child: SizedBox(height: 12 * 1.4, width: double.infinity),
        );
      }
      return const SizedBox.shrink();
    }
    final suffix = note == null ? '' : ' · $note';
    if (variant == WxCreditVariant.inline) {
      return Text(' · ${lines.join(' / ')}$suffix', style: style);
    }
    final textLines = [...lines];
    textLines[textLines.length - 1] = '${textLines.last}$suffix';
    Widget body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [for (final l in textLines) Text(l, style: style)],
    );
    switch (variant) {
      case WxCreditVariant.footer:
        body = Container(
          width: double.infinity,
          padding: const EdgeInsets.only(top: 8),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: k.line)),
          ),
          child: body,
        );
      case WxCreditVariant.overlay:
        body = IgnorePointer(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: k.surface.withValues(alpha: .9),
              borderRadius: BorderRadius.circular(6),
            ),
            child: body,
          ),
        );
      case WxCreditVariant.caption:
      case WxCreditVariant.inline:
        break;
    }
    return Padding(padding: space, child: body);
  }
}

/// The map-chip variant positioned like the web (bottom 36 · left 8,
/// max width 100% − 72). Put it in the map's Stack.
class WxCreditOverlay extends StatelessWidget {
  const WxCreditOverlay({super.key, required this.spec, this.brief = false});
  final WxCreditSpec? spec;
  final bool brief;
  @override
  Widget build(BuildContext context) => Positioned(
    left: 8,
    bottom: 36,
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: (MediaQuery.sizeOf(context).width - 72).clamp(80, 900),
      ),
      child: WxCredit(
        spec: spec,
        brief: brief,
        variant: WxCreditVariant.overlay,
      ),
    ),
  );
}
