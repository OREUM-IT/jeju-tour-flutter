/// 제주 전역 틀 — 장소 유형, 유형별 커버리지, 기간을 확인할 규제
/// (client/features/rules/wide.ts).
library;

import 'package:collection/collection.dart';

import '../../../core/kst.dart';
import 'data.dart';
import 'json.dart';
import 'verdict.dart' show Tone;

/// 수집 대상의 상태(번역 키).
const coverageStatusLabel = {
  'in_card': '카드가 근거로 씀',
  'text_only': '원문만 있음',
  'missing': '원문 없음',
};

/// 후보의 상태(번역 키).
const candidateStatusLabel = {
  'title_only': '제목만 확인',
  'not_collected': '원문을 받지 않음',
  'not_found': '찾지 못함',
  'unknown': '있는지 확인하지 않음',
};

List<RCard> cardsOfType(String typeId) => [
  for (final c in rulesData.cards)
    if (c.placeTypes.contains(typeId)) c,
];

Json? coverageOf(String typeId) {
  for (final t in jml(rulesData.coverage?['types'])) {
    if (t['id'] == typeId) return t;
  }
  return null;
}

/// 유형 이름(번역 키) — 자료의 name.
String placeTypeName(String typeId) =>
    js(rulesData.getPlaceType(typeId)?['name']) ?? typeId;

/// 그 유형에서 아직 카드가 없는 규제.
({List<Json> sources, List<Json> candidates}) gapsOf(String typeId) {
  final cov = coverageOf(typeId);
  return (
    sources: [
      for (final s in jml(cov?['sources']))
        if (s['status'] != 'in_card') s,
    ],
    candidates: jml(cov?['candidates']),
  );
}

enum ExpiryState {
  ended('ended'),
  endingSoon('ending_soon'),
  untilNotice('until_notice');

  const ExpiryState(this.id);
  final String id;
}

const expiryLabel = {
  ExpiryState.ended: '기간 끝남',
  ExpiryState.endingSoon: '곧 끝남',
  ExpiryState.untilNotice: '끝나는 날 없음',
};
const expiryTone = {
  ExpiryState.ended: Tone.red,
  ExpiryState.endingSoon: Tone.amber,
  ExpiryState.untilNotice: Tone.slate,
};
const expiryAction = {
  ExpiryState.ended: '후속 고시·공고를 확인해야 해요',
  ExpiryState.endingSoon: '연장 고시·공고가 나오는지 확인해야 해요',
  ExpiryState.untilNotice: '해제나 변경 고시가 나왔는지 확인해야 해요',
};

class ExpiryItem {
  const ExpiryItem({
    required this.cardId,
    required this.title,
    required this.instance,
    required this.validUntil,
    required this.until,
    required this.state,
  });
  final String cardId;
  final String title;

  /// 대상별 항목의 이름(원문) — 카드 전체면 null.
  final String? instance;
  final String? validUntil;

  /// 끝나는 날이 날짜가 아닐 때의 문언(원문).
  final String? until;
  final ExpiryState state;
}

/// 기간이 끝났거나(ended), [days]일 안에 끝나거나(ending_soon), 끝나는 날이
/// 날짜로 정해지지 않은(until_notice) 규제. 폐지 · 해제는 뺀다.
List<ExpiryItem> expiring(String today, [int days = 90, List<RCard>? cards]) {
  final horizon = Kst.addDays(today, days);
  final items = <ExpiryItem>[];
  for (final card in cards ?? rulesData.cards) {
    final targets = [
      (
        name: '',
        end: card.validUntil,
        until: js(card.validity?['until']) ?? '',
        status: card.enforcementStatus ?? '',
      ),
      for (final i in card.instances)
        (
          name: js(i['name']) ?? '',
          end: js(i['valid_until']),
          until: js(i['until']) ?? '',
          status: js(i['status']) ?? '',
        ),
    ];
    for (final t in targets) {
      if (t.status == 'repealed' || t.status == 'lifted') continue;
      ExpiryItem item(ExpiryState s) => ExpiryItem(
        cardId: card.cardId,
        title: card.title,
        instance: t.name.isEmpty ? null : t.name,
        validUntil: t.end,
        until: t.until.isEmpty ? null : t.until,
        state: s,
      );
      final end = t.end;
      if (end != null && end.isNotEmpty && end.compareTo(today) < 0) {
        items.add(item(ExpiryState.ended));
      } else if (end != null && end.isNotEmpty && end.compareTo(horizon) <= 0) {
        items.add(item(ExpiryState.endingSoon));
      } else if ((end == null || end.isEmpty) &&
          t.until.isNotEmpty &&
          (t.name.isNotEmpty || card.instances.isEmpty)) {
        items.add(item(ExpiryState.untilNotice));
      }
    }
  }
  // Array.prototype.sort is stable — keep the card order within a state.
  mergeSort(
    items,
    compare: (a, b) {
      final s = a.state.index - b.state.index;
      return s != 0 ? s : (a.validUntil ?? '').compareTo(b.validUntil ?? '');
    },
  );
  return items;
}

/// 카드 한 장에서 가장 급한 상태 — 끝나는 날이 없는 것은 표시하지 않는다.
ExpiryItem? cardExpiry(String cardId, String today) =>
    expiring(today).firstWhereOrNull(
      (i) => i.cardId == cardId && i.state != ExpiryState.untilNotice,
    );
