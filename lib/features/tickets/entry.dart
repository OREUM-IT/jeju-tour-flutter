/// ENTRY SLOT — WP9 (승차권 · 예약 보관함). Owned by WP9: replace this file only.
///
/// Fixed signature (keep it):
///
/// ```dart
/// const TicketsEntry({Key? key});
///     // The tickets section of 내 여행 (embedded by TripsEntry).
/// ```
library;

import 'package:flutter/material.dart';

import '../../app/entry_placeholder.dart';

class TicketsEntry extends StatelessWidget {
  const TicketsEntry({super.key});

  @override
  Widget build(BuildContext context) => const EntryPlaceholder(
    title: '예약 내역',
    package: 'WP9',
    icon: 'ticket',
    embedded: true,
  );
}
