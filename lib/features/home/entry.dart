/// ENTRY SLOT — WP1 (홈 · 여행정보). Owned by WP1: replace this file only.
///
/// Fixed signatures (the router builds these; keep them):
///
/// ```dart
/// const HomeEntry({Key? key});
///     // '/home'. The shell remounts it with ValueKey(homeTick) on the logo / 홈 tap.
/// const TravelInfoEntry({Key? key, required TravelInfoKind kind});
///     // '/home/info/:kind' (web ?info=weather|exchange|duty|tour). ‹ calls
///     // AppIntents.closeTravelInfo(); the weather kind embeds the WP7
///     // HomeWeatherBoardEntry.
/// ```
///
/// Navigation goes through `ref.read(appIntentsProvider)` (lib/app/intents.dart).
library;

import 'package:flutter/material.dart';

import '../../app/menus.dart';
import 'home_page.dart';
import 'travel_info_page.dart';

class HomeEntry extends StatelessWidget {
  const HomeEntry({super.key});

  @override
  Widget build(BuildContext context) => const HomePage();
}

class TravelInfoEntry extends StatelessWidget {
  const TravelInfoEntry({super.key, required this.kind});
  final TravelInfoKind kind;

  @override
  Widget build(BuildContext context) => TravelInfoPage(kind: kind);
}
