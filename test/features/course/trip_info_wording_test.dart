// 일정 정보 화면의 안내 문구 — the web after 「일정 정보 화면 문구 간결화」
// (e63314c): CoursePage.tsx (intro sentence removed), CourseTab.tsx (one save
// hint line, the stay line), TripCalendar.tsx, CourseTransport.tsx (last-day
// margin) and LiveTransport.tsx (flight lookup).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/features/course/assistant_view.dart';
import 'package:jeju_tour_flutter/features/course/course_page.dart';
import 'package:jeju_tour_flutter/features/course/engine/road_queue.dart';
import 'package:jeju_tour_flutter/stores/saved_plans_store.dart';

import 'harness.dart';

class _Member extends ChangeNotifier implements MemberSession {
  @override
  String? get userId => 'member-1';
  @override
  bool get loading => false;
  @override
  Future<Map<String, String>> headers(String owner) async => {
    'Content-Type': 'application/json',
    'Authorization': 'Bearer test-$owner',
  };
}

/// Sentences the web no longer shows.
const _removed = [
  '날짜와 이동 수단을 정하고, 가고 싶은 곳을 담아 일정을 생성하세요.',
  '이름을 비우면 날짜로 이름을 붙여요. 저장하면 내 여행에서 다시 볼 수 있어요.',
  '장소 담기와 일정 생성은 로그인 없이 가능해요. 계정에 저장할 때만 로그인해 주세요.',
  '숙소 지정은 예약 확정이 아닙니다. 예약한 숙소를 선택해 주세요.',
  '아직 선택한 숙소가 없어요.',
  '출발일과 귀가일을 차례로 고르면 n박 m일 일정으로 나뉘어요. 같은 날을 두 번 누르면 당일 여행이에요.',
  '여행일의 제주 출도착 시각을 조회하고 일정에 반영해요.',
  '제주 도착 시각을 반영하면 출발지 시각은 소요시간으로 추정해요. 귀가편은 지연돼도 예정 시각을 기준으로 수속 여유를 확보해요.',
];

void _expectNoneRemoved() {
  for (final old in _removed) {
    expect(find.text(old), findsNothing, reason: old);
  }
  expect(find.textContaining('마지막 날은 여행지 출발 시각에서'), findsNothing);
}

void main() {
  setUp(() {
    resetCourseLastTab();
    resetAssistantHistory();
    RoadLegs.resetShared();
  });

  testWidgets('signed out, no stay, by air: the shortened lines', (
    tester,
  ) async {
    await pumpCourse(tester, width: 360, height: 6000, tab: CourseTab.course);
    // CoursePage.tsx: the steps stand without the intro sentence.
    expect(find.text('장소를 담으면, 여행 일정이 됩니다.'), findsOneWidget);
    expect(find.text('1. 일정 정보'), findsOneWidget);
    // CourseTab.tsx: both hints on one line, joined by ' · '.
    expect(find.text('이름을 비우면 날짜로 붙여요 · 로그인은 저장할 때만 필요해요'), findsOneWidget);
    expect(find.text('선택한 숙소'), findsOneWidget);
    expect(find.text('아직 없어요 · 예약한 숙소를 고르세요'), findsOneWidget);
    // TripCalendar.tsx.
    expect(find.text('출발일 → 귀가일 순으로 누르세요 · 같은 날 두 번이면 당일 여행'), findsOneWidget);
    // CourseTransport.tsx (air, domestic) and LiveTransport.tsx (air).
    expect(
      find.textContaining('마지막 날은 반납·탑승 수속 여유를 빼고 일정을 마쳐요.'),
      findsOneWidget,
    );
    expect(find.text('항공편 운항 확인'), findsOneWidget);
    expect(find.text('제주 출도착 시각을 조회해 일정에 반영해요.'), findsOneWidget);
    expect(find.text('출발지 시각은 소요시간으로 추정 · 귀가편은 예정 시각 기준'), findsOneWidget);
    _expectNoneRemoved();
    expect(tester.takeException(), isNull);

    // By ferry: the boarding margin sentence; the ferry lookup texts are the
    // ones the web kept.
    await tester.tap(find.text('배').first);
    await settle(tester);
    expect(find.text('배편 운항 확인'), findsOneWidget);
    expect(find.textContaining('마지막 날은 반납·승선 여유를 빼고 일정을 마쳐요.'), findsOneWidget);
    expect(find.textContaining('마지막 날은 반납·탑승 수속 여유를 빼고'), findsNothing);
    expect(find.text('제주·가파도·마라도 등 제공되는 항로의 시간표와 운항예보를 확인해요.'), findsOneWidget);
    expect(find.text('출발지 시각은 소요시간으로 추정 · 귀가편은 예정 시각 기준'), findsNothing);
    _expectNoneRemoved();
    expect(tester.takeException(), isNull);
    await unpump(tester);
  });

  testWidgets('signed in: only the name hint; a chosen stay replaces the '
      'stay line', (tester) async {
    await pumpCourse(
      tester,
      width: 360,
      height: 6000,
      tab: CourseTab.course,
      prefs: draftPrefs(),
      session: _Member(),
    );
    expect(find.text('내 여행에 저장'), findsWidgets);
    expect(find.text('이름을 비우면 날짜로 붙여요'), findsOneWidget);
    expect(find.textContaining('로그인은 저장할 때만 필요해요'), findsNothing);
    expect(find.text('선택한 숙소'), findsOneWidget);
    expect(find.text('제주시 호텔'), findsWidgets);
    expect(find.text('아직 없어요 · 예약한 숙소를 고르세요'), findsNothing);
    _expectNoneRemoved();
    expect(tester.takeException(), isNull);
    await unpump(tester);
  });
}
