// The native jars for the two guest cookies: oreum_community_guest_v1, which
// the server issues (src/community.ts), and oreum_record_owner_v1, whose
// token the device makes itself as the web's Capacitor app does
// (client/lib/app-guest.ts; the server reads any 43-character value,
// src/record-access.ts ownerToken). Set-Cookie strings are written the way
// Express serialises them (Max-Age, Path, Expires with its comma, HttpOnly,
// Secure, SameSite) and the way package:http joins several of them (a comma).
import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/core/api/cookie_jar.dart';

String setCookie(String name, String value, {String path = '/api'}) =>
    '$name=$value; Max-Age=31536000; Path=$path; '
    'Expires=Wed, 08 Dec 2027 03:00:00 GMT; HttpOnly; Secure; SameSite=Lax';

String ownerCookie(String token) =>
    setCookie(RecordOwnerCookieJar.cookieName, token);
String communityCookie(String token) =>
    setCookie(CommunityCookieJar.cookieName, token, path: '/api/community');

/// 32 random bytes as base64url are 43 characters of [A-Za-z0-9_-].
final tokenA = 'kZ3_x-${'A' * 37}';
final tokenB = 'B' * 43;

const ownerKey = 'oreum-record-owner-cookie';
const communityKey = 'oreum-community-guest-cookie';

/// The server's TOKEN rule (src/record-access.ts).
final tokenRule = RegExp(r'^[A-Za-z0-9_-]{43}$');

/// A `Random` that hands out [bytes] in order.
class _Bytes implements Random {
  _Bytes(this.bytes);
  final List<int> bytes;
  var _i = 0;
  @override
  int nextInt(int max) {
    expect(max, 256);
    return bytes[_i++];
  }

  @override
  bool nextBool() => throw UnimplementedError();
  @override
  double nextDouble() => throw UnimplementedError();
}

/// Counts what the jar does to the storage. [failRead] / [failWrite] make
/// every call throw while they are set, as a locked Keychain does;
/// [failNextReads] makes only that many reads throw (a Keychain that is not
/// ready for a moment).
class _Storage implements SecretStorage {
  _Storage([Map<String, String>? values]) : values = values ?? {};
  final Map<String, String> values;
  var failRead = false, failWrite = false;
  var failNextReads = 0;
  var reads = 0, writes = 0, deletes = 0;

  /// When set, a read answers only once it completes.
  Completer<void>? gate;

  @override
  Future<String?> read(String key) async {
    reads++;
    await gate?.future;
    if (failRead) throw StateError('could not read');
    if (failNextReads > 0) {
      failNextReads--;
      throw StateError('could not read');
    }
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async {
    writes++;
    if (failWrite) throw StateError('could not write');
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    deletes++;
    if (failWrite) throw StateError('could not write');
    values.remove(key);
  }
}

/// Stands in for the wait between two tries of the first read: it records
/// what was asked for and ends at once, so no test waits in real time.
class _Pauses {
  final asked = <Duration>[];
  Future<void> call(Duration wait) async => asked.add(wait);
}

/// The time the later reads are spaced by, moved by the test.
class _Clock {
  var now = DateTime.utc(2026, 12, 8, 9);
  DateTime call() => now;
  void pass(Duration time) => now = now.add(time);
}

const pause200 = Duration(milliseconds: 200);

/// The shape of SecureSecretStorage: `read` turns an error into null (other
/// code relies on that), `readOrThrow` lets the jar see it.
class _CheckedStorage extends _Storage implements CheckedSecretStorage {
  _CheckedStorage([super.values]);
  @override
  Future<String?> readOrThrow(String key) => super.read(key);
  @override
  Future<String?> read(String key) async {
    try {
      return await readOrThrow(key);
    } catch (_) {
      return null;
    }
  }
}

void main() {
  test('the record-owner cookie is the one the server names', () {
    expect(RecordOwnerCookieJar.cookieName, 'oreum_record_owner_v1');
    expect(RecordOwnerCookieJar().name, 'oreum_record_owner_v1');
    expect(CommunityCookieJar.cookieName, 'oreum_community_guest_v1');
  });

  test('record-owner jar: on a device that stores nothing the token is made '
      'here, stored, and the same from then on', () async {
    final storage = _Storage();
    final jar = RecordOwnerCookieJar(storage: storage);
    final made = await jar.token();
    // 32 random bytes as base64url without padding (app-guest.ts
    // newGuestToken): a value the server reads as a token.
    expect(made, matches(tokenRule));
    expect(storage.values, {ownerKey: made});
    expect(await jar.token(), made);
    expect(await jar.cookieHeader(), 'oreum_record_owner_v1=$made');
    expect(storage.reads, 1);
    expect(storage.writes, 1);

    // A new jar (the next app start) reads the stored token.
    final next = RecordOwnerCookieJar(storage: storage);
    expect(await next.token(), made);
    expect(storage.writes, 1);
    // Another device makes another one.
    final other = await RecordOwnerCookieJar(storage: _Storage()).token();
    expect(other, matches(tokenRule));
    expect(other, isNot(made));
  });

  test('the token is the 32 bytes as base64url without padding', () {
    expect(
      RecordOwnerCookieJar.newToken(_Bytes([for (var i = 0; i < 32; i++) i])),
      'AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8',
    );
    expect(
      RecordOwnerCookieJar.newToken(_Bytes(List.filled(32, 255))),
      '${'_' * 42}8',
    );
    // '-' and '_' in place of '+' and '/'.
    expect(
      RecordOwnerCookieJar.newToken(
        _Bytes([for (var i = 0; i < 32; i++) (i * 37 + 251) % 256]),
      ),
      '-yBFao-02f4jSG2St9wBJktwlbrfBClOc5i94gcsUXY',
    );
    expect(RecordOwnerCookieJar.newToken(), matches(tokenRule));
    expect(
      RecordOwnerCookieJar.newToken(),
      isNot(RecordOwnerCookieJar.newToken()),
    );
  });

  test('the jar makes its token with the Random it is given', () async {
    final storage = MemorySecretStorage();
    final jar = RecordOwnerCookieJar(
      storage: storage,
      random: _Bytes([for (var i = 0; i < 32; i++) i]),
    );
    expect(await jar.token(), 'AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8');
    expect(storage.values, {
      ownerKey: 'AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8',
    });
  });

  test('first callers that ask together get the same token: one read, one '
      'write', () async {
    final storage = _Storage()..gate = Completer<void>();
    final jar = RecordOwnerCookieJar(storage: storage);
    final asked = [jar.token(), jar.cookieHeader(), jar.token(), jar.token()];
    await pumpEventQueue();
    expect(storage.writes, 0);
    storage.gate!.complete();
    final got = await Future.wait(asked);
    expect(got[0], matches(tokenRule));
    expect(got[1], 'oreum_record_owner_v1=${got[0]}');
    expect(got[2], got[0]);
    expect(got[3], got[0]);
    expect(storage.reads, 1);
    expect(storage.writes, 1);
    expect(storage.values, {ownerKey: got[0]});
  });

  test('a stored token is used as it is, and a stored value that is not a '
      'token is replaced', () async {
    final storage = _Storage({ownerKey: tokenA});
    expect(await RecordOwnerCookieJar(storage: storage).token(), tokenA);
    expect(storage.writes, 0);

    final tampered = _Storage({ownerKey: 'not-a-token'});
    final made = await RecordOwnerCookieJar(storage: tampered).token();
    expect(made, matches(tokenRule));
    expect(tampered.values, {ownerKey: made});
  });

  test('the read is tried three times, 200 ms apart, and later reads are at '
      'least 30 s apart', () {
    expect(GuestTokenCookieJar.readTries, 3);
    expect(GuestTokenCookieJar.readPause, pause200);
    expect(GuestTokenCookieJar.rereadEvery, const Duration(seconds: 30));
  });

  final kinds = <(String, _Storage Function())>[
    ('a storage that tells an error from an empty one', _CheckedStorage.new),
    ('a storage whose read throws', _Storage.new),
  ];

  group('a storage read that fails for a moment is tried again before the '
      'jar gives anything out', () {
    for (final (kind, make) in kinds) {
      for (final failures in [1, 2]) {
        test('record-owner jar, $kind: $failures failed read(s), then the '
            'stored token is the one of this run — no write, no '
            'delete', () async {
          final storage = make()
            ..values[ownerKey] = tokenA
            ..failNextReads = failures;
          final pauses = _Pauses();
          final jar = RecordOwnerCookieJar(
            storage: storage,
            pause: pauses.call,
          );
          expect(await jar.token(), tokenA);
          expect(await jar.cookieHeader(), 'oreum_record_owner_v1=$tokenA');
          expect(storage.reads, failures + 1);
          expect(pauses.asked, List.filled(failures, pause200));
          expect(storage.writes, 0);
          expect(storage.deletes, 0);
          expect(storage.values, {ownerKey: tokenA});
        });
      }

      test('community jar, $kind: one failed read, then the stored token is '
          'sent', () async {
        final storage = make()
          ..values[communityKey] = tokenA
          ..failNextReads = 1;
        final pauses = _Pauses();
        final jar = CommunityCookieJar(storage: storage, pause: pauses.call);
        expect(await jar.cookieHeader(), 'oreum_community_guest_v1=$tokenA');
        expect(storage.reads, 2);
        expect(pauses.asked, [pause200]);
        expect(storage.writes, 0);
        expect(storage.deletes, 0);
        // The storage was read: what the server sends now is stored as usual.
        await jar.absorb(communityCookie(tokenB));
        expect(storage.values, {communityKey: tokenB});
      });

      test('record-owner jar, $kind: nothing stored and one failed read — '
          'the token made is written, and the next start reads it', () async {
        final storage = make()..failNextReads = 1;
        final pauses = _Pauses();
        final jar = RecordOwnerCookieJar(storage: storage, pause: pauses.call);
        final made = await jar.token();
        expect(made, matches(tokenRule));
        expect(storage.reads, 2);
        expect(pauses.asked, [pause200]);
        expect(storage.writes, 1);
        expect(storage.values, {ownerKey: made});

        final next = RecordOwnerCookieJar(storage: storage, pause: pauses.call);
        expect(await next.token(), made);
        expect(storage.writes, 1);
        expect(pauses.asked, [pause200]);
      });
    }

    test('a read that succeeds at once is one read and no pause', () async {
      final storage = _CheckedStorage({ownerKey: tokenA});
      final pauses = _Pauses();
      final jar = RecordOwnerCookieJar(storage: storage, pause: pauses.call);
      expect(await jar.token(), tokenA);
      expect(await jar.token(), tokenA);
      expect(storage.reads, 1);
      expect(pauses.asked, isEmpty);
    });

    test('callers that ask together share the one load and its tries; an '
        'answer absorbed meanwhile waits for it too', () async {
      final storage = _CheckedStorage({ownerKey: tokenA})
        ..gate = Completer<void>()
        ..failNextReads = 2;
      final pauses = _Pauses();
      final jar = RecordOwnerCookieJar(storage: storage, pause: pauses.call);
      final asked = [jar.token(), jar.cookieHeader(), jar.token()];
      final taken = jar.absorb(ownerCookie(tokenB), sent: null);
      await pumpEventQueue();
      expect(storage.reads, 1);
      storage.gate!.complete();
      expect(await Future.wait(asked), [
        tokenA,
        'oreum_record_owner_v1=$tokenA',
        tokenA,
      ]);
      await taken;
      expect(storage.reads, 3);
      expect(pauses.asked, [pause200, pause200]);
      // The server's token answered a request that did not carry the stored
      // one: it is dropped.
      expect(await jar.token(), tokenA);
      expect(storage.writes, 0);
      expect(storage.deletes, 0);
    });
  });

  group('a storage read that fails every time does not cost the device its '
      'identity', () {
    for (final (kind, make) in kinds) {
      test('record-owner jar, $kind: one token in memory for this run; the '
          'stored one is neither overwritten nor deleted', () async {
        final storage = make()
          ..values[ownerKey] = tokenA
          ..failRead = true;
        final pauses = _Pauses();
        final clock = _Clock();
        final jar = RecordOwnerCookieJar(
          storage: storage,
          pause: pauses.call,
          clock: clock.call,
        );
        final run = await jar.token();
        expect(run, matches(tokenRule));
        expect(run, isNot(tokenA));
        // Three tries, two pauses, and only then a token of its own.
        expect(storage.reads, 3);
        expect(pauses.asked, [pause200, pause200]);
        // The storage works again right after: this run still keeps its token
        // (a second identity in the middle of a run would orphan what was
        // written with the first).
        storage.failRead = false;
        expect(await jar.token(), run);
        expect(await jar.cookieHeader(), 'oreum_record_owner_v1=$run');
        // A token from the server and a clear stay in memory too.
        await jar.absorb(ownerCookie(tokenB), sent: run);
        expect(await jar.token(), tokenB);
        await jar.clear();
        final again = await jar.token();
        expect(again, matches(tokenRule));
        expect(again, isNot(tokenB));
        await pumpEventQueue();
        expect(storage.values, {ownerKey: tokenA});
        expect(storage.writes, 0);
        expect(storage.deletes, 0);
        expect(storage.reads, 3);

        // The next start reads the identity the device always had.
        final next = RecordOwnerCookieJar(storage: storage);
        expect(await next.cookieHeader(), 'oreum_record_owner_v1=$tokenA');
      });

      test('community jar, $kind: what the server sends is kept in memory '
          'for this run; the stored token stays', () async {
        final storage = make()
          ..values[communityKey] = tokenA
          ..failRead = true;
        final pauses = _Pauses();
        final clock = _Clock();
        final jar = CommunityCookieJar(
          storage: storage,
          pause: pauses.call,
          clock: clock.call,
        );
        // Nothing to send: the server issues a token in its answer.
        expect(await jar.token(), isNull);
        expect(storage.reads, 3);
        expect(pauses.asked, [pause200, pause200]);
        storage.failRead = false;
        await jar.absorb(communityCookie(tokenB));
        expect(await jar.cookieHeader(), 'oreum_community_guest_v1=$tokenB');
        await jar.absorb(
          'oreum_community_guest_v1=; Max-Age=0; Path=/api/community',
        );
        expect(await jar.token(), isNull);
        await pumpEventQueue();
        expect(storage.values, {communityKey: tokenA});
        expect(storage.writes, 0);
        expect(storage.deletes, 0);
        expect(storage.reads, 3);

        final next = CommunityCookieJar(storage: storage);
        expect(await next.cookieHeader(), 'oreum_community_guest_v1=$tokenA');
      });
    }

    test('an answer absorbed while the read is still running waits for it '
        'and is not written over the stored token', () async {
      final storage = _CheckedStorage({ownerKey: tokenA, communityKey: tokenA})
        ..gate = Completer<void>()
        ..failRead = true;
      final pauses = _Pauses();
      final owner = RecordOwnerCookieJar(storage: storage, pause: pauses.call);
      final community = CommunityCookieJar(
        storage: storage,
        pause: pauses.call,
      );
      final taken = Future.wait([
        owner.absorb(ownerCookie(tokenB)),
        community.absorb(communityCookie(tokenB)),
      ]);
      await pumpEventQueue();
      expect(storage.writes, 0);
      storage.gate!.complete();
      await taken;
      expect(await owner.token(), tokenB);
      expect(await community.token(), tokenB);
      expect(storage.values, {ownerKey: tokenA, communityKey: tokenA});
      expect(storage.writes, 0);
    });

    test('SecureSecretStorage: readOrThrow lets a platform error through, '
        'read still answers null, and the default jars leave the plugin '
        'alone after it', () async {
      final calls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
            (call) async {
              calls.add(call.method);
              if (call.method == 'read') {
                throw PlatformException(code: '-25308', message: 'locked');
              }
              return null;
            },
          );
      final storage = SecureSecretStorage();
      await expectLater(
        storage.readOrThrow(ownerKey),
        throwsA(isA<PlatformException>()),
      );
      expect(await storage.read(ownerKey), isNull);
      calls.clear();

      final pauses = _Pauses();
      final owner = RecordOwnerCookieJar(pause: pauses.call);
      final run = await owner.token();
      expect(run, matches(tokenRule));
      expect(await owner.token(), run);
      final community = CommunityCookieJar(pause: pauses.call);
      await community.absorb(communityCookie(tokenB));
      expect(await community.token(), tokenB);
      await community.clear();
      // Three tries per jar; no write, no delete.
      expect(calls, List.filled(6, 'read'));
      expect(pauses.asked, List.filled(4, pause200));
    });
  });

  group('while the jar works in memory the storage is asked again later, '
      'in the background', () {
    /// A jar whose three first reads failed, with the token of this run.
    Future<(RecordOwnerCookieJar, String)> memoryOnly(
      _Storage storage,
      _Clock clock,
    ) async {
      storage.failRead = true;
      final jar = RecordOwnerCookieJar(
        storage: storage,
        pause: _Pauses().call,
        clock: clock.call,
      );
      final run = await jar.token();
      expect(storage.reads, 3);
      storage.failRead = false;
      return (jar, run);
    }

    for (final (kind, make) in kinds) {
      test('$kind, nothing stored: the token of this run is written 30 s '
          'later, no request waits for it, and the next start is the same '
          'author', () async {
        final storage = make();
        final clock = _Clock();
        final (jar, run) = await memoryOnly(storage, clock);

        // Not before 30 s have passed.
        clock.pass(const Duration(seconds: 29));
        expect(await jar.token(), run);
        await pumpEventQueue();
        expect(storage.reads, 3);
        expect(storage.values, isEmpty);

        // The caller has its token while the read is still running.
        clock.pass(const Duration(seconds: 1));
        storage.gate = Completer<void>();
        expect(await jar.token(), run);
        expect(await jar.cookieHeader(), 'oreum_record_owner_v1=$run');
        await pumpEventQueue();
        expect(storage.reads, 4);
        expect(storage.writes, 0);
        storage.gate!.complete();
        await pumpEventQueue();
        expect(storage.values, {ownerKey: run});
        expect(storage.writes, 1);
        expect(storage.deletes, 0);

        // The jar writes as usual again and does not ask a third time.
        clock.pass(const Duration(minutes: 5));
        expect(await jar.token(), run);
        await pumpEventQueue();
        expect(storage.reads, 4);
        expect(storage.writes, 1);
        final next = RecordOwnerCookieJar(storage: storage);
        expect(await next.token(), run);
        await jar.absorb(ownerCookie(tokenB), sent: run);
        expect(storage.values, {ownerKey: tokenB});
      });

      test('$kind, a token is stored: this run keeps its own to the end, '
          'nothing is written, and the storage is not asked again', () async {
        final storage = make()..values[ownerKey] = tokenA;
        final clock = _Clock();
        final (jar, run) = await memoryOnly(storage, clock);
        expect(run, isNot(tokenA));

        clock.pass(const Duration(seconds: 30));
        expect(await jar.token(), run);
        await pumpEventQueue();
        expect(storage.reads, 4);
        expect(await jar.token(), run);

        clock.pass(const Duration(minutes: 10));
        expect(await jar.token(), run);
        await pumpEventQueue();
        expect(storage.reads, 4);
        // Still in memory only: a server token and a clear leave the stored
        // identity alone.
        await jar.absorb(ownerCookie(tokenB), sent: run);
        expect(await jar.token(), tokenB);
        await jar.clear();
        expect(storage.values, {ownerKey: tokenA});
        expect(storage.writes, 0);
        expect(storage.deletes, 0);

        final next = RecordOwnerCookieJar(storage: storage);
        expect(await next.token(), tokenA);
      });
    }

    test('a later read that fails too is tried again 30 s after it, one '
        'read at a time', () async {
      final storage = _CheckedStorage();
      final clock = _Clock();
      final (jar, run) = await memoryOnly(storage, clock);

      storage
        ..failRead = true
        ..gate = Completer<void>();
      clock.pass(const Duration(seconds: 30));
      expect(await jar.token(), run);
      // While that read is running no second one is started.
      clock.pass(const Duration(seconds: 45));
      expect(await jar.token(), run);
      await pumpEventQueue();
      expect(storage.reads, 4);
      storage.gate!.complete();
      storage.gate = null;
      await pumpEventQueue();
      // It failed, 45 s after it was started: the next call asks again.
      expect(await jar.token(), run);
      await pumpEventQueue();
      expect(storage.reads, 5);
      expect(storage.writes, 0);

      // The storage works again, but 10 s after a read it is not asked.
      storage.failRead = false;
      clock.pass(const Duration(seconds: 10));
      expect(await jar.token(), run);
      await pumpEventQueue();
      expect(storage.reads, 5);

      clock.pass(const Duration(seconds: 20));
      expect(await jar.token(), run);
      await pumpEventQueue();
      expect(storage.reads, 6);
      expect(storage.values, {ownerKey: run});
      expect(storage.writes, 1);
    });

    test('a token taken while the later read is running is the one '
        'written', () async {
      final storage = _CheckedStorage();
      final clock = _Clock();
      final (jar, run) = await memoryOnly(storage, clock);

      clock.pass(const Duration(seconds: 30));
      storage.gate = Completer<void>();
      expect(await jar.token(), run);
      await jar.absorb(ownerCookie(tokenB), sent: run);
      expect(storage.writes, 0);
      storage.gate!.complete();
      await pumpEventQueue();
      expect(await jar.token(), tokenB);
      expect(storage.values, {ownerKey: tokenB});
      expect(storage.writes, 1);
    });

    test('a later write that fails leaves the token in memory for this '
        'run', () async {
      final storage = _CheckedStorage();
      final clock = _Clock();
      final (jar, run) = await memoryOnly(storage, clock);

      storage.failWrite = true;
      clock.pass(const Duration(seconds: 30));
      expect(await jar.token(), run);
      await pumpEventQueue();
      expect(storage.writes, 1);
      expect(storage.values, isEmpty);
      expect(await jar.token(), run);
    });

    test('a stored value that is not a token counts as none: it is replaced '
        'by the token of this run', () async {
      final storage = _CheckedStorage({ownerKey: 'not-a-token'});
      final clock = _Clock();
      final (jar, run) = await memoryOnly(storage, clock);

      clock.pass(const Duration(seconds: 30));
      expect(await jar.token(), run);
      await pumpEventQueue();
      expect(storage.values, {ownerKey: run});
    });

    test('community jar: a token the server sent meanwhile is written when '
        'none is stored; with none held the jar just stores again; a stored '
        'token is left alone', () async {
      Future<CommunityCookieJar> failed(_Storage storage, _Clock clock) async {
        storage.failRead = true;
        final jar = CommunityCookieJar(
          storage: storage,
          pause: _Pauses().call,
          clock: clock.call,
        );
        expect(await jar.token(), isNull);
        storage.failRead = false;
        return jar;
      }

      // Holds the server's token, nothing stored.
      var storage = _CheckedStorage();
      var clock = _Clock();
      var jar = await failed(storage, clock);
      await jar.absorb(communityCookie(tokenB));
      expect(storage.values, isEmpty);
      clock.pass(const Duration(seconds: 30));
      expect(await jar.token(), tokenB);
      await pumpEventQueue();
      expect(storage.values, {communityKey: tokenB});

      // Holds none, nothing stored: the next token from the server is
      // stored.
      storage = _CheckedStorage();
      clock = _Clock();
      jar = await failed(storage, clock);
      clock.pass(const Duration(seconds: 30));
      expect(await jar.token(), isNull);
      await pumpEventQueue();
      expect(storage.reads, 4);
      expect(storage.writes, 0);
      await jar.absorb(communityCookie(tokenB));
      expect(storage.values, {communityKey: tokenB});

      // A token is stored: this run does not take it over and does not
      // replace it.
      storage = _CheckedStorage({communityKey: tokenA});
      clock = _Clock();
      jar = await failed(storage, clock);
      clock.pass(const Duration(seconds: 30));
      expect(await jar.token(), isNull);
      await pumpEventQueue();
      expect(await jar.token(), isNull);
      await jar.absorb(communityCookie(tokenB));
      expect(await jar.token(), tokenB);
      expect(storage.values, {communityKey: tokenA});
      expect(storage.writes, 0);
    });
  });

  test('a storage that cannot be written: the token made is used for this '
      'run', () async {
    final storage = _Storage()..failWrite = true;
    final jar = RecordOwnerCookieJar(storage: storage);
    final run = await jar.token();
    expect(run, matches(tokenRule));
    expect(await jar.token(), run);
    await jar.absorb(ownerCookie(tokenB), sent: run);
    expect(await jar.token(), tokenB);
    await jar.clear();
    expect(storage.values, isEmpty);
    final community = CommunityCookieJar(storage: storage);
    await community.absorb(communityCookie(tokenA));
    expect(await community.token(), tokenA);
  });

  test('record-owner jar: a token the server sends to a jar that holds none '
      'is kept and read back from storage', () async {
    final storage = MemorySecretStorage();
    final jar = RecordOwnerCookieJar(storage: storage);
    await jar.absorb(ownerCookie(tokenA));
    expect(await jar.token(), tokenA);
    expect(await jar.cookieHeader(), 'oreum_record_owner_v1=$tokenA');
    expect(storage.values, {ownerKey: tokenA});

    // A new jar (the next app start) reads the stored token.
    final next = RecordOwnerCookieJar(storage: storage);
    expect(await next.cookieHeader(), 'oreum_record_owner_v1=$tokenA');
  });

  test('Max-Age=0 or an empty value clears the record-owner token', () async {
    for (final clearing in [
      'oreum_record_owner_v1=$tokenA; Max-Age=0; Path=/api',
      'oreum_record_owner_v1=; Path=/api; Expires=Thu, 01 Jan 1970 00:00:00 GMT',
    ]) {
      final storage = MemorySecretStorage();
      final jar = RecordOwnerCookieJar(storage: storage);
      await jar.absorb(ownerCookie(tokenA));
      expect(storage.values, isNotEmpty);
      await jar.absorb(clearing, sent: tokenA);
      expect(storage.values, isEmpty, reason: clearing);
      // The next request goes out with a token made here.
      final made = await jar.token();
      expect(made, matches(tokenRule), reason: clearing);
      expect(made, isNot(tokenA), reason: clearing);
      expect(storage.values, {ownerKey: made}, reason: clearing);
    }
  });

  test(
    'a value that is not a 43-character base64url token is ignored',
    () async {
      final storage = MemorySecretStorage();
      final jar = RecordOwnerCookieJar(storage: storage);
      for (final bad in [
        'A' * 42,
        'A' * 44,
        '${'A' * 42}+',
        '${'A' * 42}/',
        '${'A' * 21} ${'A' * 21}',
      ]) {
        await jar.absorb(ownerCookie(bad));
        expect(storage.values, isEmpty, reason: bad);
      }
      // … and does not disturb a token already held.
      await jar.absorb(ownerCookie(tokenA));
      await jar.absorb(ownerCookie('short'), sent: tokenA);
      expect(await jar.token(), tokenA);
      // A stored value that is not a token is not sent either.
      final tampered = MemorySecretStorage()
        ..values['oreum-community-guest-cookie'] = 'not-a-token';
      expect(await CommunityCookieJar(storage: tampered).token(), isNull);
    },
  );

  test(
    'headers without the cookie, or for another cookie, change nothing',
    () async {
      final storage = MemorySecretStorage();
      final jar = RecordOwnerCookieJar(storage: storage);
      await jar.absorb(null);
      await jar.absorb('');
      await jar.absorb(communityCookie(tokenB));
      // The name inside another cookie's value is not this cookie.
      await jar.absorb('other=oreum_record_owner_v1=$tokenB; Path=/api');
      await jar.absorb('x_oreum_record_owner_v1=$tokenB; Path=/api');
      expect(storage.values, isEmpty);
    },
  );

  test(
    'one comma-joined Set-Cookie with both cookies fills both jars, either order',
    () async {
      for (final joined in [
        '${communityCookie(tokenB)},${ownerCookie(tokenA)}',
        '${ownerCookie(tokenA)}, ${communityCookie(tokenB)}',
      ]) {
        final storage = MemorySecretStorage();
        final owner = RecordOwnerCookieJar(storage: storage);
        final community = CommunityCookieJar(storage: storage);
        await owner.absorb(joined);
        await community.absorb(joined);
        expect(await owner.token(), tokenA, reason: joined);
        expect(await community.token(), tokenB, reason: joined);
        // Each under its own storage key.
        expect(storage.values, {
          'oreum-record-owner-cookie': tokenA,
          'oreum-community-guest-cookie': tokenB,
        });
      }
    },
  );

  test(
    'clearing one cookie in a joined header leaves the other one alone',
    () async {
      final storage = MemorySecretStorage();
      final owner = RecordOwnerCookieJar(storage: storage);
      final community = CommunityCookieJar(storage: storage);
      await owner.absorb(ownerCookie(tokenA));
      await community.absorb(communityCookie(tokenB));
      final joined =
          'oreum_community_guest_v1=; Max-Age=0; Path=/api/community,'
          '${ownerCookie(tokenA)}';
      await owner.absorb(joined, sent: tokenA);
      await community.absorb(joined);
      expect(await owner.token(), tokenA);
      expect(await community.token(), isNull);
    },
  );

  test(
    'a late answer to a request sent without a token does not replace the held one',
    () async {
      final storage = MemorySecretStorage();
      final jar = RecordOwnerCookieJar(storage: storage);
      // Two requests left without a cookie; the server minted one for each.
      await jar.absorb(ownerCookie(tokenA));
      await jar.absorb(ownerCookie(tokenB));
      expect(await jar.token(), tokenA);
      // The server answering a request that carried the held token may
      // replace it.
      await jar.absorb(ownerCookie(tokenB), sent: tokenA);
      expect(await jar.token(), tokenB);
      // After a clear the next minted token is taken again.
      await jar.clear();
      expect(storage.values, isEmpty);
      await jar.absorb(ownerCookie(tokenA), sent: tokenB);
      expect(await jar.token(), tokenA);
    },
  );

  test('the community jar still takes the newest token it is given', () async {
    final storage = MemorySecretStorage();
    final jar = CommunityCookieJar(storage: storage);
    await jar.absorb(communityCookie(tokenA));
    await jar.absorb(communityCookie(tokenB));
    expect(await jar.cookieHeader(), 'oreum_community_guest_v1=$tokenB');
    expect(storage.values, {'oreum-community-guest-cookie': tokenB});
    await jar.clear();
    expect(storage.values, isEmpty);
  });

  test(
    'without a storage argument the jar keeps its token in secure storage',
    () async {
      // flutter_test_config.dart backs the plugin with an in-memory map.
      await RecordOwnerCookieJar().absorb(ownerCookie(tokenA));
      expect(await RecordOwnerCookieJar().token(), tokenA);
      expect(
        await SecureSecretStorage().read('oreum-record-owner-cookie'),
        tokenA,
      );
      expect(
        await SecureSecretStorage().read('oreum-community-guest-cookie'),
        isNull,
      );
      expect(await CommunityCookieJar().token(), isNull);
      // A token made on the device goes to secure storage as well.
      await RecordOwnerCookieJar().clear();
      final made = await RecordOwnerCookieJar().token();
      expect(made, matches(tokenRule));
      expect(
        await SecureSecretStorage().readOrThrow('oreum-record-owner-cookie'),
        made,
      );
      expect(await RecordOwnerCookieJar().token(), made);
    },
  );
}
