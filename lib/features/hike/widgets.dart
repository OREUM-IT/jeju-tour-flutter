/// Small shared pieces of the 한라산 screens (links, confirm, number text).
library;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../models/categories.dart' show BadgeTone;
import '../../ui/pressable.dart';

/// Opens an official external page (visithalla, booking sites, KMA …) in the
/// external browser — never inside the app (plan.json webLinkOnly).
/// Tests replace it to record the URL.
Future<void> Function(String url) hikeOpenUrl = _launch;

Future<void> _launch(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    // No browser — nothing else to do.
  }
}

/// JS `String(n)` for numbers in copy (3.0 → '3').
String js(Object? v) => jsString(v);

/// JS `toLocaleString()` for counts (en-US grouping).
String grouped(num n) => groupThousands(n);

/// 옅은 바탕 위 글자 링크 (font-semibold text-primary-strong underline).
class HikeLink extends StatelessWidget {
  const HikeLink(
    this.text, {
    super.key,
    required this.onTap,
    this.color,
    this.style,
    this.external = false,
  });
  final String text;
  final VoidCallback onTap;
  final Color? color;
  final TextStyle? style;

  /// Adds ' ↗'.
  final bool external;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final c = color ?? k.primaryStrong;
    final s = (style ?? OreumType.caption)
        .weight(FontWeight.w600)
        .copyWith(
          color: c,
          decoration: TextDecoration.underline,
          decorationColor: c,
        );
    return Pressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      semanticLabel: text,
      builder: (context, st) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(external ? '$text ↗' : text, style: s),
      ),
    );
  }
}

/// Builds an inline link [TextSpan] for running text; the recognizer it
/// attaches is owned (and disposed) by the enclosing [HikeLinkedText].
typedef HikeLinkSpan =
    TextSpan Function(
      String text,
      VoidCallback onTap, {
      required Color color,
      TextStyle? style,
    });

/// `Text.rich` with inline links (the web's <a>/<button> in running text).
/// It keeps one [TapGestureRecognizer] per link across rebuilds and disposes
/// them with the widget, as a TextSpan recognizer's owner must.
class HikeLinkedText extends StatefulWidget {
  const HikeLinkedText(this.builder, {super.key});
  final InlineSpan Function(BuildContext context, HikeLinkSpan link) builder;

  @override
  State<HikeLinkedText> createState() => _HikeLinkedTextState();
}

class _HikeLinkedTextState extends State<HikeLinkedText> {
  final _recognizers = <TapGestureRecognizer>[];

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var i = 0;
    TextSpan link(
      String text,
      VoidCallback onTap, {
      required Color color,
      TextStyle? style,
    }) {
      if (i == _recognizers.length) _recognizers.add(TapGestureRecognizer());
      final r = _recognizers[i++]..onTap = onTap;
      return TextSpan(
        text: text,
        style: (style ?? const TextStyle()).copyWith(
          color: color,
          fontWeight: FontWeight.w600,
          decoration: TextDecoration.underline,
          decorationColor: color,
        ),
        recognizer: r,
      );
    }

    return Text.rich(widget.builder(context, link));
  }
}

/// 바로가기 단추 — rounded-xl min-h-9 px-3 caption semibold (primary or
/// surface + ring), with ' ↗'.
class HikeLinkButton extends StatelessWidget {
  const HikeLinkButton(
    this.label, {
    super.key,
    required this.url,
    this.primary = true,
    this.dark = false,
    this.big = false,
    this.icon,
  });
  final String label;
  final String url;
  final bool primary;

  /// bg-ink (입산 QR).
  final bool dark;

  /// min-h-12 rounded-2xl label bold (입산 QR).
  final bool big;
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final bg = dark
        ? OreumTokens.ink
        : primary
        ? k.primary
        : k.surface;
    final fg = dark || primary ? Colors.white : k.fg;
    final r = BorderRadius.circular(big ? 16 : 12);
    return Pressable(
      onTap: () => hikeOpenUrl(url),
      borderRadius: r,
      semanticLabel: label,
      builder: (context, s) => Container(
        constraints: BoxConstraints(minHeight: big ? 48 : 36),
        padding: EdgeInsets.symmetric(horizontal: big ? 16 : 12, vertical: 6),
        decoration: BoxDecoration(
          color: s.hovered && primary && !dark ? k.primaryStrong : bg,
          borderRadius: r,
          border: primary || dark ? null : Border.all(color: k.line),
        ),
        child: Row(
          mainAxisSize: big ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[icon!, const SizedBox(width: 8)],
            Flexible(
              child: Text(
                '$label ↗',
                textAlign: TextAlign.center,
                style: (big ? OreumType.label : OreumType.caption)
                    .weight(big ? FontWeight.w700 : FontWeight.w600)
                    .copyWith(color: fg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// window.confirm — 취소 / 확인.
Future<bool> hikeConfirm(BuildContext context, String message) async {
  final ok = await showDialog<bool>(
    context: context,
    useRootNavigator: true,
    builder: (ctx) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(ctx.t('취소')),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(ctx.t('확인')),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// window.alert.
Future<void> hikeAlert(BuildContext context, String message) =>
    showDialog<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(ctx.t('확인')),
          ),
        ],
      ),
    );

/// Badge (ui.tsx Badge) whose text wraps instead of overflowing narrow
/// cards (the kit's OreumBadge keeps one line).
class HikeBadge extends StatelessWidget {
  const HikeBadge(
    this.text, {
    super.key,
    this.tone = BadgeTone.slate,
    this.leading,
  });
  final String text;
  final BadgeTone tone;
  final Widget? leading;
  @override
  Widget build(BuildContext context) {
    final c = context.tokens.badge(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[
            IconTheme.merge(
              data: IconThemeData(color: c.fg),
              child: leading!,
            ),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              style: OreumType.micro
                  .weight(FontWeight.w500)
                  .copyWith(color: c.fg),
            ),
          ),
        ],
      ),
    );
  }
}
