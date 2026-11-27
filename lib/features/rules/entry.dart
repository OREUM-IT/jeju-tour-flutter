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
///
/// WP8 additions (optional for WP4):
/// - `placeRuleLinksFor(name:, lat:, lon:, cat:)` — the full links (note,
///   action, in-app RulesQuery) for a place the caller already holds.
/// - `PlaceRulesEntry.place(...)` — the block for such a place.
/// - `rememberPlacesForRules(places)` — feeds [placeRuleLinks] when the
///   caller has the catalogue (the id-only API needs name and coordinates).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/menus.dart';
import '../../data/providers.dart';
import '../../models/course_place.dart';
import 'engine/place_links.dart';
import 'ui/place_rules_view.dart';
import 'ui/rules_page.dart';

export 'engine/place_links.dart' show PlaceRuleLink, placeRuleLinksFor;

class RulesEntry extends StatelessWidget {
  const RulesEntry({super.key, required this.query});
  final RulesQuery query;

  @override
  Widget build(BuildContext context) => RulesScreen(query: query);
}

/// Places seen by the rules block (id → name, coordinates, category).
final Map<String, ({String name, double lat, double lon, String cat})>
_knownPlaces = {};

/// Lets [placeRuleLinks] resolve ids (call with the catalogue you hold).
void rememberPlacesForRules(Iterable<CoursePlace> places) {
  for (final p in places) {
    _knownPlaces[p.id] = (
      name: p.name,
      lat: p.lat,
      lon: p.lon,
      cat: p.cat.name,
    );
  }
}

/// Rule card ids linked to a place — empty when the place is not known yet
/// (no link does not mean no regulation).
List<String> placeRuleLinks(String placeId) {
  final p = _knownPlaces[placeId];
  if (p == null) return const [];
  return [
    for (final l in placeRuleLinksFor(
      name: p.name,
      lat: p.lat,
      lon: p.lon,
      cat: p.cat,
    ))
      l.cardId,
  ];
}

class PlaceRulesEntry extends ConsumerStatefulWidget {
  const PlaceRulesEntry({super.key, required this.placeId}) : place = null;

  /// The block for a place the caller already holds.
  PlaceRulesEntry.place({super.key, required CoursePlace this.place})
    : placeId = place.id;

  final String placeId;
  final CoursePlace? place;

  @override
  ConsumerState<PlaceRulesEntry> createState() => _PlaceRulesEntryState();
}

class _PlaceRulesEntryState extends ConsumerState<PlaceRulesEntry> {
  CoursePlace? _place;

  @override
  void initState() {
    super.initState();
    _place = widget.place;
    if (_place != null) {
      rememberPlacesForRules([_place!]);
    } else {
      _lookup();
    }
  }

  @override
  void didUpdateWidget(PlaceRulesEntry old) {
    super.didUpdateWidget(old);
    if (old.placeId != widget.placeId || old.place != widget.place) {
      _place = widget.place;
      if (_place == null) _lookup();
    }
  }

  CoursePlace? _find(Iterable<CoursePlace> list) {
    for (final p in list) {
      if (p.id == widget.placeId) return p;
    }
    return null;
  }

  Future<void> _lookup() async {
    final id = widget.placeId;
    final hub = _find(ref.read(hubPlacesStoreProvider).value);
    if (hub != null) {
      rememberPlacesForRules([hub]);
      setState(() => _place = hub);
      return;
    }
    try {
      final all = await ref.read(placesRepositoryProvider).get();
      if (!mounted || id != widget.placeId) return;
      rememberPlacesForRules(all.places);
      setState(() => _place = _find(all.places));
    } catch (_) {
      // No catalogue — draw nothing (no link ≠ no regulation).
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _place;
    if (p == null) return const SizedBox.shrink();
    return PlaceRulesBlock(
      links: placeRuleLinksFor(
        name: p.name,
        lat: p.lat,
        lon: p.lon,
        cat: p.cat.name,
      ),
    );
  }
}
