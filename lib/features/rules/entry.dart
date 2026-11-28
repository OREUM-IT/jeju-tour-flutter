/// Feature entry — 규제 확인 · 에코투어리즘 · 에코 스탬프 (built as WP8).
///
/// Fixed signatures (keep them):
///
/// ```dart
/// const RulesEntry({Key? key, required RulesQuery query});
///     // '/rules?tab=plan|report|eco|cards&scope=&place=&oreum=&zone=&card=#eco-stamps'
///     // (web ?rules=<tab>&…). ‹ = AppIntents.goHome(). Keep the address in
///     // sync with GoRouter.of(context).replace(AppPaths.rulesFor(q)).
/// List<String> placeRuleLinks(String placeId);
///     // Rule card ids linked to a place id (a miss is empty — see below).
/// const PlaceRulesEntry({Key? key, required String placeId});
/// PlaceRulesEntry.place({Key? key, required CoursePlace place});
///     // The 규제 block inside the place sheet. The place sheet uses
///     // .place (the web's place-links.ts is pure over name/lat/lon/cat).
/// ```
///
/// WP8 additions (optional for WP4):
/// - `placeRuleLinksFor(name:, lat:, lon:, cat:)` — the full links (note,
///   action, in-app RulesQuery) for a place the caller already holds.
/// - `PlaceRulesEntry.place(...)` — the block for such a place.
/// - `rememberPlacesForRules(places)` — feeds [placeRuleLinks] when the
///   caller has the catalogue (the id-only API needs name and coordinates).
/// - `bindRulesCatalogue(ref)` — lets [placeRuleLinks] read the app's place
///   catalogue (course places + saved hub places) synchronously. RulesEntry
///   and PlaceRulesEntry bind it when they first build; WP4 may call it once
///   (e.g. when the place sheet opens) so the id-only API works before either
///   is mounted.
///
/// [placeRuleLinks] answers from that catalogue snapshot. An id it cannot
/// find (catalogue not bound or not loaded yet, unknown id) is a MISS — the
/// result is empty, which does not mean "no regulation". On the web the
/// links always come from the place's name, lat/lon and cat
/// (place-links.ts:72-81), so `placeRuleLinksFor` / `PlaceRulesEntry.place`
/// are the faithful calls when the caller holds the place.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/menus.dart';
import '../../data/places_repository.dart';
import '../../data/providers.dart';
import '../../models/course_place.dart';
import '../../stores/hub_places_store.dart';
import 'engine/place_links.dart';
import 'ui/place_rules_view.dart';
import 'ui/rules_page.dart';

export 'engine/place_links.dart' show PlaceRuleLink, placeRuleLinksFor;

class RulesEntry extends ConsumerWidget {
  const RulesEntry({super.key, required this.query});
  final RulesQuery query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    bindRulesCatalogue(ref);
    return RulesScreen(query: query);
  }
}

/// The catalogue [placeRuleLinks] reads (set by [bindRulesCatalogue]).
PlacesRepository? _repo;
HubPlacesStore? _hub;

/// Points [placeRuleLinks] at the app's place catalogue — the course places
/// (/course/places, loaded here when not fresh) and the saved hub places.
/// Cheap to call again; the latest container wins.
void bindRulesCatalogue(WidgetRef ref) {
  final repo = ref.read(placesRepositoryProvider);
  final hub = ref.read(hubPlacesStoreProvider);
  if (!identical(repo, _repo)) {
    _repo = repo;
    if (!repo.store.isFresh) repo.load();
  }
  _hub = hub;
}

/// id → place index over the bound catalogue (rebuilt when the list changes).
List<CoursePlace>? _indexedCourse;
List<CoursePlace>? _indexedHub;
Map<String, CoursePlace> _index = const {};

CoursePlace? _catalogued(String id) {
  final course = _repo?.store.data?.places;
  final hub = _hub?.value;
  if (!identical(course, _indexedCourse) || !identical(hub, _indexedHub)) {
    _indexedCourse = course;
    _indexedHub = hub;
    _index = {
      for (final p in course ?? const <CoursePlace>[]) p.id: p,
      for (final p in hub ?? const <CoursePlace>[]) p.id: p,
    };
  }
  return _index[id];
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

/// Rule card ids linked to a place, from its name, lat/lon and cat as on the
/// web. The place is looked up in the remembered places, then in the bound
/// catalogue snapshot ([bindRulesCatalogue]); an id found in neither is a
/// miss (empty), not "no regulation".
List<String> placeRuleLinks(String placeId) {
  var p = _knownPlaces[placeId];
  if (p == null) {
    final c = _catalogued(placeId);
    if (c == null) return const [];
    rememberPlacesForRules([c]);
    p = _knownPlaces[placeId]!;
  }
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
    bindRulesCatalogue(ref);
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
    final known = _catalogued(id);
    if (known != null) {
      setState(() => _place = known);
      return;
    }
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
