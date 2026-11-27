// CourseMap inside a page scroll: a mostly vertical one-finger drag pans the
// map in both axes (the page does not scroll), and a preset fit key fits to
// the places on mount (CourseMap.tsx fit effect runs on mount once ready).
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/explore/course_map.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';

import '../place/harness.dart';

CoursePlace place(String id, double lat, double lon) =>
    CoursePlace.tryParse(placeJson(id, lat: lat, lon: lon))!;

void main() {
  testWidgets('a diagonal drag pans the map in 2-D, not the page', (
    tester,
  ) async {
    setView(tester, 360, 800);
    final scroll = ScrollController();
    await pumpWithProviders(
      tester,
      api: FakeApi({}),
      child: ListView(
        controller: scroll,
        children: [
          const SizedBox(height: 100),
          CourseMap(
            places: [place('a', 33.45, 126.56)],
            selectedId: null,
            onSelect: (_) {},
            height: 360,
          ),
          const SizedBox(height: 1200),
        ],
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final mc = tester
        .widget<FlutterMap>(find.byType(FlutterMap))
        .mapController!;
    final before = mc.camera.center;
    final g = await tester.startGesture(const Offset(180, 280));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(-6, -12));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pump(const Duration(milliseconds: 300));
    final after = mc.camera.center;
    expect(scroll.offset, 0);
    expect(after.latitude, isNot(closeTo(before.latitude, 1e-6)));
    expect(after.longitude, isNot(closeTo(before.longitude, 1e-6)));
    await unpump(tester);
  });

  testWidgets('a preset fit key fits the results on mount', (tester) async {
    setView(tester, 360, 800);
    await pumpWithProviders(
      tester,
      api: FakeApi({}),
      child: CourseMap(
        places: [place('a', 33.50, 126.52), place('b', 33.51, 126.54)],
        selectedId: null,
        onSelect: (_) {},
        fitResultsKey: '|food||',
        height: 360,
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 100));
    final mc = tester
        .widget<FlutterMap>(find.byType(FlutterMap))
        .mapController!;
    expect(mc.camera.zoom, greaterThan(12));
    expect(mc.camera.center.latitude, closeTo(33.505, 0.01));
    await unpump(tester);
  });
}
