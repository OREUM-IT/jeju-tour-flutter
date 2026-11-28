import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/home/entry.dart';
import 'package:jeju_tour_flutter/features/home/home_page.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

void main() {
  for (final width in [360.0, 768.0, 1280.0]) {
    testWidgets('home renders the web sections in order at $width px', (
      tester,
    ) async {
      await pumpWp1(tester, width: width);
      expect(find.byType(HomeEntry), findsOneWidget);
      expectClean(tester);
      final order = ['제주 여행 코스 만들기', '테마로 찾기', '제주 여행정보', '지금 인기 관광지', '추천 코스'];
      final ys = [for (final s in order) topOf(tester, s)];
      for (var i = 1; i < ys.length; i++) {
        expect(ys[i], greaterThan(ys[i - 1]), reason: order[i]);
      }
      // Popular top 3 from the captured fixture.
      final names = ['성산일출봉', '함덕해수욕장', '협재해수욕장'];
      for (final n in names) {
        expect(find.text(n), findsWidgets, reason: n);
      }
      expect(find.text('한라산 완봉 2박 3일'), findsOneWidget);
      expect(find.text('동부 해안 하루'), findsOneWidget);
      await unpumpWp1(tester);
    });
  }

  testWidgets('a zone chip refilters the popular list and shows counts', (
    tester,
  ) async {
    await pumpWp1(tester, width: 1280, height: 2600);
    // Zone chips carry the popRank counts.
    expect(find.text('100'), findsWidgets);
    expect(find.text('12'), findsWidgets);
    expect(find.text('아쿠아플라넷 제주'), findsWidgets);
    expect(find.text('협재해수욕장'), findsWidgets);
    await tester.tap(find.text('성산·우도').first);
    await tester.pump();
    // 협재 (한림·애월) is gone from the list; 성산 zone keeps its ranks.
    final popularRows = find.byWidgetPredicate(
      (w) => w.runtimeType.toString() == '_PopularRow',
    );
    expect(popularRows, findsNWidgets(10));
    expect(
      find.descendant(of: popularRows, matching: find.text('협재해수욕장')),
      findsNothing,
    );
    expect(
      find.descendant(of: popularRows, matching: find.text('성산일출봉')),
      findsOneWidget,
    );
    expectClean(tester);
    await unpumpWp1(tester);
  });

  testWidgets('「+」 adds to oreum-course-draft with the toast', (tester) async {
    final prefs = await pumpWp1(tester, width: 1280, height: 2600);
    final add = find.bySemanticsLabel('성산일출봉 코스에 담기');
    expect(add, findsOneWidget);
    await tester.tap(add);
    await tester.pump();
    expect(find.text('코스에 담았어요: 성산일출봉'), findsOneWidget);
    final draft = jsonDecode(prefs.getString('oreum-course-draft')!) as Map;
    expect((draft['placeIds'] as List), hasLength(1));
    // The basket bar appears.
    expect(find.text('담은 장소 1곳'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    // Tap again removes it.
    await tester.tap(find.bySemanticsLabel('성산일출봉 코스에서 빼기'));
    await tester.pump();
    expect(find.text('코스에서 뺐어요: 성산일출봉'), findsOneWidget);
    final after = jsonDecode(prefs.getString('oreum-course-draft')!) as Map;
    expect((after['placeIds'] as List), isEmpty);
    await tester.pump(const Duration(seconds: 4));
    await unpumpWp1(tester);
  });

  testWidgets('a stay place toasts 숙소로 지정했어요', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    late String on, off;
    const stay = CoursePlace(
      id: 's1',
      name: '제주 호텔',
      lat: 33.5,
      lon: 126.5,
      cat: CourseCat.stay,
      zone: 'JC',
    );
    await tester.pumpWidget(
      themed(
        prefs: prefs,
        Builder(
          builder: (context) {
            on = toggleMessage(context, stay, true);
            off = toggleMessage(context, stay, false);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(on, '숙소로 지정했어요: 제주 호텔');
    expect(off, '코스에서 뺐어요: 제주 호텔');
  });

  for (final width in [360.0, 1280.0]) {
    for (final kind in ['exchange', 'duty', 'tour', 'weather']) {
      testWidgets('travel info $kind at $width px', (tester) async {
        await pumpWp1(
          tester,
          width: width,
          height: 1400,
          location: '/home/info/$kind',
        );
        expect(find.byType(TravelInfoEntry), findsOneWidget);
        expectClean(tester);
        switch (kind) {
          case 'exchange':
            expect(find.text('환율 정보'), findsWidgets);
            expect(find.text('기준일 2026-11-24'), findsOneWidget);
            // 100 USD by default for Korean.
            expect(find.text('₩134,660'), findsOneWidget);
            expect(find.text('환율 추세'), findsOneWidget);
            await tester.tap(find.text('은행 고시환율'));
            await settle(tester);
            expect(find.text('하나은행 고시환율'), findsOneWidget);
            await tester.tap(find.text('제주 환전소'));
            await tester.pump();
            expect(find.text('제주은행 제주공항 환전소'), findsOneWidget);
          case 'duty':
            expect(find.text('제주 면세점'), findsWidgets);
            expect(find.text('매장 더 보기'), findsOneWidget);
          case 'tour':
            expect(find.text('순환형코스'), findsOneWidget);
            expect(find.text('야간코스 (7월말~8월말 운영)'), findsOneWidget);
          case 'weather':
            expect(find.text('오늘 제주 날씨'), findsOneWidget);
        }
        expectClean(tester);
        await unpumpWp1(tester);
      });
    }
  }

  testWidgets('the display currency re-annotates won amounts app-wide', (
    tester,
  ) async {
    await pumpWp1(
      tester,
      width: 1280,
      height: 1600,
      location: '/home/info/exchange',
    );
    final i18n = I18nScope.of(tester.element(find.byType(TravelInfoEntry)));
    // Rates arrive through ensure(); the fixture has USD 1346.6.
    expect(i18n.t('12,000원'), '12,000원', reason: 'Korean + auto shows none');
    i18n.currency.setPref('USD');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await settle(tester);
    expect(i18n.t('12,000원'), startsWith('12,000원 (≈'));
    expect(i18n.t('12,000원'), contains(r'US$'));
    i18n.currency.setPref('off');
    expect(i18n.t('12,000원'), '12,000원');
    await unpumpWp1(tester);
  });
}
