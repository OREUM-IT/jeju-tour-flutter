// The food list's 이름순 uses the screen language's alphabet (FoodTourPage.tsx
// :169 `localeCompare(…, locale)`): on a Russian screen Cyrillic names come
// before Latin ones and ё sorts with е.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/food/entry.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';

import '../home/harness.dart';

void main() {
  tearDown(() => I18n.install(I18n()));

  testWidgets('이름순 on a Russian screen: Ёлка · Ель · Яблоко · Alpha', (
    tester,
  ) async {
    await pumpWp1(
      tester,
      width: 360,
      height: 2400,
      location: '/theme/food?from=theme',
      prefs: {I18n.localeKey: 'ru'},
    );
    expect(find.byType(FoodEntry), findsOneWidget);
    // Four restaurants of the fixture get Russian-screen names; the others
    // keep their Korean ones (Hangul sorts after both alphabets).
    final i18n = ProviderScope.containerOf(
      tester.element(find.byType(FoodEntry)),
    ).read(i18nProvider);
    expect(i18n.locale, AppLocale.ru);
    i18n.putDictionary(AppLocale.ru, {
      '우진해장국': 'Яблоко',
      '연돈': 'Alpha',
      '자매국수': 'Ёлка',
      '오는정김밥': 'Ель',
    });
    await tester.pump();
    await tester.tap(find.text('이름순'));
    await tester.pump();
    expectClean(tester);

    final tops = [
      for (final n in ['Ёлка', 'Ель', 'Яблоко', 'Alpha'])
        tester.getTopLeft(find.text(n).first).dy,
    ];
    expect(tops, [...tops]..sort(), reason: '$tops');
    expect(tops.toSet(), hasLength(4));
    // They lead the list: the Korean names come after them.
    expect(
      tester.getTopLeft(find.text('가람돌솥밥').first).dy,
      greaterThan(tops.last),
    );
    await unpumpWp1(tester);
  });
}
