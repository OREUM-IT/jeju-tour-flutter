/// ENTRY SLOT — WP4 (장소 시트 · 우도 도항선 · 버스 시간표). Owned by WP4:
/// replace this file only.
///
/// Fixed signatures (keep them):
///
/// ```dart
/// Future<void> openPlaceSheet(BuildContext context, String placeId, [PlaceSheetContext? ctx]);
///     // Called by AppIntents.openPlaceSheet.
/// const UdoFerryCardEntry({Key? key, required String date, bool? driving});
///     // 우도 도항선 card ('YYYY-MM-DD' KST), used by WP3.
/// const BusTimetableEntry({Key? key, String? stopId, String? routeNo});
///     // 버스 시간표, used by WP3/WP5.
/// ```
///
/// WP4 additions (optional, backwards compatible): UdoFerryCardEntry
/// `chooseDate`; BusTimetableEntry `dest` (route sub-title, picks the
/// direction) and `at` (fixed date + minutes, may pass midnight; null =
/// now, counted on the server clock). [stopId] is the stop NAME the
/// timetable columns are matched with (GET /api/bus/timetable?stop=).
library;

import 'package:flutter/material.dart';

import '../../app/menus.dart';
import 'bus_timetable.dart';
import 'ferry.dart';
import 'place_sheet.dart';

export 'bus_timetable.dart' show BusTimetable;
export 'ferry.dart' show IslandFerryCard, UdoFerryCard;
export 'nearby_bus.dart' show NearbyBus;

Future<void> openPlaceSheet(
  BuildContext context,
  String placeId, [
  PlaceSheetContext? ctx,
]) => showPlaceSheet(context, placeId, sheetContext: ctx);

class UdoFerryCardEntry extends StatelessWidget {
  const UdoFerryCardEntry({
    super.key,
    required this.date,
    this.driving,
    this.chooseDate = false,
  });
  final String date;

  /// Rental car — the published timetable does not depend on it (the web
  /// card notes vehicle carriage in the day advice); kept for the signature.
  final bool? driving;
  final bool chooseDate;

  @override
  Widget build(BuildContext context) =>
      UdoFerryCard(date: date, chooseDate: chooseDate);
}

class BusTimetableEntry extends StatelessWidget {
  const BusTimetableEntry({
    super.key,
    this.stopId,
    this.routeNo,
    this.dest,
    this.at,
  });
  final String? stopId;
  final String? routeNo;
  final String? dest;
  final ({String date, int min})? at;

  @override
  Widget build(BuildContext context) {
    final no = routeNo;
    if (no == null || no.trim().isEmpty) return const SizedBox.shrink();
    return BusTimetable(no: no.trim(), stop: stopId, dest: dest, at: at);
  }
}
