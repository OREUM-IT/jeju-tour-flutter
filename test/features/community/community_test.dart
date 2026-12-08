import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/features/community/community_api.dart';
import 'package:jeju_tour_flutter/features/community/community_composer.dart';
import 'package:jeju_tour_flutter/features/community/community_detail.dart';
import 'package:jeju_tour_flutter/features/community/community_model.dart';
import 'package:jeju_tour_flutter/features/community/community_page.dart';
import 'package:jeju_tour_flutter/features/community/entry.dart';
import 'package:jeju_tour_flutter/features/community/itinerary.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';
import 'package:jeju_tour_flutter/models/plan.dart';

import '../account/wp9_harness.dart';

const postId = '0b9c3c62-1111-4a2b-9c3d-123456789abc';
final guestToken = 'A' * 43;

Map<String, dynamic> post({bool owner = false, Map? itinerary}) => {
  'id': postId,
  'title': '우도 자전거 후기',
  'body': '바람이 좋았어요.\n다시 가고 싶어요.',
  'category': 'story',
  'region': 'islands',
  'itinerary': itinerary,
  'author': {'name': '', 'member': false, 'number': 1, 'isOwner': owner},
  'createdAt': '2026-11-20T03:00:00Z',
  'updatedAt': '2026-11-20T03:00:00Z',
  'revision': 0,
  'commentCount': 1,
  'likeCount': 2,
};

Map<String, dynamic> detail({bool owner = false}) => {
  'post': post(
    owner: owner,
    itinerary: {
      'kind': 'hike',
      'title': '한라산 1박',
      'startDate': '2026-12-05',
      'endDate': '',
      'days': [
        {
          'day': 1,
          'date': '2026-12-05',
          'stops': [
            {'name': '성판악', 'category': ''},
          ],
        },
      ],
    },
  ),
  'comments': [
    {
      'id': 'c1',
      'body': '좋네요',
      'author': {'name': '', 'member': false, 'number': 2, 'isOwner': false},
      'isPostAuthor': false,
      'createdAt': '2026-11-21T03:00:00Z',
      'deleted': false,
    },
  ],
  'commentPage': 1,
  'hasMoreComments': false,
  'liked': false,
};

Finder field(String key) => find.descendant(
  of: find.byKey(ValueKey(key)),
  matching: find.byType(TextField),
);

void main() {
  group('model (src/shared/community.ts)', () {
    test('validateCommunityPost', () {
      expect(
        validateCommunityPost(
          title: 'a',
          body: '본문입니다',
          category: 'story',
          region: 'all',
        ),
        isNull,
      );
      expect(
        validateCommunityPost(
          title: '두 줄\n제목',
          body: '본문입니다',
          category: 'story',
          region: 'all',
        ),
        isNull,
      );
      expect(
        validateCommunityPost(
          title: '제목',
          body: '본문',
          category: 'nope',
          region: 'all',
        ),
        isNull,
      );
      final ok = validateCommunityPost(
        title: '  제목  ',
        body: '본문\r\n둘째 줄',
        category: 'tip',
        region: 'east',
      )!;
      expect(ok.title, '제목');
      expect(ok.body, '본문\n둘째 줄');
      expect(ok.toJson()['itinerary'], isNull);
      expect(ok.toJson().containsKey('itinerary'), isTrue);
    });

    test('readCommunityItinerary rejects bad shapes', () {
      expect(readCommunityItinerary(null), isNull);
      expect(readCommunityItinerary({'kind': 'x'}), same(invalidItinerary));
      expect(
        readCommunityItinerary({
          'kind': 'course',
          'title': '코스',
          'startDate': '2026-12-02',
          'endDate': '2026-12-01',
          'days': [
            {
              'day': 1,
              'date': '',
              'stops': [
                {'name': 'a', 'category': ''},
              ],
            },
          ],
        }),
        same(invalidItinerary),
      );
      final it =
          readCommunityItinerary(detail()['post']['itinerary'])
              as CommunityItinerary;
      expect(it.days.single.stops.single.name, '성판악');
    });

    test('authorName and displayDate', () {
      String t(String k, [Map<String, Object?>? v]) =>
          v == null ? k : k.replaceAll('{n}', '${v['n']}');
      expect(
        authorName(
          const CommunityAuthor(
            name: '',
            member: false,
            number: 3,
            isOwner: false,
          ),
          t,
        ),
        '익명 3',
      );
      expect(
        authorName(
          const CommunityAuthor(
            name: '한라',
            member: true,
            number: null,
            isOwner: true,
          ),
          t,
        ),
        '한라',
      );
      expect(displayDate('2026-11-20T20:00:00Z', AppLocale.ko), '11월 21일');
      expect(displayDate('2026-11-20T03:00:00Z', AppLocale.en), 'November 20');
    });

    test('snapshotHike keeps only day/step names', () {
      final item = SavedProduct({
        'id': 1,
        'title': '한라산 1박 2일',
        'request': {'startDate': '2026-12-05'},
        'summary': {
          'highlights': ['백록담'],
        },
        'plan': {
          'days': [
            {
              'day': 1,
              'date': '2026-12-05',
              'steps': [
                {
                  'title': '성판악  탐방로',
                  'place': {'name': '', 'lat': 33.3, 'lon': 126.6},
                },
              ],
            },
          ],
        },
      });
      final s = snapshotHike(item)!;
      expect(s.kind, 'hike');
      expect(s.startDate, '2026-12-05');
      expect(s.days.single.stops.single.name, '성판악 탐방로');
      expect(s.toJson().toString().contains('33.3'), isFalse);
    });

    test('a retry reuses the requestId until the content changes', () {
      var n = 0;
      final a = RequestAttempt(newId: () => 'id-${++n}');
      final first = a.idFor('안녕하세요');
      expect(a.idFor('안녕하세요'), first);
      expect(a.idFor('다른 댓글'), isNot(first));
      a.reset();
      expect(a.idFor('다른 댓글'), isNot('id-2'));
    });
  });

  test(
    'the guest cookie survives an app restart and goes on every read',
    () async {
      final storage = MemorySecretStorage();
      final sent = <String?>[];
      http.Client server() => MockBackend([
        (r) {
          sent.add(r.headers['cookie']);
          if (r.path == '/community/session') {
            return jsonResponse(
              {
                'success': true,
                'data': {'member': false, 'name': null},
              },
              200,
              {
                'set-cookie':
                    'oreum_community_guest_v1=$guestToken; Path=/api/community; HttpOnly; SameSite=Lax; Secure; Max-Age=31536000',
              },
            );
          }
          return null;
        },
      ]).client();
      ApiClient app() => ApiClient(
        client: server(),
        baseUri: Uri.parse('https://www.oreumit.com/api/'),
        cookies: CommunityCookieJar(storage: storage),
      );
      final first = CommunityApi(app(), FakeAuth());
      await first.write('/posts', {'title': 't'});
      // Next to it the device-made record-owner cookie, which goes on every
      // call to the API.
      final both = sent.last!;
      expect(
        both,
        matches(
          RegExp(
            '^oreum_community_guest_v1=$guestToken; '
            r'oreum_record_owner_v1=[A-Za-z0-9_-]{43}$',
          ),
        ),
      );
      // "Restart": a new client and jar over the same secure storage.
      final second = CommunityApi(app(), FakeAuth());
      sent.clear();
      await second.list();
      expect(sent.single, both);
    },
  );

  for (final width in [360.0, 1280.0]) {
    testWidgets('board fits at $width', (tester) async {
      final b = MockBackend([
        (r) => r.path == '/community/posts'
            ? ok({
                'posts': [post()],
                'total': 1,
                'page': 1,
                'hasMore': false,
              })
            : null,
      ]);
      final h = await pumpWp9(
        tester,
        const CommunityEntry(),
        width: width,
        backend: b,
      );
      await settle(tester);
      expect(find.text('함께 나누면, 더 좋은 제주'), findsOneWidget);
      expect(find.text('우도 자전거 후기'), findsOneWidget);
      expect(find.textContaining('익명 1', findRichText: true), findsOneWidget);
      final get = b.where('GET', '/community/posts').first;
      expect(get.url.queryParameters, {
        'category': '',
        'region': '',
        'q': '',
        'sort': 'recent',
        'page': '1',
      });
      expectClean(tester);
      await tapIn(tester, find.text('우도 자전거 후기'));
      expect(h.intents.calls, contains('openPost'));
    });

    testWidgets('own guest post shows edit/delete at $width', (tester) async {
      final b = MockBackend([
        (r) => r.method == 'GET' && r.path == '/community/posts/$postId'
            ? ok(detail(owner: true))
            : null,
      ]);
      await pumpWp9(
        tester,
        const CommunityEntry(postId: postId),
        width: width,
        backend: b,
      );
      await settle(tester);
      expect(find.byKey(const ValueKey('post-edit')), findsOneWidget);
      expect(find.byKey(const ValueKey('post-delete')), findsOneWidget);
      expect(find.byKey(const ValueKey('post-report')), findsNothing);
      expect(find.text('한라산 등반 일정'), findsOneWidget);
      expectClean(tester);
    });
  }

  testWidgets('someone else’s post can be reported, not edited', (
    tester,
  ) async {
    await pumpWp9(
      tester,
      const CommunityEntry(postId: postId),
      backend: MockBackend([
        (r) => r.method == 'GET' && r.path == '/community/posts/$postId'
            ? ok(detail())
            : null,
      ]),
    );
    await settle(tester);
    expect(find.byKey(const ValueKey('post-edit')), findsNothing);
    expect(find.byKey(const ValueKey('post-report')), findsOneWidget);
  });

  testWidgets('a retried comment reuses its requestId', (tester) async {
    var fail = true;
    final b = MockBackend([
      (r) => r.method == 'GET' && r.path == '/community/posts/$postId'
          ? ok(detail())
          : null,
      (r) => r.path == '/community/posts/$postId/comments' && fail
          ? jsonResponse({
              'success': false,
              'message': '저장하지 못했습니다. 잠시 후 다시 시도해 주세요.',
            }, 503)
          : null,
      (r) => r.path == '/community/posts/$postId/comments'
          ? jsonResponse({
              'success': true,
              'data': {'id': 'c9'},
            }, 201)
          : null,
    ]);
    await pumpWp9(
      tester,
      const CommunityEntry(postId: postId),
      backend: b,
      width: 1280,
    );
    await settle(tester);
    await tester.enterText(field('comment-field'), '저도 다녀왔어요');
    await tapIn(tester, find.byKey(const ValueKey('comment-submit')));
    await settle(tester);
    expect(find.text('저장하지 못했습니다. 잠시 후 다시 시도해 주세요.'), findsOneWidget);
    fail = false;
    await tapIn(tester, find.byKey(const ValueKey('comment-submit')));
    await settle(tester);
    final posts = b.where('POST', '/community/posts/$postId/comments');
    expect(posts, hasLength(2));
    final a = (posts[0].body as Map)['requestId'];
    final c = (posts[1].body as Map)['requestId'];
    expect(a, isA<String>());
    expect(c, a);
    expect(b.where('POST', '/community/session'), hasLength(2));
    expect(find.text('댓글을 등록했어요.'), findsOneWidget);
  });

  testWidgets('a member without a nickname gets the 내 계정 button', (
    tester,
  ) async {
    final b = MockBackend([
      (r) => r.method == 'POST' && r.path == '/community/posts'
          ? jsonResponse({'success': false, 'message': noNicknameMessage}, 409)
          : null,
    ]);
    final h = await pumpWp9(
      tester,
      Builder(
        builder: (context) => Center(
          child: ElevatedButton(
            onPressed: () => showCommunityComposer(context),
            child: const Text('open'),
          ),
        ),
      ),
      backend: b,
      auth: FakeAuth(user: 'kakao-member'),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
    expect(find.text('회원 님으로 작성해요'), findsOneWidget);
    await tester.enterText(field('community-title'), '첫 글이에요');
    await tester.enterText(field('community-body'), '안녕하세요 반가워요');
    await tapIn(tester, find.byKey(const ValueKey('community-submit')));
    await settle(tester);
    final sent = b.where('POST', '/community/posts').single;
    expect(sent.headers['authorization'], 'Bearer token-kakao-member');
    expect((sent.body as Map)['requestId'], isA<String>());
    expect((sent.body as Map)['itinerary'], isNull);
    expect(find.text(noNicknameMessage), findsOneWidget);
    await tapIn(tester, find.text('내 계정'));
    await settle(tester);
    expect(h.intents.calls, contains('openAccount'));
  });

  testWidgets('the board refetches after a change on the post page', (
    tester,
  ) async {
    final b = MockBackend([
      (r) => r.method == 'GET' && r.path == '/community/posts'
          ? ok({
              'posts': [post()],
              'total': 1,
              'page': 1,
              'hasMore': false,
            })
          : null,
    ]);
    await pumpWp9(tester, const CommunityEntry(), backend: b);
    await settle(tester);
    expect(b.where('GET', '/community/posts'), hasLength(1));
    ProviderScope.containerOf(
      tester.element(find.byType(CommunityBoard)),
    ).read(communityChangesProvider.notifier).bump();
    await settle(tester);
    expect(b.where('GET', '/community/posts'), hasLength(2));
  });

  testWidgets('a like on the post page tells the board', (tester) async {
    final b = MockBackend([
      (r) => r.method == 'GET' && r.path == '/community/posts/$postId'
          ? ok(detail())
          : null,
      (r) => r.method == 'PUT' && r.path == '/community/posts/$postId/like'
          ? ok({'liked': true})
          : null,
    ]);
    await pumpWp9(
      tester,
      const CommunityEntry(postId: postId),
      backend: b,
      width: 1280,
    );
    await settle(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(CommunityDetailPage)),
    );
    expect(container.read(communityChangesProvider), 0);
    await tapIn(tester, find.byKey(const ValueKey('post-like')));
    await settle(tester);
    expect(b.where('PUT', '/community/posts/$postId/like'), hasLength(1));
    expect(container.read(communityChangesProvider), 1);
  });

  testWidgets('a failed report keeps the modal and the reason', (tester) async {
    var fail = true;
    final b = MockBackend([
      (r) => r.method == 'GET' && r.path == '/community/posts/$postId'
          ? ok(detail())
          : null,
      (r) => r.path == '/community/posts/$postId/report' && fail
          ? jsonResponse({
              'success': false,
              'message': '요청이 너무 많습니다. 잠시 후 다시 시도해 주세요.',
            }, 429)
          : null,
      (r) => r.path == '/community/posts/$postId/report'
          ? ok({'reported': true})
          : null,
    ]);
    await pumpWp9(
      tester,
      const CommunityEntry(postId: postId),
      backend: b,
      width: 1280,
    );
    await settle(tester);
    await tapIn(tester, find.byKey(const ValueKey('post-report')));
    await settle(tester);
    await tester.enterText(field('report-reason'), '광고 글입니다');
    await tester.pump();
    await tapIn(tester, find.byKey(const ValueKey('report-submit')));
    await settle(tester);
    expect(find.byKey(const ValueKey('report-error')), findsOneWidget);
    expect(find.text('요청이 너무 많습니다. 잠시 후 다시 시도해 주세요.'), findsOneWidget);
    expect(find.text('광고 글입니다'), findsOneWidget);
    fail = false;
    await tapIn(tester, find.byKey(const ValueKey('report-submit')));
    await settle(tester, 20);
    expect(find.byKey(const ValueKey('report-submit')), findsNothing);
    expect(find.text('신고가 접수되었습니다.'), findsOneWidget);
    final sent = b.where('POST', '/community/posts/$postId/report');
    expect(sent, hasLength(2));
    expect((sent.last.body as Map)['reason'], '광고 글입니다');
  });

  testWidgets('the comment field and the report reason are named by the '
      'sentence above them (label htmlFor · label)', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpWp9(
      tester,
      const CommunityEntry(postId: postId),
      backend: MockBackend([
        (r) => r.method == 'GET' && r.path == '/community/posts/$postId'
            ? ok(detail())
            : null,
      ]),
      width: 1280,
      height: 2400,
    );
    await settle(tester);
    // The post body is a SelectableText: a read-only text field to the
    // screen reader, not an input.
    List<SemanticsData> textFields() => [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        if (node.getSemanticsData().flagsCollection.isTextField &&
            !node.getSemanticsData().flagsCollection.isReadOnly)
          node.getSemanticsData(),
    ];
    const hint = '따뜻한 한마디, 도움이 되는 여행 정보를 남겨 주세요.';
    expect(find.text('익명으로 댓글 남기기'), findsOneWidget);
    expect(textFields().single.label, '익명으로 댓글 남기기\n$hint');
    await tester.enterText(field('comment-field'), '저도 다녀왔어요');
    await settle(tester);
    expect(textFields().single.label, '익명으로 댓글 남기기');

    await tapIn(tester, find.byKey(const ValueKey('post-report')));
    await settle(tester);
    final reason = textFields().where((d) => d.label.startsWith('신고 사유'));
    expect(reason.single.label, '신고 사유\n광고, 욕설, 개인정보 노출 등 사유를 알려 주세요.');
    expectClean(tester);
    handle.dispose();
  });
}
