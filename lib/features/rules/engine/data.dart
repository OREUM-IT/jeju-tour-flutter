/// 규제 카드 · 우도 수집 대상 목록 · 에코투어리즘 테마와 뱃지 정의 — the copy of
/// OREUM-IT/jeju-overtoutism bundled by the web (client/features/rules/data.ts
/// and types.ts).
///
/// Provenance: `assets/rules/regulation-data.json` is byte-for-byte the web's
/// `client/features/rules/regulation-data.json` at web HEAD 4d989c9, itself
/// synced from OREUM-IT/jeju-overtoutism commit
/// 736e8a5db1756aaccb0b09b9c64f5bcfab0107dd (committed 2026-11-23). The same
/// text is embedded in `data/regulation_data.g.dart`, which the app reads
/// (no pubspec asset entry is needed; test/features/rules/stamps_test.dart
/// checks the two copies are identical).
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../data/regulation_data.g.dart';
import 'json.dart';

const udoVehicleCardId = 'udo-vehicle-restriction-2026-715';
const conservationCardId = 'jeju-absolute-conservation-area';
const relativeConservationCardId = 'jeju-relative-conservation-area';

/// One regulation card (types.ts RegulationCard). The typed getters cover
/// what the engines read; [raw] keeps every block for the generic CardDetail
/// renderer.
@immutable
class RCard {
  const RCard(this.raw);
  final Json raw;

  String get cardId => js(raw['card_id']) ?? '';
  String get title => js(raw['title']) ?? '';
  String get evidenceGrade => js(raw['evidence_grade']) ?? '';
  String? get extractedAt => js(raw['extracted_at']);
  List<String> get placeTypes => jsl(raw['place_types']);
  Json get source => jm(raw['source']) ?? const {};
  List<Json> get additionalSources => jml(raw['additional_sources']);
  Json? get legalBasis => jm(raw['legal_basis']);
  String? get obligationType => js(raw['obligation_type']);
  String? get targetActivity => js(raw['target_activity']);
  Json? get targetArea => jm(raw['target_area']);
  Json? get validity => jm(raw['validity']);
  String? get validFrom => js(validity?['valid_from']);
  String? get validUntil => js(validity?['valid_until']);
  String? get enforcementStatus => js(raw['enforcement_status']);
  String? get statusNote => js(raw['status_note']);
  List<Json> get instances => jml(raw['instances']);
  Json? get exceptions => jm(raw['exceptions']);
  List<Json> get figures => jml(raw['figures']);
  Json? get noShowRules => jm(raw['no_show_rules']);
  Json? get repeal => jm(raw['repeal']);
  Json? get currentLaw => jm(raw['current_law']);
  List<Json> get restricted => jml(raw['restricted']);
  Json? get permittedEntry => jm(raw['permitted_entry']);
  Json? get permitExceptions => jm(raw['permit_exceptions']);
  Json? get permitProcedure => jm(raw['permit_procedure']);
  Json? get grandfathering => jm(raw['grandfathering']);
  List<Json> get penalties => jml(raw['penalties']);
  List<String> get openQuestions => jsl(raw['open_questions']);

  /// `{...card, ...over}` — a shallow copy with replaced blocks.
  RCard copyWith(Json over) => RCard({...raw, ...over});

  @override
  bool operator ==(Object other) => other is RCard && identical(other.raw, raw);

  @override
  int get hashCode => identityHashCode(raw);
}

/// The parsed snapshot (data.ts).
class RulesData {
  RulesData(this.json)
    : provenance = jm(json['source']) ?? const {},
      cards = [for (final c in jml(json['cards'])) RCard(c)],
      sources = jml(json['sources']),
      eco = jm(json['eco']),
      jejuSources = jml(json['jeju_sources']),
      placeTypes = jml(jm(json['place_types'])?['types']),
      coverage = jm(json['coverage']);

  final Json json;

  /// {repo, commit, committed, files}.
  final Json provenance;
  final List<RCard> cards;

  /// Udo collection list (data/udo-regulation-sources.csv), 41 rows.
  final List<Json> sources;

  /// Eco theme + badges (data/eco), or null.
  final Json? eco;

  /// Jeju-wide collection list (49 rows; ids never overlap [sources]).
  final List<Json> jejuSources;
  final List<Json> placeTypes;
  final Json? coverage;

  String get repo => js(provenance['repo']) ?? '';
  String? get commit => js(provenance['commit']);
  String? get committed => js(provenance['committed']);

  /// Seven-character commit for footers ('—' when missing).
  String get shortCommit {
    final c = commit;
    return c == null ? '—' : (c.length > 7 ? c.substring(0, 7) : c);
  }

  RCard? getCard(String id) {
    for (final c in cards) {
      if (c.cardId == id) return c;
    }
    return null;
  }

  RCard requireCard(String id) {
    final c = getCard(id);
    if (c == null) throw StateError('규제 카드가 없습니다: $id');
    return c;
  }

  Json? getSource(String id) {
    for (final s in sources) {
      if (s['id'] == id) return s;
    }
    return null;
  }

  Json? getPlaceType(String id) {
    for (final t in placeTypes) {
      if (t['id'] == id) return t;
    }
    return null;
  }

  /// dataAsOf — latest card extraction date and latest source retrieval date.
  ({String? cardExtractedAt, String? sourceRetrievedAt}) dataAsOf() {
    String? latest(Iterable<String?> values) {
      final v = values.whereType<String>().where((s) => s.isNotEmpty).toList()
        ..sort();
      return v.isEmpty ? null : v.last;
    }

    return (
      cardExtractedAt: latest(cards.map((c) => c.extractedAt)),
      sourceRetrievedAt: latest([
        for (final c in cards) ...[
          js(c.source['retrieved_at']),
          for (final s in c.additionalSources) js(s['retrieved_at']),
        ],
      ]),
    );
  }

  static RulesData? _instance;

  /// The snapshot (parsed from the embedded copy on first use when [load]
  /// has not run — tests and pure engines).
  static RulesData get instance =>
      _instance ??= RulesData(jsonDecode(regulationDataJson) as Json);

  static bool get isLoaded => _instance != null;

  /// Parses the snapshot on the next event (the spinner frame paints first).
  ///
  /// The embedded copy is decoded on the main isolate (~260 KB, a few ms —
  /// the web also evaluates it on its main thread). `compute()` and
  /// `rootBundle.loadString` (which itself uses `compute` above 50 KB) are
  /// avoided on purpose: they never complete under the fake clock of widget
  /// tests, so the shell's pumpAndSettle tests would hang on this route.
  static Future<RulesData> load() async {
    final have = _instance;
    if (have != null) return have;
    await Future<void>(() {});
    return instance;
  }

  /// Tests: replace the snapshot.
  @visibleForTesting
  static set debugInstance(RulesData? d) => _instance = d;
}

/// Shortcut for the engines.
RulesData get rulesData => RulesData.instance;
