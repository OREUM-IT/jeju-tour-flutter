/// 등반 플래너 조건 (client/features/plan/PlanForm.tsx PlanFormState) and the
/// request rules of PlanPage.tsx generate(): pure Dart, unit-tested.
library;

import '../../../core/kst.dart';
import '../../../i18n/format.dart' show tomorrow;
import '../../../models/json.dart';

/// 챌린지에 참여할지, 한라산 등반 일정만 짤지.
enum PlanMode { challenge, hike }

/// MODES — title/body are Korean keys (t() at draw time).
const planModes = <({PlanMode id, String title, String body})>[
  (
    id: PlanMode.challenge,
    title: '0 to 1947 챌린지 참여',
    body: '올레부터 백록담까지, 도전할 단계를 골라 일정에 넣습니다.',
  ),
  (id: PlanMode.hike, title: '한라산 등반 일정만', body: '등반일을 중심으로 하산 후 주변 일정을 맞춥니다.'),
];

/// TRAILS — 한라산 등산로 select (labels are Korean keys).
const planTrails = <({String value, String label})>[
  (value: 'fastest', label: '자동'),
  (value: 'seongpanak', label: '성판악'),
  (value: 'gwaneumsa', label: '관음사'),
  (value: 'traverse', label: '종주'),
  (value: 'eorimok', label: '어리목'),
  (value: 'yeongsil', label: '영실'),
  (value: 'donnaeko', label: '돈내코'),
];

/// The exact error the web shows when 챌린지 has no stage (no request is
/// sent).
const noStageError = '도전할 챌린지 단계를 하나 이상 고르세요. ("5단계 모두" 버튼도 있어요)';

/// TagInput max (가고 싶은 곳 · 먹고 싶은 것).
const planTagMax = 8;

/// PlanFormState. Field names are the wire names of POST /api/plan; [extra]
/// keeps fields a reloaded request carried that the form does not edit
/// (aiRoute …) so they are sent back like the web's object spread.
class PlanFormState {
  const PlanFormState({
    this.mode = PlanMode.hike,
    this.nights = '3',
    this.hub = 'airport',
    required this.startDate,
    this.arrivalTime = '10:00',
    this.departTime = '18:30',
    this.pace = 'normal',
    this.trailPref = 'fastest',
    this.weatherMode = 'auto',
    this.autoSwap = true,
    this.hoursMode = 'prefer',
    this.transport = 'rent',
    this.foods = const [],
    this.places = const [],
    this.stages = const [],
    this.guests = '2',
    this.stays = const [],
    this.extra = const {},
  });

  /// INITIAL_FORM with startDate = tomorrow (KST).
  factory PlanFormState.initial([DateTime? now]) =>
      PlanFormState(startDate: tomorrow(now));

  final PlanMode mode;
  final String nights;
  final String hub;
  final String startDate;
  final String arrivalTime;
  final String departTime;
  final String pace;
  final String trailPref;
  final String weatherMode;
  final bool autoSwap;
  final String hoursMode;
  final String transport;
  final List<String> foods;
  final List<String> places;
  final List<String> stages;
  final String guests;
  final List<String> stays;
  final JsonMap extra;

  static const _known = {
    'mode',
    'nights',
    'hub',
    'startDate',
    'arrivalTime',
    'departTime',
    'pace',
    'trailPref',
    'weatherMode',
    'autoSwap',
    'hoursMode',
    'transport',
    'foods',
    'places',
    'stages',
    'guests',
    'stays',
  };

  PlanFormState copyWith({
    PlanMode? mode,
    String? nights,
    String? hub,
    String? startDate,
    String? arrivalTime,
    String? departTime,
    String? pace,
    String? trailPref,
    String? weatherMode,
    bool? autoSwap,
    String? hoursMode,
    String? transport,
    List<String>? foods,
    List<String>? places,
    List<String>? stages,
    String? guests,
    List<String>? stays,
  }) => PlanFormState(
    mode: mode ?? this.mode,
    nights: nights ?? this.nights,
    hub: hub ?? this.hub,
    startDate: startDate ?? this.startDate,
    arrivalTime: arrivalTime ?? this.arrivalTime,
    departTime: departTime ?? this.departTime,
    pace: pace ?? this.pace,
    trailPref: trailPref ?? this.trailPref,
    weatherMode: weatherMode ?? this.weatherMode,
    autoSwap: autoSwap ?? this.autoSwap,
    hoursMode: hoursMode ?? this.hoursMode,
    transport: transport ?? this.transport,
    foods: foods ?? this.foods,
    places: places ?? this.places,
    stages: stages ?? this.stages,
    guests: guests ?? this.guests,
    stays: stays ?? this.stays,
    extra: extra,
  );

  /// `{...form, ...patch, mode: patch.stages?.length ? 'challenge' : 'hike'}`
  /// — a saved request (ReloadRequest) or a loaded plan's form.
  PlanFormState merge(JsonMap patch) {
    String str(String k, String fallback) {
      final v = patch[k];
      if (v is String) return v;
      if (v is num) {
        return v == v.roundToDouble() ? '${v.round()}' : '$v';
      }
      return fallback;
    }

    List<String> list(String k, List<String> fallback) =>
        patch[k] is List ? asStrings(patch[k]) : fallback;
    final stages = list('stages', this.stages);
    final patchStages = patch['stages'] is List
        ? asStrings(patch['stages'])
        : const <String>[];
    return PlanFormState(
      mode: patchStages.isNotEmpty ? PlanMode.challenge : PlanMode.hike,
      nights: str('nights', nights),
      hub: str('hub', hub),
      startDate: str('startDate', startDate),
      arrivalTime: str('arrivalTime', arrivalTime),
      departTime: str('departTime', departTime),
      pace: str('pace', pace),
      trailPref: str('trailPref', trailPref),
      weatherMode: str('weatherMode', weatherMode),
      autoSwap: patch['autoSwap'] is bool
          ? patch['autoSwap'] as bool
          : autoSwap,
      hoursMode: str('hoursMode', hoursMode),
      transport: str('transport', transport),
      foods: list('foods', foods),
      places: list('places', places),
      stages: stages,
      guests: str('guests', guests),
      stays: list('stays', stays),
      extra: {
        ...extra,
        for (final e in patch.entries)
          if (!_known.contains(e.key)) e.key: e.value,
      },
    );
  }

  /// The form as a plain map (ReloadRequest.setLoadedPlan form).
  JsonMap toMap() => {
    ...extra,
    'mode': mode.name,
    'nights': nights,
    'hub': hub,
    'startDate': startDate,
    'arrivalTime': arrivalTime,
    'departTime': departTime,
    'pace': pace,
    'trailPref': trailPref,
    'weatherMode': weatherMode,
    'autoSwap': autoSwap,
    'hoursMode': hoursMode,
    'transport': transport,
    'foods': foods,
    'places': places,
    'stages': stages,
    'guests': guests,
    'stays': stays,
  };

  /// generate() validation: the Korean error key, or null when the form can
  /// be sent.
  String? validate() =>
      mode == PlanMode.challenge && stages.isEmpty ? noStageError : null;

  /// POST /api/plan body — `{...rest, stages: mode === 'challenge' ?
  /// rest.stages : []}` (mode dropped; nights and guests stay strings).
  JsonMap toRequestBody() {
    final m = toMap()..remove('mode');
    m['stages'] = mode == PlanMode.challenge ? [...stages] : <String>[];
    m['foods'] = [...foods];
    m['places'] = [...places];
    m['stays'] = [...stays];
    return m;
  }

  /// KST rollover — a start date that has become a past day moves to
  /// tomorrow; future dates stay as chosen.
  PlanFormState rolledOver(String today, [DateTime? now]) =>
      startDate.isNotEmpty && startDate.compareTo(today) < 0
      ? copyWith(startDate: tomorrow(now))
      : this;

  @override
  bool operator ==(Object other) =>
      other is PlanFormState && _eqMap(other.toMap(), toMap());

  @override
  int get hashCode => Object.hash(mode, startDate, nights, hub, stages.length);
}

bool _eqMap(JsonMap a, JsonMap b) {
  if (a.length != b.length) return false;
  for (final e in a.entries) {
    final o = b[e.key];
    final v = e.value;
    if (v is List && o is List) {
      if (v.length != o.length) return false;
      for (var i = 0; i < v.length; i++) {
        if (v[i] != o[i]) return false;
      }
    } else if (v != o) {
      return false;
    }
  }
  return true;
}

/// Today's KST date (re-exported for the planner's rollover check).
String kstToday([DateTime? now]) => Kst.today(now);
