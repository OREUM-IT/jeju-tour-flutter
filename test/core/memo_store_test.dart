// MemoStore (client/features/course/usePlaces.ts makeStore): the start of a
// load is announced after the caller's synchronous work, never in the middle
// of it. A load is started from initState, from build and from provider
// bodies; a listener in another part of the tree must not be marked while
// those widgets are building. Everything else is as before: the value changes
// at once, concurrent callers share one request, a fresh value is not fetched
// again, `force` fetches again, an error keeps the last good value.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/core/cache/memo_store.dart';

/// A fetch the test answers by hand.
class Server {
  final calls = <Completer<int>>[];
  Future<int> fetch() {
    final c = Completer<int>();
    calls.add(c);
    return c.future;
  }
}

/// What a listener saw: 'loading', 'loading(3)', '3', 'error', 'error(3)'
/// or 'empty'.
String seen(MemoState<int> s) {
  final data = s.data == null ? '' : '${s.data}';
  if (s.loading) return data.isEmpty ? 'loading' : 'loading($data)';
  if (s.error != null) return data.isEmpty ? 'error' : 'error($data)';
  return data.isEmpty ? 'empty' : data;
}

/// The widget that starts the load when it is mounted (the questionnaire).
class LoadsOnMount extends StatefulWidget {
  const LoadsOnMount({super.key, required this.store, this.inBuild = false});
  final MemoStore<int> store;

  /// Start the load from build() instead of initState().
  final bool inBuild;

  @override
  State<LoadsOnMount> createState() => _LoadsOnMountState();
}

class _LoadsOnMountState extends State<LoadsOnMount> {
  @override
  void initState() {
    super.initState();
    if (!widget.inBuild) widget.store.load();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.inBuild) widget.store.load();
    return const SizedBox.shrink();
  }
}

void main() {
  group('the start of a load', () {
    test('changes the value at once and tells the listeners after the '
        'caller, before the loaded value', () async {
      final server = Server();
      final store = MemoStore<int>(server.fetch, ttl: MemoStore.forever);
      final log = <String>[];
      store.addListener(() => log.add(seen(store.value)));

      final job = store.get();
      expect(store.value.loading, isTrue);
      expect(store.value.initialLoading, isTrue);
      expect(server.calls, hasLength(1));
      expect(log, isEmpty, reason: 'not in the middle of the caller');

      await Future<void>.value();
      expect(log, ['loading']);

      server.calls.single.complete(7);
      expect(await job, 7);
      expect(log, ['loading', '7']);
      expect(store.value.loading, isFalse);
      expect(store.isFresh, isTrue);
    });

    test(
      'is announced before the value of a fetch that answers at once',
      () async {
        final store = MemoStore<int>(() async => 7, ttl: MemoStore.forever);
        final log = <String>[];
        store.addListener(() => log.add(seen(store.value)));
        store.load();
        expect(log, isEmpty);
        await pumpEventQueue();
        expect(log, ['loading', '7']);
      },
    );

    test('is announced before the error of a fetch that fails at once; the '
        'error keeps the last good value', () async {
      var fail = false;
      final store = MemoStore<int>(
        () async => fail ? throw StateError('x') : 7,
        ttl: MemoStore.forever,
      );
      final log = <String>[];
      store.addListener(() => log.add(seen(store.value)));
      expect(await store.get(), 7);
      fail = true;
      await expectLater(store.get(force: true), throwsStateError);
      expect(log, ['loading', '7', 'loading(7)', 'error(7)']);
      expect(store.data, 7);

      // load() never throws.
      store.load(force: true);
      await pumpEventQueue();
      expect(log.sublist(4), ['loading(7)', 'error(7)']);
    });

    test(
      'is announced once to concurrent callers, who share one request',
      () async {
        final server = Server();
        final store = MemoStore<int>(server.fetch, ttl: MemoStore.forever);
        final log = <String>[];
        store.addListener(() => log.add(seen(store.value)));

        final a = store.get();
        final b = store.get();
        store.load();
        final c = store.get(force: true);
        expect(identical(a, b), isTrue);
        expect(identical(a, c), isTrue);
        await pumpEventQueue();
        expect(server.calls, hasLength(1));
        expect(log, ['loading']);

        // Still one request for a caller that arrives after the notice.
        store.load();
        final d = store.get();
        expect(identical(a, d), isTrue);
        await pumpEventQueue();
        expect(server.calls, hasLength(1));
        expect(log, ['loading']);

        server.calls.single.complete(3);
        expect(await Future.wait([a, b, c, d]), [3, 3, 3, 3]);
        expect(log, ['loading', '3']);
      },
    );

    test('a fresh value is returned without a request or a notice; force '
        'fetches again; a stale value is fetched again', () async {
      final server = Server();
      var now = DateTime(2026, 5, 1, 9);
      final store = MemoStore<int>(
        server.fetch,
        ttl: const Duration(minutes: 10),
        clock: () => now,
      );
      final log = <String>[];
      store.addListener(() => log.add(seen(store.value)));

      final first = store.get();
      server.calls.last.complete(1);
      expect(await first, 1);
      expect(log, ['loading', '1']);

      now = now.add(const Duration(minutes: 9, seconds: 59));
      expect(await store.get(), 1);
      store.load();
      await pumpEventQueue();
      expect(server.calls, hasLength(1));
      expect(log, ['loading', '1']);

      final forced = store.get(force: true);
      expect(store.value.loading, isTrue);
      expect(store.data, 1, reason: 'the last value stays while reloading');
      expect(server.calls, hasLength(2));
      await pumpEventQueue();
      expect(log, ['loading', '1', 'loading(1)']);
      server.calls.last.complete(2);
      expect(await forced, 2);
      expect(log, ['loading', '1', 'loading(1)', '2']);

      now = now.add(const Duration(minutes: 10));
      expect(store.isFresh, isFalse);
      store.load();
      expect(server.calls, hasLength(3));
      await pumpEventQueue();
      server.calls.last.complete(3);
      await pumpEventQueue();
      expect(log, ['loading', '1', 'loading(1)', '2', 'loading(2)', '3']);
    });

    test('is not announced a second time when a later state was announced '
        'first (put, invalidate)', () async {
      final server = Server();
      final store = MemoStore<int>(server.fetch, ttl: MemoStore.forever);
      final log = <String>[];
      store.addListener(() => log.add(seen(store.value)));

      store.load();
      store.put(5);
      expect(log, ['5']);
      await pumpEventQueue();
      expect(log, ['5']);

      store.invalidate();
      expect(log, ['5', 'empty']);
    });

    test('is not announced by a store disposed in the meantime', () async {
      final server = Server();
      final store = MemoStore<int>(server.fetch, ttl: MemoStore.forever);
      var told = 0;
      store.addListener(() => told++);
      store.load();
      store.dispose();
      await pumpEventQueue();
      expect(told, 0);
    });
  });

  group('a load started while widgets are building', () {
    for (final inBuild in [false, true]) {
      testWidgets('from ${inBuild ? 'build' : 'initState'}: a listener in '
          'another part of the tree is told after the build, then gets the '
          'loaded value', (tester) async {
        final server = Server();
        final store = MemoStore<int>(server.fetch, ttl: MemoStore.forever);
        addTearDown(store.dispose);
        final builds = <String>[];
        var mounted = false;
        late StateSetter show;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Column(
              children: [
                // Another widget's listener (PlacesBuilder on the 테마
                // screen under the questionnaire).
                ValueListenableBuilder<MemoState<int>>(
                  valueListenable: store,
                  builder: (context, s, _) {
                    builds.add(seen(s));
                    return Text(seen(s));
                  },
                ),
                StatefulBuilder(
                  builder: (context, setState) {
                    show = setState;
                    return mounted
                        ? LoadsOnMount(store: store, inBuild: inBuild)
                        : const SizedBox.shrink();
                  },
                ),
              ],
            ),
          ),
        );
        expect(builds, ['empty']);

        // The frame that mounts the loading widget.
        show(() => mounted = true);
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(server.calls, hasLength(1));
        expect(store.value.loading, isTrue);
        // Told after that build: the next frame shows the loading state.
        expect(builds, ['empty']);
        await tester.pump();
        expect(builds, ['empty', 'loading']);
        expect(find.text('loading'), findsOneWidget);

        server.calls.single.complete(4);
        await tester.idle();
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(builds, ['empty', 'loading', '4']);
        expect(find.text('4'), findsOneWidget);
        expect(server.calls, hasLength(1));
      });
    }

    testWidgets('a fetch that answers at once is on screen one frame after '
        'the frame that started it', (tester) async {
      final store = MemoStore<int>(() async => 4, ttl: MemoStore.forever);
      addTearDown(store.dispose);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            children: [
              ValueListenableBuilder<MemoState<int>>(
                valueListenable: store,
                builder: (context, s, _) => Text(seen(s)),
              ),
              LoadsOnMount(store: store),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      await tester.pump();
      expect(find.text('4'), findsOneWidget);
    });
  });
}
