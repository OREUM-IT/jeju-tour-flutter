import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import '../../models/json.dart';
import '../../models/transport.dart' show transportDate;

/// 우도 도항선 published timetable (src/shared/udo-ferry.ts +
/// udo-ferry-data.json, bundled as assets/data/udo-ferry-data.json).
class UdoFerryData {
  const UdoFerryData(this.raw);
  final JsonMap raw;

  static const assetPath = 'assets/data/udo-ferry-data.json';
  static UdoFerryData? _cached;

  /// Loads (once) the bundled timetable.
  static Future<UdoFerryData> load({AssetBundle? bundle}) async =>
      _cached ??= UdoFerryData(
        asMap(jsonDecode(await (bundle ?? rootBundle).loadString(assetPath))),
      );

  String get source => asString(raw['source']);
  String get sourceUrl => asString(raw['sourceUrl']);
  String get verifiedOn => asString(raw['verifiedOn']);
  String? get publishedOn => asStringOrNull(raw['publishedOn']);
  String get kind => asString(raw['kind']);
  String get notice => asString(raw['notice']);
  List<({String name, String phone})> get contacts => [
    for (final c in asMaps(raw['contacts']))
      (name: asString(c['name']), phone: asString(c['phone'])),
  ];
  List<JsonMap> get seasons => asMaps(raw['seasons']);
}

/// udoTimetable(date) result.
class UdoTimetable {
  const UdoTimetable({
    required this.date,
    required this.data,
    required this.season,
    required this.seongsan,
    required this.udo,
  });
  final String date;
  final UdoFerryData data;

  /// Season label (i18n key), e.g. '1·2·11·12월'.
  final String season;

  /// Departures from 성산항.
  final List<String> seongsan;

  /// Departures from 우도.
  final List<String> udo;

  bool get live => false;

  /// Always 'unconfirmed' — the published table is not a same-day operation.
  String get operatingStatus => 'unconfirmed';
  String get ports => '우도 하우목동항·천진항 (당일 매표소 확인)';
}

/// Geographic gate: a mainland cafe with '우도' in its name is not an island visit.
bool isUdoPlace(double lat, double lon) =>
    lat >= 33.488 && lat <= 33.528 && lon >= 126.938 && lon <= 126.979;

/// Catalogue ferry attractions are anchored at Seongsan, not on the island.
bool needsUdoFerry(double lat, double lon, [String? name]) =>
    isUdoPlace(lat, lon) ||
    (lat >= 33.468 &&
        lat <= 33.478 &&
        lon >= 126.928 &&
        lon <= 126.94 &&
        const ['우도(성산항 도항선)', '우도도항선선착장'].contains(name ?? ''));

UdoTimetable? udoTimetable(UdoFerryData data, String date) {
  if (!transportDate(date)) return null;
  final month = int.parse(date.substring(5, 7));
  JsonMap? season;
  for (final s in data.seasons) {
    if (asList(s['months']).contains(month)) {
      season = s;
      break;
    }
  }
  if (season == null) return null;
  return UdoTimetable(
    date: date,
    data: data,
    season: asString(season['label']),
    seongsan: asStrings(season['seongsan']),
    udo: asStrings(season['udo']),
  );
}

/// 'late' | 'tight' | null — leaving the island at [leave] (minutes) vs the
/// last boat from 우도.
String? udoReturnWarning(UdoFerryData data, String date, num leave) {
  final table = udoTimetable(data, date);
  if (table == null || !leave.isFinite || table.udo.isEmpty) return null;
  final p = table.udo.last.split(':').map(int.parse).toList();
  final last = p[0] * 60 + p[1];
  return leave >= last
      ? 'late'
      : leave >= last - 30
      ? 'tight'
      : null;
}
