import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/bike/bike_hub.dart';
import 'package:jeju_tour_flutter/features/challenge/cert_hub.dart';
import 'package:jeju_tour_flutter/features/challenge/checkin.dart';
import 'package:jeju_tour_flutter/features/route/route_page.dart';
import 'package:jeju_tour_flutter/ui/map/oreum_map.dart' show jejuCenter;

import '../../app/app_harness.dart';

/// The WP6 entries inside the real app shell (router, HikeHub panes).
void main() {
  setUp(() {
    debugMapBuilder =
        ({
          required controller,
          required layers,
          required semanticLabel,
          onTap,
          onLongPress,
          initialCenter = jejuCenter,
          initialZoom = 10,
        }) => const SizedBox.expand();
  });
  tearDown(() => debugMapBuilder = null);

  for (final width in [360.0, 1280.0]) {
    for (final (location, type) in [
      ('/theme/hike/cert', CertHub),
      ('/theme/hike/route', RoutePlannerPage),
      ('/theme/bike?from=theme', BikeHub),
    ]) {
      testWidgets('$location at $width', (tester) async {
        await pumpApp(tester, width: width, location: location);
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
        expect(find.byType(type), findsOneWidget);
        expect(tester.takeException(), isNull);
        await unpumpApp(tester);
      });
    }
  }
}
