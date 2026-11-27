/// ENTRY SLOT — WP9 (승차권 · 예약 보관함). Owned by WP9: replace this file only.
///
/// Fixed signature (keep it):
///
/// ```dart
/// const TicketsEntry({Key? key});
///     // The tickets section of 내 여행 (embedded by TripsEntry).
/// ```
///
/// The 내 여행 page embeds [TicketWallet] directly (it passes the trips and
/// the trip to open); this entry builds the same trip list itself.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/saved_products.dart';
import '../../auth/auth_providers.dart';
import '../trips/saved_plans_store.dart';
import '../trips/ticket_trips.dart';
import 'ticket_wallet.dart';

export 'ticket_wallet.dart' show TicketWallet;

class TicketsEntry extends ConsumerWidget {
  const TicketsEntry({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).state.userId;
    final trips = ticketTrips(
      ref.watch(savedPlansProvider).plans,
      ref.watch(savedProductsProvider).items,
      placeName: ticketPlaceNamer(ref),
    );
    return TicketWallet(key: ValueKey('tickets-$user'), trips: trips);
  }
}
