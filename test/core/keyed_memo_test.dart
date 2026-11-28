import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/core/cache/memo_store.dart';

void main() {
  test(
    'a failed read reaches only its caller (no unhandled zone error)',
    () async {
      final uncaught = <Object>[];
      final caught = <Object>[];
      await runZonedGuarded(() async {
        final memo = KeyedMemo<int>(
          (k) async => throw StateError('boom'),
          ttl: const Duration(minutes: 1),
        );
        await memo.read('a').then<void>((_) {}, onError: caught.add);
        // The pending entry is gone: a retry fetches again.
        await memo.read('a').then<void>((_) {}, onError: caught.add);
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }, (e, _) => uncaught.add(e));
      expect(caught, hasLength(2));
      expect(uncaught, isEmpty);
    },
  );
}
