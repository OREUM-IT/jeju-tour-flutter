/// Trips a ticket can be linked to (SavedPage.tsx ticketTrips) and the
/// place-name lookup shared by 내 여행 and the community composer.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../models/course_draft.dart';
import '../../models/course_place.dart';
import '../../models/plan.dart';
import '../tickets/ticket_model.dart';

/// The course catalogue plus this device's imported Hub places, by id
/// (usePlaces). Null while loading; throws on failure.
final placesByIdProvider = FutureProvider<Map<String, CoursePlace>>((
  ref,
) async {
  final hub = ref.watch(hubPlacesStoreProvider).value;
  final base = await ref.watch(placesRepositoryProvider).get();
  return {
    for (final p in base.places) p.id: p,
    for (final p in hub)
      if (!base.places.any((b) => b.id == p.id)) p.id: p,
  };
});

/// id → name ('' when unknown or still loading).
String Function(String id) ticketPlaceNamer(WidgetRef ref) {
  final byId = ref.watch(placesByIdProvider).value ?? const {};
  return (id) => byId[id]?.name ?? '';
}

List<TicketTrip> ticketTrips(
  List<SavedPlan> plans,
  List<SavedProduct> products, {
  required String Function(String id) placeName,
}) => [
  for (final p in plans)
    TicketTrip(
      value: 'course:${p.id}',
      kind: 'course',
      id: p.id,
      name: p.name,
      date: p.draft.startDate ?? '',
      places: [
        for (final id in p.draft.placeIds)
          if (placeName(id).isNotEmpty) placeName(id),
      ],
    ),
  for (final p in products)
    TicketTrip(
      value: 'hike:${p.id}',
      kind: 'hike',
      id: '${p.id}',
      name: p.title,
      date: p.request.startDate,
      places: [
        for (final h in (p.summary['highlights'] as List? ?? const []))
          if (h is String) h,
      ],
    ),
];
