/// ENTRY SLOT — WP7 (실시간 기상 · 홈 제주 날씨). Owned by WP7: replace this
/// file only.
///
/// Fixed signatures (keep them):
///
/// ```dart
/// const WeatherLiveEntry({Key? key});
///     // The 한라산 › 실시간 기상 tab (built by HikeHubEntry, rebuilt per visit).
/// const HomeWeatherBoardEntry({Key? key});
///     // 홈 › 여행정보 › 제주 날씨 board (embedded by TravelInfoEntry, which
///     // draws the ‹ top bar; this widget must not scroll on its own).
/// ```
///
/// STUB: WeatherLiveEntry hosts the pre-port 실시간 기상
/// (lib/features/weather.dart).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/entry_placeholder.dart';
import '../../app/legacy.dart';
import '../weather.dart';

class WeatherLiveEntry extends ConsumerWidget {
  const WeatherLiveEntry({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      WeatherPage(api: ref.watch(legacyApiProvider));
}

class HomeWeatherBoardEntry extends StatelessWidget {
  const HomeWeatherBoardEntry({super.key});

  @override
  Widget build(BuildContext context) => const EntryPlaceholder(
    title: '제주 날씨',
    package: 'WP7',
    icon: 'sun',
    embedded: true,
  );
}
