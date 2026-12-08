// 섬 배편 카드의 안내 문구 — the web's IslandFerry.tsx after 「일정 정보 화면
// 문구 간결화」 (e63314c): shorter range / no-data lines, no repeated weather
// notice, one 「제주도청 안내 · 확인일」 line.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/data/static/island_ferry.dart';
import 'package:jeju_tour_flutter/features/place/ferry.dart';

import 'harness.dart';

const _removed = [
  '섬 배편은 오늘부터 6일 뒤까지 조회할 수 있어요. 그 뒤 날짜는 선사·매표소에 확인해 주세요.',
  '이 날짜의 제공 자료가 없어요. 운항하지 않는다는 뜻은 아니니 매표소에 확인해 주세요.',
  '기상·현장 상황에 따라 운항이 바뀔 수 있어요. 승선 예약을 뜻하지 않습니다.',
  '제주도청 도립공원 안내·문의처',
];

Future<FakeApi> _pumpCard(
  WidgetTester tester, {
  required String date,
  Map<String, Object?> routes = const {},
}) async {
  setView(tester, 360, 1600);
  final api = FakeApi(routes);
  // The harness clock is 2026-11-24 12:00 KST.
  await pumpWithProviders(
    tester,
    api: api,
    child: SingleChildScrollView(
      child: IslandFerryCard(islands: const [FerryIsland.gapado], date: date),
    ),
  );
  await settle(tester);
  return api;
}

void main() {
  testWidgets('a date past D+6 shows the short range line and asks nothing', (
    tester,
  ) async {
    final api = await _pumpCard(tester, date: '2026-12-05');
    expect(find.text('6일 뒤까지만 조회돼요 · 이후는 매표소에 확인하세요'), findsOneWidget);
    expect(find.text('이 날짜 운항 스케줄 조회'), findsNothing);
    expect(api.count('/course/transport/island-ferry'), 0);
    for (final old in _removed) {
      expect(find.text(old), findsNothing, reason: old);
    }
    expect(find.textContaining('문의처 확인일'), findsNothing);
    expect(tester.takeException(), isNull);
    await unpump(tester);
  });

  testWidgets('a day without data shows the short no-data line', (
    tester,
  ) async {
    final api = await _pumpCard(
      tester,
      date: '2026-11-24',
      routes: {
        '/course/transport/island-ferry': {
          'status': 'empty',
          'date': '2026-11-24',
          'items': <Object?>[],
          'source': '한국해양교통안전공단',
          'sourceUrl': 'https://komsa.or.kr/kor/sub03_0202.do',
        },
      },
    );
    expect(api.count('/course/transport/island-ferry'), 1);
    expect(find.text('이 날짜 자료가 없어요 · 매표소에 확인하세요'), findsOneWidget);
    expect(find.text('6일 뒤까지만 조회돼요 · 이후는 매표소에 확인하세요'), findsNothing);
    for (final old in _removed) {
      expect(find.text(old), findsNothing, reason: old);
    }
    expect(tester.takeException(), isNull);
    await unpump(tester);
  });

  testWidgets('the card ends with the island note, the phone and one 제주도청 안내 '
      'line carrying the check date', (tester) async {
    await _pumpCard(tester, date: '2026-12-05');
    final info = islandFerries[FerryIsland.gapado]!;
    for (final note in info.notes) {
      expect(find.text(note), findsOneWidget);
    }
    final contact = info.contacts.single;
    final phone = find.text('${contact.name} ${contact.phone}');
    expect(phone, findsOneWidget);
    final link = find.text('제주도청 안내');
    expect(link, findsOneWidget);
    final checked = find.text(' · ${info.infoVerifiedOn}');
    expect(checked, findsOneWidget);
    // One line: the date sits to the right of the link, below the phone.
    expect(
      tester.getCenter(checked).dy,
      moreOrLessEquals(tester.getCenter(link).dy, epsilon: 1),
    );
    expect(
      tester.getTopLeft(checked).dx,
      greaterThanOrEqualTo(tester.getTopRight(link).dx),
    );
    expect(tester.getCenter(link).dy, greaterThan(tester.getCenter(phone).dy));
    expect(tester.takeException(), isNull);
    await unpump(tester);
  });
}
