// The crowd forecast's「가장 한산한 날」line names the weekday as the browser's
// Intl does (client/features/course/crowd.tsx:80), not with the calendar's
// short table: Vietnamese 'Thứ 2' where the calendar header says 'T2'.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:jeju_tour_flutter/features/place/crowd_bf.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';

import '../rules/harness.dart';

void main() {
  tearDown(() => I18n.install(I18n()));

  // 2026-11-16 is a Monday, 2026-11-22 a Sunday.
  const monday = CrowdDay('2026-11-16', 12, 1, '11/16');
  const sunday = CrowdDay('2026-11-22', 7.5, 0, '11/22');

  // The sentence comes from the bundled dictionaries; Spanish and Vietnamese
  // have no entry of their own and show the English one, as on the web.
  const lines = <AppLocale, (String, String)>{
    AppLocale.ko: ('가장 한산한 날: 11/16(월) 12%', '가장 한산한 날: 11/22(일) 7.5%'),
    AppLocale.en: (
      'Quietest day: 11/16(Mon) 12%',
      'Quietest day: 11/22(Sun) 7.5%',
    ),
    AppLocale.yue: ('最清靜嘅日子: 11/16(週一) 12%', '最清靜嘅日子: 11/22(週日) 7.5%'),
    AppLocale.th: (
      'วันที่คนน้อยที่สุด: 11/16(จันทร์) 12%',
      'วันที่คนน้อยที่สุด: 11/22(อาทิตย์) 7.5%',
    ),
    AppLocale.ru: (
      'Самый спокойный день: 11/16(пн) 12%',
      'Самый спокойный день: 11/22(вс) 7.5%',
    ),
    AppLocale.es: (
      'Quietest day: 11/16(lun) 12%',
      'Quietest day: 11/22(dom) 7.5%',
    ),
    AppLocale.vi: (
      'Quietest day: 11/16(Thứ 2) 12%',
      'Quietest day: 11/22(CN) 7.5%',
    ),
  };

  for (final l in lines.keys) {
    test('the quietest-day line in ${l.code}', () {
      final i18n = i18nFor(l);
      final t = Translator(i18n, i18n.version);
      expect(quietestDayLine(t, monday), lines[l]!.$1);
      expect(quietestDayLine(t, sunday), lines[l]!.$2);
    });
  }

  testWidgets('the forecast panel shows that line in Vietnamese', (
    tester,
  ) async {
    await pumpRules(
      tester,
      const CrowdSection(placeId: 'cur-16', from: '2026-11-16'),
      width: 360,
      height: 800,
      locale: AppLocale.vi,
      handler: (request) async => okJson(
        request.url.path.endsWith('/course/crowd')
            ? {
                'ok': true,
                'stale': false,
                'at': '2026-11-15T00:00:00.000Z',
                'start': '2026-11-16',
                'src': '한국관광공사',
                'places': {
                  'cur-16': [12, 40, 55, 61, 70, 82, 79, 13, 44],
                },
              }
            : {},
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(CrowdSection)),
    );
    await container.read(crowdRepositoryProvider).load();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Quietest day: 11/16(Thứ 2) 12%'), findsOneWidget);
    expect(find.textContaining('(T2)'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
