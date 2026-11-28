import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/challenge/evidence.dart';
import 'package:jeju_tour_flutter/features/challenge/hall_of_fame.dart';
import 'package:jeju_tour_flutter/features/challenge/nickname.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('challengeNick (src/shared/nickname.ts vectors from node)', () {
    final vectors = <(Object?, String)>[
      ('abcdefghijklmnopqrstuvwxy', 'abcdefghijklmnopqrst'),
      ('가나다라마바사아자차카타파하가나다라마바사아자', '가나다라마바사아자차카타파하가나다라마바'),
      ('  한라지기  ', '한라지기'),
      ('${'a' * 19}😀', 'a' * 19),
      ('${'a' * 18}😀b', '${'a' * 18}😀'),
      ('a\uD800b', 'ab'),
      ('\uDC00x', 'x'),
      ('😀' * 11, '😀' * 10),
      ('   ${'b' * 22}', 'b' * 20),
      ('　공백　', '공백'),
      (null, ''),
      (0, ''),
      ('naïve 이름 🏔️ with emoji', 'naïve 이름 🏔️ with em'),
    ];
    for (final (input, want) in vectors) {
      test('${input.runtimeType} $input', () {
        expect(challengeNick(input), want);
        expect(challengeNick(input).length <= challengeNickMax, isTrue);
      });
    }
  });

  test(
    'Utf16LengthFormatter keeps 20 UTF-16 units and never splits an emoji',
    () {
      const f = Utf16LengthFormatter();
      TextEditingValue type(String s) => f.formatEditUpdate(
        TextEditingValue.empty,
        TextEditingValue(
          text: s,
          selection: TextSelection.collapsed(offset: s.length),
        ),
      );
      expect(type('a' * 25).text, 'a' * 20);
      expect(type('${'a' * 19}😀').text, 'a' * 19);
      expect(type('${'a' * 18}😀').text, '${'a' * 18}😀');
    },
  );

  test(
    'peak-nick is shared and migrates oreum.flutter.nickname once',
    () async {
      SharedPreferences.setMockInitialValues({
        'oreum.flutter.nickname': '  아주아주긴닉네임을예전에서른자까지저장했던사람입니다  ',
      });
      final prefs = await SharedPreferences.getInstance();
      final s = PeakNickStore(prefs);
      expect(s.value, '아주아주긴닉네임을예전에서른자까지저장했');
      expect(prefs.getString('peak-nick'), s.value);
      expect(prefs.getString('oreum.flutter.nickname'), isNull);
      s.set('백록');
      expect(PeakNickStore(prefs).value, '백록');
    },
  );

  test('peak-nick wins over the legacy key', () async {
    SharedPreferences.setMockInitialValues({
      'peak-nick': '한라',
      'oreum.flutter.nickname': '옛이름',
    });
    expect(PeakNickStore(await SharedPreferences.getInstance()).value, '한라');
  });

  group('parseExif', () {
    test('reads DateTimeOriginal and GPS from a hand-built JPEG', () {
      final jpg = _jpegWithExif();
      final e = parseExif(jpg)!;
      expect(e.dateTime, '2026:10:12 09:30:00');
      expect(e.lat, closeTo(33 + 21 / 60 + 39.3 / 3600, 1e-9));
      expect(e.lon, closeTo(-(126 + 32 / 60 + 8.4 / 3600), 1e-9));
    });
    test('non-JPEG → null', () {
      expect(parseExif(Uint8List.fromList([0x89, 0x50, 0x4e, 0x47])), isNull);
    });
  });

  test('hall ranking: stages, then altitude, then last-stage time', () {
    final ranked = rankHall(hallSample.reversed.toList());
    expect(ranked.map((e) => e.nickname).toList(), [
      '한라지기',
      '백록',
      '올레꾼',
      '윗세바람',
      '돌오름',
    ]);
    expect(timeGap(ranked[0], ranked[1]), 36);
    expect(remainM(ranked[2]), 247);
  });
}

/// A minimal big-endian EXIF JPEG: IFD0 → ExifIFD(0x9003) + GPS IFD.
Uint8List _jpegWithExif() {
  final tiff = BytesBuilder();
  final b = ByteData(400);
  var o = 0;
  void u16(int v) {
    b.setUint16(o, v);
    o += 2;
  }

  void u32(int v) {
    b.setUint32(o, v);
    o += 4;
  }

  // header
  u16(0x4d4d);
  u16(42);
  u32(8);
  // IFD0 @8: 2 entries
  u16(2);
  u16(0x8769);
  u16(4);
  u32(1);
  u32(38); // exif ifd offset
  u16(0x8825);
  u16(4);
  u32(1);
  u32(76); // gps ifd offset
  u32(0);
  // Exif IFD @38: 1 entry DateTimeOriginal ascii 20 @ 56
  o = 38;
  u16(1);
  u16(0x9003);
  u16(2);
  u32(20);
  u32(56);
  u32(0);
  o = 56;
  for (final c in '2026:10:12 09:30:00'.codeUnits) {
    b.setUint8(o++, c);
  }
  b.setUint8(o++, 0);
  // GPS IFD @76: 4 entries
  o = 76;
  u16(4);
  u16(1);
  u16(2);
  u32(2);
  b.setUint8(o, 'N'.codeUnitAt(0));
  o += 4;
  u16(2);
  u16(5);
  u32(3);
  u32(140);
  u16(3);
  u16(2);
  u32(2);
  b.setUint8(o, 'W'.codeUnitAt(0));
  o += 4;
  u16(4);
  u16(5);
  u32(3);
  u32(164);
  u32(0);
  void rat(int at, List<(int, int)> v) {
    o = at;
    for (final (n, d) in v) {
      u32(n);
      u32(d);
    }
  }

  rat(140, [(33, 1), (21, 1), (393, 10)]);
  rat(164, [(126, 1), (32, 1), (84, 10)]);
  tiff.add(b.buffer.asUint8List(0, 188));
  final t = tiff.toBytes();
  final app1 = BytesBuilder()
    ..add([0xff, 0xe1])
    ..add([((t.length + 8) >> 8) & 0xff, (t.length + 8) & 0xff])
    ..add('Exif'.codeUnits)
    ..add([0, 0])
    ..add(t);
  return Uint8List.fromList([0xff, 0xd8, ...app1.toBytes(), 0xff, 0xd9]);
}
