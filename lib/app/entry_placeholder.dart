import 'package:flutter/material.dart';

import '../i18n/i18n.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import '../ui/feedback.dart';
import '../ui/page_scroll.dart';

/// What an entry-slot stub draws until its work package lands: the screen
/// title and a short "준비 중" card, inside the page frame (so the shell
/// footer still ends the scroll). Work packages never edit this file.
class EntryPlaceholder extends StatelessWidget {
  const EntryPlaceholder({
    super.key,
    required this.title,
    this.package,
    this.icon = 'sparkles',
    this.children = const [],
    this.embedded = false,
  });

  /// Korean key of the screen title (drawn through t()).
  final String title;

  /// 'WP1' … for developers (debug builds only).
  final String? package;
  final String icon;

  /// Extra content below the card (links to the old screens, …).
  final List<Widget> children;

  /// Inside another page (tab, sheet): no page scroll of its own.
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          context.t(title),
          style: OreumType.title.weight(FontWeight.w800).copyWith(color: k.fg),
        ),
        const SizedBox(height: 16),
        EmptyState(
          icon: icon,
          title: context.t('준비 중'),
          desc: package == null || !_debug ? null : '$package entry stub',
        ),
        ...children,
      ],
    );
    if (embedded) return body;
    return PageScroll(children: [body]);
  }

  static bool get _debug {
    var on = false;
    assert(on = true);
    return on;
  }
}
