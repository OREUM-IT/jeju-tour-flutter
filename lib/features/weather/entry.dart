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
/// WeatherLiveEntry is the port of client/features/weather/WeatherLivePage.tsx
/// (weather_live_page.dart); HomeWeatherBoardEntry is the 「오늘 제주 날씨」
/// section of TravelInfoPage.tsx with HomeObservationMap.tsx
/// (home_weather_board.dart).
library;

import 'package:flutter/material.dart';

import 'home_weather_board.dart';
import 'weather_live_page.dart';

class WeatherLiveEntry extends StatelessWidget {
  const WeatherLiveEntry({super.key});

  @override
  Widget build(BuildContext context) => const WeatherLivePage();
}

class HomeWeatherBoardEntry extends StatelessWidget {
  const HomeWeatherBoardEntry({super.key});

  @override
  Widget build(BuildContext context) => const HomeWeatherBoard();
}
