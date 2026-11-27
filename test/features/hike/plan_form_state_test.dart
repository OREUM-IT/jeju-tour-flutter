import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/hike/plan/plan_form_state.dart';
import 'package:jeju_tour_flutter/stores/reload_request.dart';
import 'package:jeju_tour_flutter/models/plan.dart';

void main() {
  final now = DateTime.utc(2026, 11, 26, 0); // 09:00 KST

  test('INITIAL_FORM: tomorrow in KST, web defaults', () {
    final f = PlanFormState.initial(now);
    expect(f.startDate, '2026-11-27');
    // 23:30 KST on the 26th is still the 26th → tomorrow the 27th.
    expect(
      PlanFormState.initial(DateTime.utc(2026, 11, 26, 14, 30)).startDate,
      '2026-11-27',
    );
    // 00:30 KST on the 27th (15:30 UTC the 26th) → the 28th.
    expect(
      PlanFormState.initial(DateTime.utc(2026, 11, 26, 15, 30)).startDate,
      '2026-11-28',
    );
    expect(f.mode, PlanMode.hike);
    expect(f.nights, '3');
    expect(f.guests, '2');
  });

  test('challenge without a stage is refused with the exact web copy', () {
    final f = PlanFormState.initial(now).copyWith(mode: PlanMode.challenge);
    expect(f.validate(), '도전할 챌린지 단계를 하나 이상 고르세요. ("5단계 모두" 버튼도 있어요)');
    expect(f.copyWith(stages: ['zero']).validate(), isNull);
    expect(f.copyWith(mode: PlanMode.hike).validate(), isNull);
  });

  test(
    'request body equals the web shape (nights string, stages [] in hike)',
    () {
      final f = PlanFormState.initial(
        now,
      ).copyWith(stages: ['zero', 'p1947'], foods: ['흑돼지'], places: ['성산일출봉']);
      expect(f.toRequestBody(), {
        'nights': '3',
        'hub': 'airport',
        'startDate': '2026-11-27',
        'arrivalTime': '10:00',
        'departTime': '18:30',
        'pace': 'normal',
        'trailPref': 'fastest',
        'weatherMode': 'auto',
        'autoSwap': true,
        'hoursMode': 'prefer',
        'transport': 'rent',
        'foods': ['흑돼지'],
        'places': ['성산일출봉'],
        'stages': <String>[],
        'guests': '2',
        'stays': <String>[],
      });
      final c = f.copyWith(mode: PlanMode.challenge, nights: '2');
      final body = c.toRequestBody();
      expect(body['stages'], ['zero', 'p1947']);
      expect(body['nights'], '2');
      expect(body.containsKey('mode'), isFalse);
    },
  );

  test('KST rollover moves only a past start date to tomorrow', () {
    final f = PlanFormState.initial(now); // 2026-11-27
    expect(identical(f.rolledOver('2026-11-27', now), f), isTrue);
    final later = DateTime.utc(2026, 11, 27, 16); // 01:00 KST 28th
    expect(f.rolledOver('2026-11-28', later).startDate, '2026-11-29');
    final chosen = f.copyWith(startDate: '2026-12-20');
    expect(chosen.rolledOver('2026-11-28', later).startDate, '2026-12-20');
  });

  test(
    'saved request merges like {...form, ...pending} with mode by stages',
    () {
      final saved = PlanRequestEcho({
        'hub': 'jejuport',
        'startDate': '2026-12-01',
        'arrivalTime': '09:00',
        'departTime': '19:00',
        'pace': 'easy',
        'weatherMode': 'auto',
        'trailPref': 'seongpanak',
        'hoursMode': 'prefer',
        'transport': 'bus',
        'guests': 3,
        'foods': ['흑돼지'],
        'places': <String>[],
        'stays': <String>[],
        'stages': ['zero', 'bogus'],
        'aiRoute': true,
      });
      final pending = ReloadRequest.formFromSaved(
        saved,
        2,
        isStageId: (s) => s != 'bogus',
      );
      final f = PlanFormState.initial(now).merge(pending);
      expect(f.mode, PlanMode.challenge);
      expect(f.nights, '2');
      expect(f.guests, '3');
      expect(f.hub, 'jejuport');
      expect(f.stages, ['zero']);
      final body = f.toRequestBody();
      expect(body['aiRoute'], true);
      expect(body['transport'], 'bus');
      expect(body['stages'], ['zero']);
      final hike = PlanFormState.initial(now).merge({'stages': <String>[]});
      expect(hike.mode, PlanMode.hike);
    },
  );
}
