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
library;

import 'package:flutter/material.dart';

import '../../app/entry_placeholder.dart';
import '../../app/menus.dart';
import '../../i18n/i18n.dart';
import '../../ui/modal.dart';

Future<void> openPlaceSheet(
  BuildContext context,
  String placeId, [
  PlaceSheetContext? ctx,
]) => showOreumModal<void>(
  context,
  title: context.t('장소 정보'),
  size: ModalSize.lg,
  builder: (_) => const EntryPlaceholder(
    title: '장소 정보',
    package: 'WP4',
    icon: 'map-pin',
    embedded: true,
  ),
);

class UdoFerryCardEntry extends StatelessWidget {
  const UdoFerryCardEntry({super.key, required this.date, this.driving});
  final String date;
  final bool? driving;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class BusTimetableEntry extends StatelessWidget {
  const BusTimetableEntry({super.key, this.stopId, this.routeNo});
  final String? stopId;
  final String? routeNo;

  @override
  Widget build(BuildContext context) => const EntryPlaceholder(
    title: '버스 시간표',
    package: 'WP4',
    icon: 'bus',
    embedded: true,
  );
}
