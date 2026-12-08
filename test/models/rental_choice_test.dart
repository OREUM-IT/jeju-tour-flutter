// 코스 초안의 렌터카 업체 선택 — src/shared/rentals.ts parseRentalChoice 와
// client/features/course/store.ts parseDraft · planKey 의 rental
// (prototype/scripts/test-rentals.ts 의 저장 값 검사 벡터).
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/models/course_draft.dart';

/// test-rentals.ts `choiceOf(company('e', …))`.
const choice = RentalChoice(
  id: 'rent-00000000000e',
  name: 'e렌트카',
  phone: '064-000-0000',
  lat: 33.5104,
  lon: 126.5381,
);

/// The web's `JSON.stringify(choice)`.
const choiceJson =
    '{"id":"rent-00000000000e","name":"e렌트카","phone":"064-000-0000",'
    '"lat":33.5104,"lon":126.5381}';

/// The web's `JSON.stringify(EMPTY_DRAFT)` — what the app wrote before the
/// rental field existed.
const emptyJson =
    '{"placeIds":[],"name":"","startDate":null,"endDate":null,"wide":"air",'
    '"origin":"GMP","originEnd":null,"depTime":"08:00","retTime":"19:00",'
    '"local":"driving","resident":null,"stayOv":{},"planId":null}';

/// The web's `JSON.stringify(parseDraft({rental: choice}))`.
const rentalDraftJson =
    '{"placeIds":[],"name":"","startDate":null,"endDate":null,"wide":"air",'
    '"origin":"GMP","originEnd":null,"depTime":"08:00","retTime":"19:00",'
    '"rental":$choiceJson,'
    '"local":"driving","resident":null,"stayOv":{},"planId":null}';

Map<String, dynamic> raw([Map<String, Object?> patch = const {}]) => {
  ...jsonDecode(choiceJson) as Map<String, dynamic>,
  ...patch,
};

void main() {
  group('parseRentalChoice', () {
    test('a stored choice reads back unchanged', () {
      final parsed = RentalChoice.parse(jsonDecode(jsonEncode(choice)));
      expect(parsed, choice);
      expect(jsonEncode(parsed), choiceJson);
      expect(parsed!.toJson().keys, ['id', 'name', 'phone', 'lat', 'lon']);
    });

    test('a wrong value counts as none (test-rentals.ts)', () {
      for (final bad in [
        null,
        raw({'id': 'x'}),
        raw({'lat': 37.5}),
        raw({'name': ''}),
        raw({'lon': '126'}),
      ]) {
        expect(RentalChoice.parse(bad), isNull, reason: '$bad');
      }
      expect(RentalChoice.parse(raw({'phone': '<b>'}))!.phone, isNull);
    });

    test('id: rent- and 12 lowercase hex digits, nothing else', () {
      for (final id in [
        'rent-00000000000E',
        'rent-0000000000e',
        'rent-00000000000ee',
        'rent-00000000000g',
        'xrent-00000000000e',
        'rent-00000000000e\n',
        12,
        null,
      ]) {
        expect(RentalChoice.parse(raw({'id': id})), isNull, reason: '$id');
      }
      expect(RentalChoice.parse(raw({'id': 'rent-0123456789ab'})), isNotNull);
    });

    test('name: trimmed, not blank, at most 80 characters as stored', () {
      expect(RentalChoice.parse(raw({'name': '  한라렌트카 '}))!.name, '한라렌트카');
      expect(RentalChoice.parse(raw({'name': '   '})), isNull);
      expect(RentalChoice.parse(raw({'name': 7})), isNull);
      expect(RentalChoice.parse(raw({'name': 'x' * 80}))!.name.length, 80);
      expect(RentalChoice.parse(raw({'name': 'x' * 81})), isNull);
      // 길이는 다듬기 전 값으로 잰다.
      expect(RentalChoice.parse(raw({'name': ' ${'x' * 80}'})), isNull);
    });

    test('office position: finite numbers inside Jeju', () {
      RentalChoice? at(Object? lat, Object? lon) =>
          RentalChoice.parse(raw({'lat': lat, 'lon': lon}));
      expect(at(33, 126), isNotNull);
      expect(at(34.1, 127.1), isNotNull);
      expect(at(33, 126)!.lat, 33.0);
      expect(at(32.99, 126.5), isNull);
      expect(at(34.11, 126.5), isNull);
      expect(at(33.5, 125.99), isNull);
      expect(at(33.5, 127.11), isNull);
      expect(at(double.nan, 126.5), isNull);
      expect(at(33.5, double.infinity), isNull);
      expect(at('33.5', 126.5), isNull);
      expect(at(null, 126.5), isNull);
    });

    test('phone: 7 to 20 digits and hyphens, otherwise null', () {
      String? phone(Object? v) => RentalChoice.parse(raw({'phone': v}))!.phone;
      expect(phone('064-000-0000'), '064-000-0000');
      expect(phone('1588123'), '1588123');
      expect(phone('123456'), isNull);
      expect(phone('0' * 21), isNull);
      expect(phone('064 000 0000'), isNull);
      expect(phone('+82-64-000-0000'), isNull);
      expect(phone(640000000), isNull);
      expect(phone(null), isNull);
      expect(RentalChoice.parse(raw()..remove('phone'))!.phone, isNull);
    });

    test('not an object', () {
      for (final bad in <Object?>[3, 'rent-00000000000e', true, [], {}]) {
        expect(RentalChoice.parse(bad), isNull, reason: '$bad');
      }
    });
  });

  group('CourseDraft.rental', () {
    test('a draft without a company serialises exactly as before', () {
      expect(jsonEncode(CourseDraft.empty.toJson()), emptyJson);
      expect(jsonEncode(CourseDraft.parse(jsonDecode(emptyJson))), emptyJson);
      expect(CourseDraft.empty.rental, isNull);
      expect(CourseDraft.empty.toJson().containsKey('rental'), isFalse);
      expect(
        CourseDraft.empty.planKey,
        '{"ti":null,"to":null,"ids":[],"s":null,"e":null,"w":"air","o":"GMP",'
        '"oe":null,"dt":"08:00","rt":"19:00","l":"driving","r":null,"ov":[]}',
      );
    });

    test('parse → toJson → parse keeps the company, in the web key order', () {
      final d = CourseDraft.parse(jsonDecode(rentalDraftJson));
      expect(d.rental, choice);
      expect(jsonEncode(d.toJson()), rentalDraftJson);
      final again = CourseDraft.parse(jsonDecode(jsonEncode(d.toJson())));
      expect(again.rental, choice);
      expect(again, d);
      expect(jsonEncode(again.toJson()), rentalDraftJson);
    });

    test('the company stays whatever the transport choice is', () {
      // 웹 parseDraft 는 대중교통 · 자가용이어도 rental 을 지우지 않는다.
      for (final patch in [
        {'local': 'transit'},
        {'wide': 'own', 'local': 'own', 'resident': false},
        {'wide': 'ship', 'origin': 'wando'},
      ]) {
        final d = CourseDraft.parse({
          ...jsonDecode(rentalDraftJson) as Map<String, dynamic>,
          ...patch,
        });
        expect(d.rental, choice, reason: '$patch');
        expect(d.toJson()['rental'], jsonDecode(choiceJson));
      }
    });

    test('a wrong stored company is dropped, the rest of the draft kept', () {
      final d = CourseDraft.parse({
        ...jsonDecode(rentalDraftJson) as Map<String, dynamic>,
        'placeIds': ['a'],
        'rental': raw({'lat': 37.5}),
      });
      expect(d.rental, isNull);
      expect(d.placeIds, ['a']);
      expect(d.toJson().containsKey('rental'), isFalse);
    });

    test('copyWith keeps the company unless told to clear it', () {
      final d = CourseDraft.empty.copyWith(rental: choice);
      expect(d.rental, choice);
      expect(
        d.copyWith(placeIds: ['a'], local: LocalMode.transit).rental,
        choice,
      );
      expect(d.copyWith(name: '여행', planId: null).rental, choice);
      final cleared = d.copyWith(rental: null);
      expect(cleared.rental, isNull);
      expect(jsonEncode(cleared.toJson()), emptyJson);
    });

    test('planKey rc: another company is an unsaved change', () {
      final d = CourseDraft.empty.copyWith(rental: choice);
      final key = jsonDecode(d.planKey) as Map<String, dynamic>;
      expect(key['rc'], 'rent-00000000000e');
      expect(key.keys.take(3), ['ti', 'to', 'rc']);
      expect(d.planKey, isNot(CourseDraft.empty.planKey));
      expect(d, isNot(CourseDraft.empty));
      const other = RentalChoice(
        id: 'rent-0000000000ff',
        name: 'f렌트카',
        lat: 33.5,
        lon: 126.5,
      );
      expect(d.copyWith(rental: other).planKey, isNot(d.planKey));
      expect(d.copyWith(rental: null).planKey, CourseDraft.empty.planKey);
      expect(d.copyWith(name: 'x', planId: 'p1').planKey, d.planKey);
    });
  });
}
