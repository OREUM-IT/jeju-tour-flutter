// The toast in the whole app: it lives in the root overlay, outside the
// shell's Scaffold, and still stays above the shell's bottom tabs when a
// large system text size makes them taller than the web's 96 px distance
// (lib/ui/toast.dart, lib/app/bottom_nav.dart). Both shells (the five menus;
// 내 계정 · 데이터 출처 · 규제 확인) have the tabs; from 1280 px neither has.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/bottom_nav.dart';
import 'package:jeju_tour_flutter/app/intents.dart';
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/app/shell_state.dart';
import 'package:jeju_tour_flutter/features/data/entry.dart';
import 'package:jeju_tour_flutter/features/trips/entry.dart';
import 'package:jeju_tour_flutter/ui/toast.dart';

import 'app_harness.dart';

final _pill = find.byWidgetPredicate(
  (w) => w is Container && w.constraints?.maxWidth == 448,
);

Future<Rect> _toast(
  WidgetTester tester,
  Finder from, {
  bool aboveBasket = false,
}) async {
  OreumToast.show(
    tester.element(from),
    '코스에 담았어요: 성산일출봉',
    aboveBasket: aboveBasket,
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  expect(_pill, findsOneWidget);
  return tester.getRect(_pill);
}

void main() {
  setUp(() {
    ShellState.resetForTest();
    ShellState.introSeen = true;
    ShellState.welcomeHandled = true;
  });

  testWidgets('with large system text the toast stays above the tabs of '
      'both shells', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(tester, location: '/saved');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 코스 만들기 on three lines of the test font: 117 px.
    var bar = tester.getRect(find.byType(AppBottomNav));
    expect(bar.bottom, 900);
    expect(bar.height, greaterThan(96), reason: 'above the web distance');
    var toast = await _toast(tester, find.byType(TripsEntry));
    expect(toast.bottom, bar.top - 16);
    toast = await _toast(tester, find.byType(TripsEntry), aboveBasket: true);
    expect(toast.bottom, bar.top - 16 - 64);

    // The other shell's page has tabs of its own.
    ProviderScope.containerOf(
      tester.element(find.byType(TripsEntry)),
    ).read(appIntentsProvider).go(AppView.data);
    // (데이터 출처 keeps a progress ring turning: no pumpAndSettle.)
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(tester.takeException(), isNull);
    expect(find.byType(DataEntry), findsOneWidget);
    expect(find.byType(AppBottomNav), findsOneWidget);
    bar = tester.getRect(find.byType(AppBottomNav));
    expect(bar.height, greaterThan(96));
    expect(tester.getRect(_pill).bottom, bar.top - 16 - 64);
    toast = await _toast(tester, find.byType(DataEntry));
    expect(toast.bottom, bar.top - 16);

    OreumToast.hide();
    await unpumpApp(tester);
  });

  testWidgets('at the default text size the toast is where the web has it: '
      '96 and 160 below 1280 px, 32 and 96 from there', (tester) async {
    for (final (width, plain, basket) in [
      (360.0, 96.0, 160.0),
      (1280.0, 32.0, 96.0),
    ]) {
      await pumpApp(tester, width: width, location: '/saved');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.byType(AppBottomNav),
        width < 1280 ? findsOneWidget : findsNothing,
      );
      var toast = await _toast(tester, find.byType(TripsEntry));
      expect(900 - toast.bottom, plain, reason: '$width');
      toast = await _toast(tester, find.byType(TripsEntry), aboveBasket: true);
      expect(900 - toast.bottom, basket, reason: '$width');
      OreumToast.hide();
      await unpumpApp(tester);
    }
  });
}
