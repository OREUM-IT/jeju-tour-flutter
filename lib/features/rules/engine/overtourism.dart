/// 오버투어리즘 진단 — GET /api/rules/overtourism (client/features/rules/
/// overtourism-api.ts). Numbers come only from `indicators`; the diagnosis
/// text is Korean written by the server's agent (or rules). The diagnosis is
/// never computed on the device.
library;

import 'package:flutter/foundation.dart';

import '../../../core/api/api_client.dart';
import 'json.dart';

enum DiagLevel {
  high('high'),
  watch('watch'),
  normal('normal'),
  insufficient('insufficient');

  const DiagLevel(this.id);
  final String id;

  static DiagLevel parse(Object? v) =>
      values.firstWhere((l) => l.id == v, orElse: () => DiagLevel.insufficient);
}

/// 단계 — 이름(번역 키) · 아이콘.
const levelLabel = {
  DiagLevel.high: '높음',
  DiagLevel.watch: '주의',
  DiagLevel.normal: '보통',
  DiagLevel.insufficient: '자료 부족',
};
const levelIcon = {
  DiagLevel.high: 'alert',
  DiagLevel.watch: 'info',
  DiagLevel.normal: 'check',
  DiagLevel.insufficient: 'minus',
};

/// 근거 이름(번역 키).
const evidenceLabel = {
  'crowd.highShare': '혼잡 예측 비율',
  'crowd.mean': '예측 집중률 평균',
  'crowd.peak': '가장 높은 예측',
  'crowd.spots': '예측 관광지 수',
  'lodging.rooms': '등록 객실 수',
  'places': '여행장소 수',
  'regulation.places': '규제 장소',
  'regulation.ended': '기간이 끝난 규제',
};

const engineLabel = {
  'gateway': 'AI 진단 에이전트',
  'openai': 'AI 진단 에이전트',
  'gemini': 'AI 진단 에이전트',
  'rules': '규칙 진단',
};

/// pct(v) = round(v×100)%.
String pct(num? v) => v == null ? '—' : '${(v * 100).round()}%';

class RegionIndicators {
  RegionIndicators(this.raw);
  final Json raw;
  String get id => js(raw['id']) ?? '';
  Json get crowd => jm(raw['crowd']) ?? const {};
  int get spots => (jn(crowd['spots']) ?? 0).toInt();
  num? get highShare => jn(crowd['highShare']);
  num? get mean => jn(crowd['mean']);
  Json? get peak => jm(crowd['peak']);
  List<Json> get top => jml(crowd['top']);
  int get rooms => (jn(jm(raw['lodging'])?['rooms']) ?? 0).toInt();
  int get places => (jn(raw['places']) ?? 0).toInt();
  Json get regulation => jm(raw['regulation']) ?? const {};
  int get regulationPlaces => (jn(regulation['places']) ?? 0).toInt();
  List<Json> get regulationCards => jml(regulation['cards']);
  List<Json> get endedCards => [
    for (final c in regulationCards)
      if (c['ended'] == true) c,
  ];
}

class RegionDiagnosis {
  RegionDiagnosis(this.raw);
  final Json raw;
  String get id => js(raw['id']) ?? '';
  DiagLevel get level => DiagLevel.parse(raw['level']);
  String get summary => js(raw['summary']) ?? '';
  List<String> get evidence => jsl(raw['evidence']);
  String get policy => js(raw['policy']) ?? '';
  List<String> get suggestions => jsl(raw['suggestions']);
  List<String> get missing => jsl(raw['missing']);
  bool get adjusted => raw['adjusted'] == true;
}

class Overtourism {
  Overtourism(this.raw)
    : indicators = jm(raw['indicators']) ?? const {},
      diagnosis = jm(raw['diagnosis']) ?? const {} {
    regions = [for (final r in jml(indicators['regions'])) RegionIndicators(r)];
    diagnoses = [for (final r in jml(diagnosis['regions'])) RegionDiagnosis(r)];
  }
  final Json raw;
  final Json indicators;
  final Json diagnosis;
  late final List<RegionIndicators> regions;
  late final List<RegionDiagnosis> diagnoses;

  Json get crowd => jm(indicators['crowd']) ?? const {};
  Json? get window => jm(indicators['window']);
  List<Json> get sources => jml(indicators['sources']);
  String get engine => js(diagnosis['engine']) ?? 'rules';
  String? get model => js(diagnosis['model']);
  String get at => js(diagnosis['at']) ?? '';
  String get overview => js(diagnosis['overview']) ?? '';
  String? get note => js(diagnosis['note']);

  /// The server guarantees the 14 ids; code defensively anyway.
  RegionIndicators? indicatorsOf(String id) {
    for (final r in regions) {
      if (r.id == id) return r;
    }
    return null;
  }

  RegionDiagnosis? diagnosisOf(String id) {
    for (final d in diagnoses) {
      if (d.id == id) return d;
    }
    return null;
  }
}

enum OtStatus { idle, loading, ready, error }

/// One cached fetch per app session, shared by the map and the panel
/// (idle → loading → ready | error), with a force-refresh retry.
class OvertourismStore extends ChangeNotifier {
  OvertourismStore(this._api);
  final ApiClient _api;

  OtStatus status = OtStatus.idle;
  Overtourism? data;
  String error = '';
  int _seq = 0;

  /// The path (without the API base).
  static const path = '/rules/overtourism';

  Future<void> load({bool force = false}) async {
    if (!force && (status == OtStatus.loading || status == OtStatus.ready)) {
      return;
    }
    final seq = ++_seq;
    status = OtStatus.loading;
    error = '';
    notifyListeners();
    try {
      final body = await _api.get(
        path,
        timeout: ApiConfig.overtourismTimeout,
        auth: ApiAuth.none,
      );
      if (seq != _seq) return;
      final m = jm(body);
      if (m == null) throw const FormatException('overtourism');
      data = Overtourism(m);
      status = OtStatus.ready;
    } catch (e) {
      if (seq != _seq) return;
      status = OtStatus.error;
      error = '$e';
    }
    notifyListeners();
  }

  /// useOvertourism — the first watcher starts the load.
  void ensure() {
    if (status == OtStatus.idle) load();
  }
}
