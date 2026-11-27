import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/core/kst.dart';
import 'package:jeju_tour_flutter/features/course/assistant_view.dart';
import 'package:jeju_tour_flutter/features/course/course_page.dart';
import 'package:jeju_tour_flutter/features/course/engine/road_queue.dart';
import 'package:jeju_tour_flutter/features/course/trip_calendar.dart';

import 'harness.dart';

void main() {
  setUp(() {
    resetCourseLastTab();
    resetAssistantHistory();
    RoadLegs.resetShared();
  });

  test('pickDate and the 14-day rule', () {
    expect(pickDate(null, null, '2026-12-01'), ('2026-12-01', null));
    expect(pickDate('2026-12-01', null, '2026-12-01'), (
      '2026-12-01',
      '2026-12-01',
    ));
    expect(pickDate('2026-12-05', null, '2026-12-01'), (
      '2026-12-01',
      '2026-12-05',
    ));
    expect(pickDate('2026-12-01', null, '2026-12-03'), (
      '2026-12-01',
      '2026-12-03',
    ));
    expect(pickDate('2026-12-01', '2026-12-03', '2026-12-09'), (
      '2026-12-09',
      null,
    ));
    expect(tooLong('2026-12-01', null, '2026-12-14'), isFalse);
    expect(tooLong('2026-12-01', null, '2026-12-15'), isTrue);
    expect(tooLong('2026-12-01', '2026-12-02', '2026-12-30'), isFalse);
  });

  testWidgets(
    'transport lookups run only on demand; ferries never auto-query',
    (tester) async {
      final log = <http.Request>[];
      await pumpCourse(
        tester,
        width: 360,
        height: 6000,
        tab: CourseTab.course,
        log: log,
      );
      bool transport() =>
          log.any((r) => r.url.path.contains('/course/transport/'));
      expect(transport(), isFalse);
      await tester.tap(find.text('배').first);
      await settle(tester);
      expect(find.text('배편 운항 확인'), findsOneWidget);
      expect(transport(), isFalse);
      await tester.tap(find.text('항공').first);
      await settle(tester);
      await tester.tap(find.text('운항정보 조회'));
      await settle(tester);
      final r = log.lastWhere((r) => r.url.path.contains('/course/transport/'));
      expect(r.url.path, '/api/course/transport/flights');
      expect(r.url.queryParameters, {
        'date': Kst.today(),
        'direction': 'in',
        'airport': 'GMP',
      });
      expect(tester.takeException(), isNull);
      await unpump(tester);
    },
  );
}
