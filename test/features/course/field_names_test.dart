// 코스 짜기 — the text fields are named as the web names its inputs:
// Assistant.tsx `<input placeholder={t('예: 둘째 날은 바다 말고 오름으로')}
// aria-label={t('여행 비서에게 말하기')}>` (it was named only by its hint, which
// is gone once text is typed), DaySection.tsx `<SearchField placeholder=…
// aria-label=…>` with the same sentence twice (read once), HubDirectory.tsx
// `<input aria-label={t('공공자료 이름·주소 검색')} placeholder=…>`.
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/features/course/assistant_view.dart';
import 'package:jeju_tour_flutter/features/course/course_page.dart';
import 'package:jeju_tour_flutter/features/course/engine/road_queue.dart';

import 'harness.dart';

const _name = '여행 비서에게 말하기';
const _hint = '예: 둘째 날은 바다 말고 오름으로';

/// The text-field nodes of the assistant's input (the course page behind the
/// panel has fields of its own).
List<SemanticsData> _assistantFields(WidgetTester tester) => [
  for (final d in _textFields(tester))
    if (d.label.contains(_name) || d.label.contains(_hint)) d,
];

List<SemanticsData> _textFields(WidgetTester tester) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    if (node.getSemanticsData().flagsCollection.isTextField)
      node.getSemanticsData(),
];

void main() {
  setUp(() {
    resetCourseLastTab();
    resetAssistantHistory();
    RoadLegs.resetShared();
  });

  testWidgets('the input is one text field named 여행 비서에게 말하기, empty and '
      'after typing', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpCourse(
      tester,
      width: 360,
      tab: CourseTab.course,
      prefs: draftPrefs(ids: ['p1', 'p3']),
    );
    await tester.tap(find.text('✨ 여행 비서'));
    await settle(tester);
    // The sheet slides in; a node below the view is not in the traversal.
    await tester.pump(const Duration(seconds: 1));
    final input = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == _hint,
    );
    expect(input, findsOneWidget);

    expect(_assistantFields(tester).single.label, '$_name\n$_hint');

    await tester.enterText(input, '둘째 날은 오름으로');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final typed = _assistantFields(tester).single;
    expect(typed.label, _name);
    expect(typed.value, '둘째 날은 오름으로');
    // 보내기 is still a button of its own.
    expect(
      tester.semantics
          .simulatedAccessibilityTraversal()
          .where((n) => n.label.startsWith('보내기'))
          .single
          .getSemanticsData()
          .flagsCollection
          .isTextField,
      isFalse,
    );
    expect(tester.takeException(), isNull);
    handle.dispose();
    await unpump(tester);
  });

  testWidgets('장소 추가: the search field of the day is read once (its name is '
      'its placeholder) and keeps the name when filled', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpCourse(
      tester,
      width: 390,
      height: 1600,
      tab: CourseTab.itinerary,
      prefs: draftPrefs(ids: ['p1', 'p3']),
    );
    const name = '이 날에 넣을 장소 검색';
    expect(_textFields(tester).where((d) => d.label.contains(name)), isEmpty);
    final add = find.text('장소 추가').first;
    await tester.ensureVisible(add);
    await tester.pump();
    await tester.tap(add);
    await settle(tester);
    final input = find.widgetWithText(TextField, name);
    expect(input, findsOneWidget);
    expect(
      _textFields(tester).where((d) => d.label.contains(name)).single.label,
      name,
    );

    await tester.enterText(input, '성산');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final typed = _textFields(tester).where((d) => d.value == '성산').single;
    expect(typed.label, name);
    expect(tester.takeException(), isNull);
    handle.dispose();
    await unpump(tester);
  });

  testWidgets('추천: the public-data search fields are named by their '
      'aria-label, with the placeholder after it', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpCourse(
      tester,
      width: 390,
      height: 6000,
      tab: CourseTab.recommend,
      prefs: draftPrefs(ids: ['p1', 'p3']),
    );
    final more = find.text('숙소·시티투어·여행 안내');
    await tester.ensureVisible(more);
    await tester.pump();
    await tester.tap(more);
    await settle(tester);
    expect(_textFields(tester).map((d) => d.label), [
      '공공자료 이름·주소 검색\n이름 또는 주소',
      '전체 자료 이름·주소·시설 검색\n이름, 주소 또는 시설 정보',
    ]);
    final input = find.widgetWithText(TextField, '이름 또는 주소');
    await tester.ensureVisible(input);
    await tester.enterText(input, '한라');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(_textFields(tester).first.label, '공공자료 이름·주소 검색');
    expect(_textFields(tester).first.value, '한라');
    expect(tester.takeException(), isNull);
    handle.dispose();
    await unpump(tester);
  });
}
