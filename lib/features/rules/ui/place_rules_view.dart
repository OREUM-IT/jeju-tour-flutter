/// 장소 시트의 「이 장소의 규제」 (client/features/rules/PlaceRules.tsx) —
/// cards linked to this place, with in-app links to 방문 전 체크 (preselected)
/// or the card. Draws nothing when there are no links.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/intents.dart';
import '../../../app/menus.dart';
import '../../../i18n/i18n.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../engine/place_links.dart';
import 'parts.dart';

class PlaceRulesBlock extends ConsumerWidget {
  const PlaceRulesBlock({super.key, required this.links, this.onOpen});
  final List<PlaceRuleLink> links;

  /// Navigation override (tests); default closes sheets and opens 규제 확인.
  final ValueChanged<RulesQuery>? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (links.isEmpty) return const SizedBox.shrink();
    final k = context.tokens;
    void open(RulesQuery q) {
      if (onOpen != null) return onOpen!(q);
      // The web link replaces the page; close the place sheet first.
      Navigator.of(
        context,
        rootNavigator: true,
      ).popUntil((r) => r is! PopupRoute);
      ref.read(appIntentsProvider).openRules(q);
    }

    return Semantics(
      container: true,
      label: context.t('이 장소의 규제'),
      child: Container(
        key: const ValueKey('place-rules'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: k.fill,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.t('이 장소의 규제'),
              style: OreumType.label
                  .weight(FontWeight.w700)
                  .copyWith(color: k.fg),
            ),
            for (final link in links)
              Padding(
                key: ValueKey('place-rule-${link.cardId}'),
                padding: const EdgeInsets.only(top: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.t(link.note),
                      style: OreumType.caption.copyWith(color: k.fgMuted),
                    ),
                    const SizedBox(height: 2),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: link.title,
                            locale: const Locale('ko', 'KR'),
                          ),
                          if (originalTranslation(context, link.title)
                              case final tr when tr.isNotEmpty)
                            TextSpan(text: ' ($tr)'),
                        ],
                      ),
                      style: OreumType.micro.copyWith(color: k.fgSubtle),
                    ),
                    const SizedBox(height: 4),
                    TextLinkButton(
                      minHeight: 36,
                      onTap: () => open(link.query),
                      trailingIcon: 'chevron-right',
                      child: Text(context.t(link.action)),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Text(
              context.t(
                '이름이나 위치로 이어진 규제만 보여요. 다른 규제가 없다는 뜻이 아니에요. 카드는 검수 전이에요.',
              ),
              style: OreumType.micro.copyWith(color: k.fgSubtle),
            ),
          ],
        ),
      ),
    );
  }
}
