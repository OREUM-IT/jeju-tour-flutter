import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/intents.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/core/cache/memo_store.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:jeju_tour_flutter/features/questionnaire/data/agent_recommendation.dart';
import 'package:jeju_tour_flutter/features/questionnaire/data/transport.dart';
import 'package:jeju_tour_flutter/features/questionnaire/ui/theme_quiz.dart';
import 'package:jeju_tour_flutter/models/course_draft.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';
import 'package:jeju_tour_flutter/theme/app_theme.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A recorded request.
class Sent {
  Sent(this.method, this.path, this.headers, this.body, this.cancel);
  final String method;
  final String path;
  final Map<String, String> headers;
  final Object? body;
  final CancelToken? cancel;
  @override
  String toString() => '$method $path ${jsonEncode(body)}';
}

typedef Handler = FutureOr<RawResponse> Function(Sent request);

/// Routes requests to [handler]; records everything in [sent].
class FakeTransport implements RawTransport {
  FakeTransport(this.handler);
  Handler handler;
  final sent = <Sent>[];

  List<Sent> to(String path, [String? method]) => [
    for (final s in sent)
      if (s.path == path && (method == null || s.method == method)) s,
  ];

  @override
  Future<RawResponse> send(
    String method,
    String path, {
    Map<String, String> headers = const {},
    Object? body,
    Duration timeout = const Duration(seconds: 15),
    CancelToken? cancel,
  }) async {
    final req = Sent(
      method,
      path,
      headers,
      body == null ? null : jsonDecode(jsonEncode(body)),
      cancel,
    );
    sent.add(req);
    final res = handler(req);
    if (cancel == null) return res;
    return Future.any([
      Future.value(res),
      cancel.whenCancelled.then<RawResponse>(
        (_) => throw const TransportException(TransportFailure.cancelled),
      ),
    ]);
  }
}

class FakeMember extends ChangeNotifier implements MemberAccess {
  FakeMember([this._owner]);
  String? _owner;
  bool _loading = false;
  @override
  String? get owner => _owner;
  @override
  bool get loading => _loading;
  set owner(String? v) {
    _owner = v;
    notifyListeners();
  }

  set loading(bool v) {
    _loading = v;
    notifyListeners();
  }

  @override
  Future<Map<String, String>> headers(String owner) async {
    if (_owner == null || _owner != owner) {
      throw ApiException('로그인 후 이용해 주세요.', status: 401);
    }
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer token-$owner',
    };
  }
}

/// Records cross-feature calls.
class FakeIntents implements AppIntents {
  final calls = <String>[];
  List<String>? loadedIds;
  CourseDraft Function(CourseDraft)? loadedPatch;

  @override
  void loadCourse(
    List<String> ids, [
    CourseDraft Function(CourseDraft)? patch,
  ]) {
    calls.add('loadCourse');
    loadedIds = ids;
    loadedPatch = patch;
  }

  @override
  void openPlaces({
    CourseCat? cat,
    bool allCats = false,
    CourseBadge? badge,
    ListBadge? listBadge,
  }) {
    calls.add('openPlaces:${cat?.name ?? (allCats ? 'all' : '')}');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls.add(invocation.memberName.toString());
    return null;
  }
}

CoursePlace testPlace(
  String id, {
  CourseCat cat = CourseCat.sea,
  int? popRank,
  String? name,
}) => CoursePlace(
  id: id,
  name: name ?? '장소 $id',
  lat: 33.4,
  lon: 126.5,
  cat: cat,
  zone: 'JC',
  popRank: popRank,
  auto: true,
);

final defaultPlaces = [
  testPlace('sea-1', popRank: 3),
  testPlace('sea-2', popRank: 1),
  testPlace('sea-3', popRank: 9),
  testPlace('sea-4', popRank: 5),
  testPlace('cafe-1', cat: CourseCat.cafe, popRank: 2),
  testPlace('cafe-2', cat: CourseCat.cafe),
  testPlace('food-1', cat: CourseCat.food, popRank: 4),
  testPlace('herit-1', cat: CourseCat.herit),
];

MemoStore<CoursePlaces> placesStore(List<CoursePlace> places) =>
    MemoStore<CoursePlaces>(
      () async => CoursePlaces(
        generated: 'test',
        count: places.length,
        byCat: const {},
        places: places,
      ),
      ttl: const Duration(hours: 1),
    );

RawResponse ok(
  Object? data, {
  int status = 200,
  Map<String, String>? headers,
}) =>
    RawResponse.json(status, {'success': true, 'data': data}, headers: headers);

RawResponse failRes(int status, [String? code, Map<String, String>? headers]) =>
    RawResponse.json(status, {
      'success': false,
      'code': ?code,
      'message': 'x',
    }, headers: headers);

class Harness {
  Harness({
    String? owner,
    Handler? handler,
    List<CoursePlace>? places,
    this.prefs = const {},
  }) : member = FakeMember(owner),
       transport = FakeTransport(handler ?? defaultHandler),
       places = places ?? defaultPlaces;

  final FakeMember member;
  final FakeTransport transport;
  final List<CoursePlace> places;
  final Map<String, Object> prefs;
  final intents = FakeIntents();
  late SharedPreferences preferences;

  static RawResponse defaultHandler(Sent r) => switch (r.path) {
    '/agent/status' => ok({'enabled': true, 'configured': true}),
    '/member/questionnaire' => ok(null),
    '/member/agent-recommendations' => ok(const []),
    _ => failRes(404),
  };

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    double width = 360,
    double height = 1600,
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(prefs);
    preferences = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          questionnaireTransportProvider.overrideWithValue(transport),
          questionnaireMemberProvider.overrideWithValue(member),
          questionnairePlacesProvider.overrideWithValue(placesStore(places)),
          agentClientProvider.overrideWithValue(
            AgentClient(member, transport, pause: (_, _) async {}),
          ),
          appIntentsProvider.overrideWithValue(intents),
        ],
        child: MaterialApp(
          theme: buildOreumTheme(ThemeChoice.orange),
          home: Scaffold(body: child),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  /// The quiz in a scroll view like the modal body.
  Future<void> pumpQuiz(
    WidgetTester tester, {
    double width = 360,
    double height = 1600,
    VoidCallback? onClose,
    bool web = true,
    DateTime Function()? clock,
  }) => pump(
    tester,
    SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: ThemeQuiz(isWeb: web, onClose: onClose ?? () {}, clock: clock),
    ),
    width: width,
    height: height,
  );
}

/// Taps the widget found by [finder] after scrolling it into view.
Future<void> tapIt(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
  await tester.pump();
}
