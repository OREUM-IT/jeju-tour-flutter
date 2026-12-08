// 네이버에서 업체 찾기 — NaverPlaceSearch.tsx `<input aria-label={t('네이버 업체
// 검색어')}>`: one text field with that name. The `textField: true` wrapper
// made a second, inert text field of it in the web build.
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/place/naver_search.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';

import 'harness.dart';

List<SemanticsData> _textFields(WidgetTester tester) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    if (node.getSemanticsData().flagsCollection.isTextField)
      node.getSemanticsData(),
];

void main() {
  testWidgets('the query field is one node named 네이버 업체 검색어, filled and '
      'empty', (tester) async {
    final handle = tester.ensureSemantics();
    setView(tester, 390);
    await pumpWithProviders(
      tester,
      api: FakeApi({
        '/naver-search/status': {'configured': true},
      }),
      child: const SingleChildScrollView(
        child: NaverPlaceSearch(
          place: CoursePlace(
            id: 'x',
            name: '성산일출봉',
            lat: 33.45,
            lon: 126.94,
            cat: CourseCat.sea,
            zone: 'E',
          ),
        ),
      ),
    );
    await settle(tester);
    await tester.tap(find.text('네이버에서 업체 찾기'));
    await settle(tester);
    expect(find.byType(TextField), findsOneWidget);

    var node = _textFields(tester).single;
    expect(node.label, '네이버 업체 검색어');
    expect(node.value, '제주 성산일출봉');

    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    node = _textFields(tester).single;
    expect(node.label, '네이버 업체 검색어');
    expect(node.value, isEmpty);
    expectNoOverflow(tester);
    handle.dispose();
    await unpump(tester);
  });
}
