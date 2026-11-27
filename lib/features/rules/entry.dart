/// ENTRY SLOT — WP8 (규제 확인 · 에코투어리즘 · 에코 스탬프). Owned by WP8:
/// replace this file only.
///
/// Fixed signatures (keep them):
///
/// ```dart
/// const RulesEntry({Key? key, required RulesQuery query});
///     // '/rules?tab=plan|report|eco|cards&scope=&place=&oreum=&zone=&card=#eco-stamps'
///     // (web ?rules=<tab>&…). ‹ = AppIntents.goHome(). Keep the address in
///     // sync with GoRouter.of(context).replace(AppPaths.rulesFor(q)).
/// List<String> placeRuleLinks(String placeId);
///     // Rule card ids linked to a place (assets/rules/place-links.json);
///     // empty until WP8 lands. Used by the WP4 place sheet.
/// const PlaceRulesEntry({Key? key, required String placeId});
///     // The 규제 block inside the place sheet; draws nothing until WP8 lands.
/// ```
library;

import 'package:flutter/material.dart';

import '../../app/entry_placeholder.dart';
import '../../app/menus.dart';

class RulesEntry extends StatelessWidget {
  const RulesEntry({super.key, required this.query});
  final RulesQuery query;

  @override
  Widget build(BuildContext context) =>
      const EntryPlaceholder(title: '규제 확인', package: 'WP8', icon: 'book');
}

List<String> placeRuleLinks(String placeId) => const [];

class PlaceRulesEntry extends StatelessWidget {
  const PlaceRulesEntry({super.key, required this.placeId});
  final String placeId;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
