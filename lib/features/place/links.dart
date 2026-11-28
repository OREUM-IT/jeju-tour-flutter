/// Links of the place sheet: always the external browser / dialer (official
/// systems, maps and sources never open inside the app).
library;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/pressable.dart';

/// Opens [url] outside the app (http/https/tel only).
Future<void> openExternal(String url) async {
  final u = Uri.tryParse(url);
  if (u == null || !const {'http', 'https', 'tel'}.contains(u.scheme)) return;
  try {
    await launchUrl(u, mode: LaunchMode.externalApplication);
  } catch (_) {}
}

/// 'tel:' with only digits, + and -.
String telUrl(String phone) =>
    'tel:${phone.replaceAll(RegExp(r'[^\d+\-]'), '')}';

/// A text link (LINK / UI.textLink) — semibold primary, optional icons;
/// [newTab] adds the ' (새 창)' label for screen readers.
class SheetLink extends StatelessWidget {
  const SheetLink({
    super.key,
    required this.label,
    required this.url,
    this.leading,
    this.external = true,
    this.style,
    this.underline = false,
    this.newTabLabel,
    this.minHeight = 36,
  });
  final String label;
  final String url;
  final String? leading;

  /// Draws the ↗ external-link icon.
  final bool external;
  final TextStyle? style;
  final bool underline;

  /// '새 창' (translated) appended to the semantics label.
  final String? newTabLabel;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Pressable(
      onTap: () => openExternal(url),
      semanticLabel: newTabLabel == null ? label : '$label ($newTabLabel)',
      borderRadius: BorderRadius.circular(6),
      builder: (_, s) {
        final c = s.hovered ? k.primaryStrong : k.textPrimary;
        final st = (style ?? OreumType.label.weight(FontWeight.w600))
            .copyWith(
              color: c,
              decoration: underline ? TextDecoration.underline : null,
              decorationColor: c,
            );
        return ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading != null) ...[
                OreumIcon(leading!, size: 16, color: c),
                const SizedBox(width: 4),
              ],
              Flexible(child: Text(label, style: st)),
              if (external) ...[
                const SizedBox(width: 4),
                OreumIcon('external-link', size: 14, color: c),
              ],
            ],
          ),
        );
      },
    );
  }
}
