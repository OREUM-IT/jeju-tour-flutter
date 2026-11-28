import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:jeju_tour_flutter/features/challenge/checkin.dart';
import 'package:jeju_tour_flutter/features/challenge/evidence.dart';
import 'package:jeju_tour_flutter/features/challenge/models.dart';

GeoPos _pos() => GeoPos(
  lat: 33.36,
  lon: 126.53,
  accuracy: 6,
  altitude: 1940,
  time: DateTime.now().millisecondsSinceEpoch,
);

void main() {
  tearDown(() => debugCompress = null);

  test('위치 측정 during photo processing keeps the photo (useCheckin)', () async {
    final gate = Completer<void>();
    debugCompress = (b, s, q) async {
      await gate.future;
      return Uint8List.fromList(img.encodeJpg(img.Image(width: 4, height: 4)));
    };
    final ck = CheckinController(
      locator: () async => _pos(),
      picker: () async => Uint8List.fromList([1, 2, 3]),
    );
    final photo = ck.pickPhoto();
    await Future<void>.delayed(Duration.zero);
    expect(ck.busy, isTrue);
    await ck.locate(null, demo: false);
    expect(ck.pos, isNotNull);
    gate.complete();
    await photo;
    expect(ck.photo, isNotNull);
    expect(ck.busy, isFalse);

    // clearPos (CertPage demo toggle) keeps the photo; reset clears both.
    ck.clearPos();
    expect(ck.pos, isNull);
    expect(ck.photo, isNotNull);
    ck.reset();
    expect(ck.photo, isNull);
    ck.dispose();
  });

  test('photo data URL budget stays below the 4 MB body limit', () {
    expect(maxDataUrlChars, lessThan(4 * 1024 * 1024));
    expect(dataUrlLength(3), 'data:image/jpeg;base64,'.length + 4);
    expect(dataUrlLength(3 * 1024 * 1024), greaterThan(maxDataUrlChars));
  });

  test('unreadable header: long side asked ≤ 1600 after a probe', () async {
    final asked = <int>[];
    debugCompress = (b, s, q) async {
      asked.add(s);
      // Simulates the native compressor: short side = s for a 4:3 photo.
      return Uint8List.fromList(
        img.encodeJpg(img.Image(width: (s * 4 / 3).round(), height: s)),
      );
    };
    final ev = await prepareEvidence(Uint8List.fromList(List.filled(64, 7)));
    expect(asked.last, 1200);
    final out = img.decodeJpg(ev.bytes)!;
    expect(out.width, lessThanOrEqualTo(1600));
  });
}
