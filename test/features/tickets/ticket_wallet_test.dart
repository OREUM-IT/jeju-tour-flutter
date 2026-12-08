import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/tickets/entry.dart';
import 'package:jeju_tour_flutter/features/tickets/ticket_editor.dart';
import 'package:jeju_tour_flutter/features/tickets/ticket_flight.dart';
import 'package:jeju_tour_flutter/features/tickets/ticket_model.dart';
import 'package:jeju_tour_flutter/features/tickets/ticket_wallet.dart';
import 'package:jeju_tour_flutter/models/transport.dart';

import '../account/wp9_harness.dart';

Map<String, dynamic> stored(
  String id, {
  bool deleted = false,
  int revision = 3,
  Map<String, dynamic>? flight,
}) => {
  'id': id,
  'kind': 'flight',
  'title': '김포 → 제주 $id',
  'status': 'booked',
  'date': '2026-11-28',
  'time': '',
  'endDate': '',
  'provider': '제주항공',
  'reference': 'ABC123',
  'seat': '',
  'people': 2,
  'location': '김포공항',
  'note': '',
  'url': 'https://www.jejuair.net/',
  'tripKind': null,
  'tripId': null,
  'revision': revision,
  'tripName': '',
  'createdAt': '',
  'updatedAt': '',
  'deleted': deleted,
  'file': null,
  'flight': ?flight,
};

MockBackend ticketBackend({
  List<Map<String, dynamic>>? tickets,
  List<MockRoute> extra = const [],
}) => MockBackend([
  ...extra,
  (r) => r.method == 'GET' && r.path == '/tickets'
      ? ok(tickets ?? [stored('t1'), stored('t2', deleted: true)])
      : null,
]);

final today = ticketTodayProvider.overrideWithValue(() => '2026-11-27');
final noFlights = flightLookupProvider.overrideWithValue(
  (kind, date, {required direction, required airport, no}) async =>
      TransportResult.flights({
        'status': 'ok',
        'source': '한국공항공사',
        'checkedAt': '2026-11-27T01:00:00Z',
        'items': [
          {
            'flight': 'RS6347',
            'airline': '에어서울',
            'from': '서울/김포',
            'to': '제주',
            'fromCode': 'GMP',
            'toCode': 'CJU',
            'scheduled': '07:15',
            'estimated': '07:40',
            'status': '지연',
            'direction': 'in',
          },
        ],
      }),
);

Finder field(String key) => find.descendant(
  of: find.byKey(ValueKey(key)),
  matching: find.byType(TextField),
);

void main() {
  for (final width in [360.0, 1280.0]) {
    testWidgets('wallet fits at $width', (tester) async {
      await pumpWp9(
        tester,
        const SingleChildScrollView(child: TicketsEntry()),
        width: width,
        auth: FakeAuth(user: 'm-1'),
        backend: ticketBackend(
          tickets: [
            stored(
              't1',
              flight: {'no': 'RS6347', 'direction': 'in', 'airport': 'GMP'},
            ),
          ],
        ),
        overrides: [today, noFlights],
      );
      await settle(tester, 20);
      expect(find.text('내 티켓 보관함'), findsOneWidget);
      expect(find.text('김포 → 제주 t1'), findsOneWidget);
      // Linked flight status (D+1 → live data).
      expect(find.text('운항 상태 · RS6347'), findsOneWidget);
      expect(find.text('시각이 바뀌었어요: 07:15 → 07:40'), findsOneWidget);
      expect(find.text('제주 티켓·예약 둘러보기'), findsOneWidget);
      expectClean(tester);
    });

    testWidgets('editor fits at $width', (tester) async {
      await pumpWp9(
        tester,
        const SingleChildScrollView(child: TicketsEntry()),
        width: width,
        auth: FakeAuth(user: 'm-1'),
        backend: ticketBackend(tickets: []),
        overrides: [today, noFlights],
      );
      await settle(tester, 20);
      await tapIn(tester, find.byKey(const ValueKey('ticket-add')));
      await settle(tester);
      expect(find.text('티켓 추가'), findsWidgets);
      expect(find.text('운항 정보 연결'), findsOneWidget);
      expectClean(tester);
    });
  }

  testWidgets('a new ticket gets a client UUID and revision 0; a 409 shows '
      'the server refresh message', (tester) async {
    var conflict = false;
    final b = ticketBackend(
      tickets: [],
      extra: [
        (r) => r.method == 'PUT' && conflict
            ? jsonResponse({
                'success': false,
                'message': '다른 화면에서 티켓이 변경됐습니다. 목록을 새로고침한 뒤 다시 열어 주세요.',
              }, 409)
            : null,
        (r) => r.method == 'PUT'
            ? ok({...stored('x'), 'id': r.path.split('/').last})
            : null,
      ],
    );
    await pumpWp9(
      tester,
      const SingleChildScrollView(child: TicketsEntry()),
      width: 1280,
      auth: FakeAuth(user: 'm-1'),
      backend: b,
      overrides: [today, noFlights],
    );
    await settle(tester, 20);
    await tapIn(tester, find.byKey(const ValueKey('ticket-add')));
    await settle(tester);
    await tester.enterText(field('ticket-title'), '제주난타');
    await tapIn(tester, find.byKey(const ValueKey('ticket-save')));
    await settle(tester);
    final put = b.requests.where((r) => r.method == 'PUT').single;
    final id = put.path.split('/').last;
    expect(
      RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      ).hasMatch(id),
      isTrue,
    );
    final body = put.body as Map;
    expect(body['revision'], 0);
    expect(body['title'], '제주난타');
    expect(body.containsKey('file'), isFalse);
    expect(find.text('티켓을 내 계정에 저장했어요.'), findsOneWidget);

    // Same flow, now the server answers 409.
    conflict = true;
    await tapIn(tester, find.byKey(const ValueKey('ticket-add')));
    await settle(tester);
    await tester.enterText(field('ticket-title'), '두 번째');
    await tapIn(tester, find.byKey(const ValueKey('ticket-save')));
    await settle(tester);
    expect(
      find.text('다른 화면에서 티켓이 변경됐습니다. 목록을 새로고침한 뒤 다시 열어 주세요.'),
      findsOneWidget,
    );
  });

  testWidgets('a file over 2 MiB is rejected before upload', (tester) async {
    final b = ticketBackend(tickets: []);
    await pumpWp9(
      tester,
      const SingleChildScrollView(child: TicketsEntry()),
      width: 1280,
      auth: FakeAuth(user: 'm-1'),
      backend: b,
      overrides: [
        today,
        noFlights,
        ticketFilePickerProvider.overrideWithValue(
          () async => (
            name: 'boarding.pdf',
            size: maxTicketFile + 1,
            read: () async => Uint8List(maxTicketFile + 1),
          ),
        ),
      ],
    );
    await settle(tester, 20);
    await tapIn(tester, find.byKey(const ValueKey('ticket-add')));
    await settle(tester);
    await tapIn(tester, find.byKey(const ValueKey('ticket-file')));
    await settle(tester);
    expect(
      find.text('JPG·PNG·WebP 또는 PDF 파일을 2MB 이하로 선택해 주세요.'),
      findsOneWidget,
    );
    expect(find.text('boarding.pdf'), findsNothing);
    expect(b.requests.where((r) => r.method == 'PUT'), isEmpty);
  });

  testWidgets('trash → restore / purge; purge only exists in the trash', (
    tester,
  ) async {
    final b = ticketBackend();
    await pumpWp9(
      tester,
      const SingleChildScrollView(child: TicketsEntry()),
      width: 1280,
      auth: FakeAuth(user: 'm-1'),
      backend: b,
      overrides: [today, noFlights],
    );
    await settle(tester, 20);
    expect(find.byKey(const ValueKey('purge-t1')), findsNothing);
    expect(find.byKey(const ValueKey('purge-t2')), findsNothing);
    await tapIn(tester, find.byKey(const ValueKey('trash-t1')));
    await settle(tester);
    final patch = b.where('PATCH', '/tickets/t1/archive').single.body as Map;
    expect(patch, {'revision': 3, 'deleted': true});

    await tapIn(tester, find.byKey(const ValueKey('scope-trash')));
    await settle(tester);
    expect(find.byKey(const ValueKey('purge-t2')), findsOneWidget);
    await tapIn(tester, find.byKey(const ValueKey('purge-t2')));
    await settle(tester);
    expect(
      find.text('「김포 → 제주 t2」와 첨부 파일을 영구 삭제할까요? 되돌릴 수 없어요.'),
      findsOneWidget,
    );
    await tester.tap(find.text('영구 삭제').last);
    await settle(tester);
    final del = b.where('DELETE', '/tickets/t2').single.body as Map;
    expect(del, {'revision': 3});
  });

  testWidgets('closing a dirty editor asks first', (tester) async {
    await pumpWp9(
      tester,
      const SingleChildScrollView(child: TicketsEntry()),
      width: 1280,
      auth: FakeAuth(user: 'm-1'),
      backend: ticketBackend(tickets: []),
      overrides: [today, noFlights],
    );
    await settle(tester, 20);
    await tapIn(tester, find.byKey(const ValueKey('ticket-add')));
    await settle(tester);
    await tester.enterText(field('ticket-title'), '메모');
    await tapIn(tester, find.text('취소'));
    await settle(tester);
    expect(find.text('입력 중인 내용을 저장하지 않고 닫을까요?'), findsOneWidget);
    await tester.tap(find.text('확인').last);
    await settle(tester);
    expect(find.byType(TicketEditor), findsNothing);
  });

  testWidgets('the fields of the editor are named by their labels; 티켓 이름 '
      'without the * the web hides from screen readers', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpWp9(
      tester,
      const SingleChildScrollView(child: TicketsEntry()),
      width: 1280,
      height: 2400,
      auth: FakeAuth(user: 'm-1'),
      backend: ticketBackend(tickets: []),
      overrides: [today, noFlights],
    );
    await settle(tester, 20);
    await tapIn(tester, find.byKey(const ValueKey('ticket-add')));
    await settle(tester);
    List<String> labels() => [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        if (node.getSemanticsData().flagsCollection.isTextField)
          node.getSemanticsData().label,
    ];
    final empty = labels();
    expect(empty, contains('티켓 이름\n예: 김포 → 제주 항공권, 제주난타'));
    // The date fields sit in a Stack with their picker button.
    expect(empty, contains('이용일\nYYYY-MM-DD'));
    expect(empty, contains('인원'));
    expect(
      empty.where((l) => l.isEmpty || l.startsWith('예:')),
      isEmpty,
      reason: 'every field has a name, and it comes first: $empty',
    );

    await tester.enterText(field('ticket-title'), '제주난타');
    await settle(tester);
    expect(labels(), contains('티켓 이름'));
    expect(labels().where((l) => l.startsWith('티켓 이름')), hasLength(1));
    expectClean(tester);
    handle.dispose();
  });
}
