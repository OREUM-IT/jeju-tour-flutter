/// ③ 지역 진단 보고서 (client/features/rules/report.ts). Every statement
/// carries a citation, a collection-list row, or the 「근거 없음, 제안」 mark;
/// statements about the data itself are 「자료 상태」 (meta).
library;

import 'dart:convert';

import '../../../i18n/msg.dart';
import 'conservation_plan.dart';
import 'data.dart';
import 'format.dart';
import 'json.dart';
import 'regions.dart';
import 'udo_visit.dart';
import 'verdict.dart';
import 'wide.dart';

/// 보고서의 대상.
const reportScopes = [
  (value: 'udo', label: '우도'),
  (value: 'jeju-si', label: '제주시'),
  (value: 'seogwipo-si', label: '서귀포시'),
  (value: 'jeju', label: '제주 전역'),
];

bool isReportScope(String? v) => reportScopes.any((s) => s.value == v);

/// ?scope= 값 → 보고서 대상 (예전 지역 값은 그 시, 모르는 값은 null).
String? scopeOf(String? v) {
  if (isReportScope(v)) return v;
  if (v != null && legacyScopeCity.containsKey(v)) return legacyScopeCity[v];
  return null;
}

const audiences = [
  (value: 'policy', label: '정책 담당자·관광 기획자'),
  (value: 'business', label: '관광 사업자·창업팀'),
  (value: 'traveler', label: '여행자'),
];

/// 표의 칸 — 번역 문구 · 카드 원문(한국어) · 그대로 쓰는 값.
sealed class Cell {
  const Cell();
}

class MsgCell extends Cell {
  const MsgCell(this.msg);
  final Msg msg;
}

class OriginalCell extends Cell {
  const OriginalCell(this.original, {this.pair = false});
  final String original;
  final bool pair;
}

class TextCell extends Cell {
  const TextCell(this.text);
  final String text;
}

class ReportTable {
  const ReportTable({
    required this.caption,
    required this.columns,
    required this.rows,
  });
  final Msg caption;
  final List<Msg> columns;
  final List<List<Cell>> rows;
}

enum StatementKind { fact, unknown, measure, meta }

class Statement {
  const Statement({
    required this.kind,
    required this.text,
    this.originals,
    this.basis = const [],
    this.sourceRefs = const [],
  });
  final StatementKind kind;
  final Msg text;
  final List<String>? originals;
  final List<Citation> basis;
  final List<String> sourceRefs;
}

class ReportIdea {
  const ReportIdea({
    required this.id,
    required this.title,
    required this.description,
    required this.check,
    required this.recommend,
    required this.note,
    this.visit,
    this.plan,
  });
  final String id;
  final Msg title;
  final Msg description;
  final CheckResult check;
  final bool recommend;
  final Msg? note;

  /// open: {tab:'check', input} | {tab:'plan', input}.
  final VisitInput? visit;
  final PlanInput? plan;
}

class ReportSection {
  const ReportSection({
    required this.id,
    required this.title,
    this.lead,
    this.statements = const [],
    this.tables = const [],
    this.ideas = const [],
  });
  final String id;
  final Msg title;
  final Msg? lead;
  final List<Statement> statements;
  final List<ReportTable> tables;
  final List<ReportIdea> ideas;
}

class Report {
  const Report({
    required this.scope,
    required this.audience,
    required this.title,
    required this.today,
    required this.asOf,
    required this.disclaimer,
    required this.sections,
    required this.openQuestions,
    required this.citations,
  });
  final String scope;
  final String audience;
  final Msg title;
  final String today;
  final ({String? cardExtractedAt, String? sourceRetrievedAt}) asOf;
  final Msg disclaimer;
  final List<ReportSection> sections;
  final List<({String cardId, String cardTitle, String question})>
  openQuestions;
  final List<Citation> citations;
}

Statement _fact(
  Msg text, [
  List<Citation> basis = const [],
  List<String> refs = const [],
  List<String>? originals,
]) => Statement(
  kind: StatementKind.fact,
  text: text,
  basis: basis,
  sourceRefs: refs,
  originals: originals,
);

Statement _unknown(
  Msg text, [
  List<Citation> basis = const [],
  List<String> refs = const [],
  List<String>? originals,
]) => Statement(
  kind: StatementKind.unknown,
  text: text,
  basis: basis,
  sourceRefs: refs,
  originals: originals,
);

Statement _measure(Msg text, [List<Citation> basis = const []]) =>
    Statement(kind: StatementKind.measure, text: text, basis: basis);

Statement _meta(Msg text, [List<String>? originals]) =>
    Statement(kind: StatementKind.meta, text: text, originals: originals);

/// 우도에 걸리는 카드 — 본문에 우도가 나오거나 대상 지역이 제주 전역인 카드.
List<RCard> udoRelatedCards() => [
  for (final c in rulesData.cards)
    if (jsonEncode(c.raw).contains('우도') ||
        (js(c.targetArea?['value']) ?? '').contains('전역'))
      c,
];

Cell _cellOf(Object value) =>
    value is Msg ? MsgCell(value) : TextCell(value as String);

Cell _periodCell(RCard card) {
  final v = card.validity;
  final from = js(v?['valid_from']), until = js(v?['valid_until']);
  final text = js(v?['until']);
  if (v == null || !(_has(from) || _has(until) || _has(text))) {
    return const MsgCell(Msg('기간 없음'));
  }
  return _has(text) && !_has(until)
      ? OriginalCell('${from ?? '…'} ~ $text')
      : TextCell(dateRange(from, until));
}

bool _has(String? s) => s != null && s.isNotEmpty;

ReportTable _cardTable() {
  final cards = udoRelatedCards();
  return ReportTable(
    caption: Msg(
      '우도에 걸리는 규제 카드 {n}건(전체 {total}건 가운데 본문에 우도가 나오거나 대상 지역이 제주 전역인 것)',
      {'n': cards.length, 'total': rulesData.cards.length},
    ),
    columns: const [
      Msg('규제'),
      Msg('원문'),
      Msg('시행 상태'),
      Msg('기간'),
      Msg('근거 등급'),
    ],
    rows: [
      for (final card in cards)
        [
          OriginalCell(card.title, pair: true),
          OriginalCell(js(card.source['document']) ?? '', pair: true),
          _cellOf(labelMsg(statusLabel, card.enforcementStatus)),
          _periodCell(card),
          _cellOf(labelMsg(gradeLabel, card.evidenceGrade)),
        ],
    ],
  );
}

ReportTable _sourceStatusTable() {
  final counts = <String, int>{};
  for (final row in rulesData.sources) {
    final k = js(row['check_status']) ?? '';
    counts[k] = (counts[k] ?? 0) + 1;
  }
  final order = [
    ...checkStatusLabel.keys,
    ...counts.keys.where((k) => !checkStatusLabel.containsKey(k)),
  ];
  return ReportTable(
    caption: Msg('우도 수집 대상 목록 {n}건의 확인 상태', {'n': rulesData.sources.length}),
    columns: const [Msg('상태'), Msg('건수')],
    rows: [
      for (final k in order)
        if (counts.containsKey(k))
          [_cellOf(labelMsg(checkStatusLabel, k)), TextCell('${counts[k]}')],
    ],
  );
}

Citation _validityCite(RCard card) => citation(
  card,
  '제한기간',
  dateRange(card.validFrom, card.validUntil),
  card.validity?['quote'],
  card.validity?['locator'],
);

Citation _areaCite(RCard card) => citation(
  card,
  '대상 지역',
  js(card.targetArea?['value']) ?? '',
  card.targetArea?['quote'],
  card.targetArea?['locator'],
);

List<Citation> _udoAreaCite(RCard card) {
  final areas = jm(card.targetArea?['designated_areas']);
  final udo = jm(areas?['udo']);
  return udo != null
      ? [
          citation(
            card,
            '우도면 지정 면적',
            js(udo['summary']) ?? '',
            udo['quote'],
            js(udo['locator']) ?? js(areas?['locator']),
            js(udo['src']) ?? js(areas?['src']),
          ),
        ]
      : const [];
}

List<Statement> _udoAreaStatements(RCard card) {
  final udo = jm(jm(card.targetArea?['designated_areas'])?['udo']);
  final abs = jn(udo?['absolute_m2']), rel = jn(udo?['relative_m2']);
  if (udo == null || abs == null || rel == null) {
    return [
      _unknown(
        const Msg(
          '우도의 보전지역 지정 현황을 카드로 확인하지 못했어요. 보전지역 카드로는 우도의 특정 위치를 판정할 수 없어요.',
        ),
        [_areaCite(card)],
        const ['N04'],
      ),
    ];
  }
  return [
    _fact(
      Msg('우도면에는 절대보전지역 {abs}와 상대보전지역 {rel}가 지정되어 있어요.', {
        'abs': m2(abs),
        'rel': m2(rel),
      }),
      _udoAreaCite(card),
      const ['N04'],
    ),
    _unknown(
      const Msg(
        '그 면적이 어느 필지인지는 지형도면이 있어야 알아요. 그래서 보전지역 카드로는 우도의 특정 위치를 판정하지 않아요.',
      ),
      [_areaCite(card)],
    ),
  ];
}

List<Citation> _penaltyCites(RCard card) => [
  for (final p in card.penalties) ...[
    if (js(p['quote']) != null)
      citation(
        card,
        js(p['id']) ?? '',
        js(p['summary']) ?? js(p['violation']) ?? '',
        p['quote'],
        p['locator'],
      ),
    for (final r in jml(p['amount_krw_range']))
      citation(
        card,
        js(p['id']) ?? '',
        '${js(p['type']) ?? ''} ${js(r['vehicle']) ?? ''}',
        r['quote'],
        p['locator'],
      ),
  ],
];

List<Citation> _procedureCites(RCard card) {
  final pp = card.permitProcedure;
  if (pp == null) return const [];
  return [
    for (final key in const ['application', 'processing'])
      if (jm(pp[key]) case final s?)
        citation(
          card,
          '허가 절차',
          js(s['summary']) ?? '',
          s['quote'],
          pp['locator'],
          js(pp['src']),
        ),
  ];
}

/// 근거로 들었으나 본문을 읽지 않은 조문.
List<String> _unreadProvisions(RCard card) => [
  for (final p in jml(card.legalBasis?['provisions']))
    if (p['text_read'] == false)
      () {
        final id = js(p['source_id']) ?? js(p['src']) ?? '';
        final name = js(rulesData.getSource(id)?['name']) ?? id;
        return '「$name」 ${js(p['provision']) ?? ''}';
      }(),
];

String? _reportedExtensionUntil() {
  final note = js(rulesData.getSource('N07')?['note']);
  return note == null
      ? null
      : RegExp(r'~(\d{4}-\d{2}-\d{2})').firstMatch(note)?[1];
}

List<ReportIdea> _ideas(String today) {
  VisitInput visit() => VisitInput(date: today);
  ReportIdea v(
    String id,
    String title,
    String description,
    VisitInput input, {
    bool recommend = true,
    String? note,
  }) => ReportIdea(
    id: id,
    title: Msg(title),
    description: Msg(description),
    check: checkVisit(input, today),
    recommend: recommend,
    note: note == null ? null : Msg(note),
    visit: input,
  );
  ReportIdea p(
    String id,
    String title,
    String description,
    PlanInput input, {
    String? note,
  }) => ReportIdea(
    id: id,
    title: Msg(title),
    description: Msg(description),
    check: checkPlan(input, today),
    recommend: true,
    note: note == null ? null : Msg(note),
    plan: input,
  );
  return [
    v(
      'low-carbon-pass',
      '저탄소 입도 패스',
      '본섬 전기 렌터카, 도항선, 자전거 대여를 묶은 안내',
      visit().copyWith(fuel: 'electric'),
    ),
    v(
      'accessible-trip',
      '교통약자 동행 우도 여행',
      '65세 이상·영유아 동반 가족의 렌터카 반입 안내와 증빙 준비',
      visit().copyWith(companions: const ['age65']),
    ),
    v(
      'overnight-stay',
      '우도 1박 체류형 여행',
      '숙박객의 렌터카 반입 허용을 활용해 당일 방문 집중을 나눠요',
      visit().copyWith(stay: true),
      note: '분산 효과는 부하 지표를 연결한 뒤 평가해요',
    ),
    p(
      'guided-beach-walk',
      '홍조단괴 해빈 해설 탐방',
      '시설 없이 해설사와 걷는 프로그램',
      const PlanInput(activity: 'guided_program'),
      note: '천연기념물의 행위제한은 읽지 않았어요',
    ),
    p(
      'coastal-monitoring',
      '해안 생태 모니터링 체험',
      '학술 조사와 연계한 시민 참여 프로그램',
      const PlanInput(activity: 'monitoring'),
    ),
    v(
      'kickboard-rental',
      '우도 안 전동킥보드 대여',
      '이동수단 대여 사업',
      visit().copyWith(mode: 'udo_rental', rental: 'pm'),
      recommend: false,
      note: '제한 대상이라 사업 아이템으로 권하지 않아요',
    ),
  ];
}

int get _notVerified =>
    rulesData.cards.where((c) => c.evidenceGrade != 'verified').length;

Msg _reviewedMsg(String unverifiedKey) => _notVerified == 0
    ? Msg('규제 카드 {total}건은 모두 검수를 마쳤어요.', {'total': rulesData.cards.length})
    : Msg(unverifiedKey, {'total': rulesData.cards.length, 'n': _notVerified});

const _reviewedJudgement =
    '규제 카드 {total}건 가운데 {n}건이 검수 전(모델 추출·미검수)이에요. 검수 전 카드에 근거한 최종 판정은 모두 「확인 필요」이고, 카드 문언에 따른 예비 판정을 함께 적었어요.';

Msg _collectedMsg() => Msg(
  '원문 수집일은 {date}이고 그 뒤의 개정·공고는 반영하지 않았어요. 원문 사본은 재배포 조건을 확인하기 전이라 공개하지 않고, 카드에 적은 해시로 같은 원문인지 확인해요.',
  {'date': rulesData.dataAsOf().sourceRetrievedAt ?? '—'},
);

ReportSection _evidenceSection(RCard udo) {
  final unread = _unreadProvisions(udo);
  return ReportSection(
    id: 'evidence',
    title: const Msg('근거와 한계'),
    statements: [
      _meta(_reviewedMsg(_reviewedJudgement)),
      if (unread.isNotEmpty)
        _unknown(
          const Msg('운행제한 공고가 근거로 든 조문 가운데 아래 조문의 본문은 읽지 않았어요.'),
          const [],
          const [],
          unread,
        ),
      _meta(_collectedMsg()),
    ],
  );
}

List<ReportSection> _policyReport(String today, RCard udo, RCard cons) {
  final history = jml(udo.validity?['history']);
  final read = rulesData.sources
      .where((s) => s['check_status'] == 'provision_read')
      .length;
  final reported = _reportedExtensionUntil();
  final until = udo.validUntil ?? '—';
  return [
    ReportSection(
      id: 'status',
      title: const Msg('1. 규제 현황'),
      lead: const Msg('우도에 걸리는 규제 카드와 수집 대상 목록의 확인 상태예요.'),
      tables: [_cardTable(), _sourceStatusTable()],
      statements: [
        _fact(const Msg('우도면 전역에서 전세버스·렌터카 일부와 우도 안 대여 이동수단의 운행을 제한해요.'), [
          _areaCite(udo),
          UdoCite.scope(udo, 'R1'),
          UdoCite.scope(udo, 'R2'),
        ]),
        _fact(
          const Msg(
            '절대보전지역에서는 건축물의 건축, 시설 설치, 토지의 형질변경 등을 할 수 없고, 정해진 행위만 도지사의 허가를 받아 할 수 있어요.',
          ),
          [ConservationCite.ban(cons), ConservationCite.permitClause(cons)],
        ),
        _fact(
          Msg(
            '수집 대상 {total}건 가운데 조문이나 공고문 본문을 읽은 것은 {read}건이에요. 나머지는 명칭·시행일만 관측했거나 2차 자료만 있어요.',
            {'total': rulesData.sources.length, 'read': read},
          ),
          const [],
          const ['udo-regulation-sources.csv'],
        ),
      ],
    ),
    ReportSection(
      id: 'diagnosis',
      title: const Msg('2. 진단과 대응 방향'),
      lead: const Msg(
        '진단은 카드와 수집 대상 목록에서 확인한 것만 적어요. 대응 방향은 근거가 있는 것과 없는 것(제안)을 나눠 적어요.',
      ),
      statements: [
        if (history.isNotEmpty)
          _fact(
            Msg('공고문에 적힌 제한기간은 {from}부터 {until}까지 {n}번 정해졌어요.', {
              'from': js(history.first['from']) ?? '',
              'until': js(history.last['until']) ?? '',
              'n': history.length,
            }),
            [_validityCite(udo)],
          ),
        _unknown(
          reported != null
              ? Msg(
                  '{until} 뒤의 효력은 원문으로 확인하지 못했어요. 보도상으로는 {reported}까지 연장됐어요. 시행 중이라고 단정하지 않아요.',
                  {'until': until, 'reported': reported},
                )
              : Msg('{until} 뒤의 효력은 원문으로 확인하지 못했어요. 시행 중이라고 단정하지 않아요.', {
                  'until': until,
                }),
          const [],
          const ['N07'],
        ),
        ..._udoAreaStatements(cons),
        _unknown(
          const Msg(
            '방문객 수·혼잡도 같은 부하 지표는 아직 연결하지 않았어요. 이 보고서는 혼잡이나 효과를 수치로 쓰지 않아요.',
          ),
        ),
        _measure(const Msg('교통약자 동반·우도 숙박 방문객의 반입 허용과 필요한 증빙을 방문 전에 알려요.'), [
          UdoCite.permitted(udo, 'P1'),
          UdoCite.permitted(udo, 'P3'),
        ]),
        _measure(
          const Msg('렌터카 예약 단계에서 제1종 저공해자동차(전기·수소)가 제한에서 제외되는 점을 알려요.'),
          [UdoCite.exclusion(udo, 'R1-다'), UdoCite.definition(udo, 'R1-다')],
        ),
        _measure(
          const Msg('우도 안 원동기장치자전거·개인형 이동장치 대여 운행 제한을 도항선 대합실과 대여 현장에서 안내해요.'),
          [UdoCite.cond(udo, 'R2-나')],
        ),
        _measure(
          const Msg(
            '당일 방문 집중을 줄이는 체류형 상품(숙박객 반입 허용 활용)의 효과는 부하 지표를 연결한 뒤 평가해요.',
          ),
          [UdoCite.permitted(udo, 'P3')],
        ),
        _measure(
          const Msg(
            '방문객 총량·사전 예약 같은 수용력 관리 수단을 검토해요. 수집 대상 목록에는 우도 방문객 수를 제한하는 항목이 따로 없어요.',
          ),
        ),
        _measure(
          const Msg('보전지역 지정 고시와 지형도면을 공간 데이터로 연결해 위치 기반 판정을 할 수 있게 해요.'),
        ),
      ],
    ),
    ReportSection(
      id: 'planning',
      title: const Msg('3. 에코투어리즘 아이템 후보'),
      lead: const Msg(
        '아이템은 제안이에요. 판정은 카드에서 도출한 예비 판정이고 검수하지 않았어요. 수요·수익·혼잡 완화 효과는 근거가 없어 적지 않아요.',
      ),
      ideas: _ideas(today),
    ),
    _evidenceSection(udo),
  ];
}

List<ReportSection> _businessReport(String today, RCard udo, RCard cons) {
  final abs = jn(
    jm(jm(cons.targetArea?['designated_areas'])?['udo'])?['absolute_m2'],
  );
  return [
    ReportSection(
      id: 'planning',
      title: const Msg('1. 기획안과 규제 점검'),
      lead: const Msg(
        '기획안마다 걸리는 규제와 예비 판정이에요. 「판정 자세히 보기」로 근거와 사전 확인 목록을 볼 수 있어요.',
      ),
      ideas: _ideas(today),
    ),
    ReportSection(
      id: 'checklist',
      title: const Msg('2. 사전 확인 목록'),
      statements: [
        _unknown(
          abs != null
              ? Msg(
                  '기획 장소가 절대보전지역 안인지 지정 고시와 지형도면으로 먼저 확인하세요. 우도면에도 절대보전지역 {abs}가 있어요. 이 서비스는 구역 데이터를 연결하지 않았어요.',
                  {'abs': m2(abs)},
                )
              : const Msg(
                  '기획 장소가 절대보전지역 안인지 지정 고시와 지형도면으로 먼저 확인하세요. 이 서비스는 구역 데이터를 연결하지 않았어요.',
                ),
          [_areaCite(cons), ..._udoAreaCite(cons)],
          const ['N04'],
        ),
        _fact(
          const Msg(
            '절대보전지역에서 허가 대상인 행위는 신청서와 첨부 서류를 내고 도지사의 허가를 받아요. 특별한 사유가 없으면 5일 이내에 처분하고, 심의·협의 기간은 빼고 세요.',
          ),
          _procedureCites(cons),
        ),
        _fact(
          const Msg('허가 없이 하면 2년 이하의 징역 또는 2천만원 이하의 벌금, 그리고 원상회복 명령 대상이에요.'),
          _penaltyCites(cons),
        ),
        _fact(
          const Msg(
            '우도 안에서 대여 목적으로 운행하는 원동기장치자전거·개인형 이동장치는 운행제한 대상이에요. 이동수단 대여 사업을 기획할 때 먼저 보세요.',
          ),
          [UdoCite.cond(udo, 'R2-나')],
        ),
        _unknown(
          const Msg('천연기념물 「제주 우도 홍조단괴 해빈」과 우도해양도립공원의 행위제한은 카드가 없어 판정하지 않았어요.'),
          const [],
          const ['N02', 'N03'],
        ),
      ],
    ),
    ReportSection(
      id: 'status',
      title: const Msg('3. 규제 현황'),
      tables: [_cardTable()],
    ),
    _evidenceSection(udo),
  ];
}

List<ReportSection> _travelerReport(RCard udo) => [
  ReportSection(
    id: 'before-visit',
    title: const Msg('방문 전 확인'),
    statements: [
      _fact(
        const Msg(
          '제주 본섬 등 우도 밖 업체의 렌터카와 전세버스는 우도면에서 운행이 제한돼요. 전기·수소 렌터카와 승차정원 16인승 전세버스는 제외돼요.',
        ),
        [UdoCite.cond(udo, 'R1-다'), UdoCite.exclusion(udo, 'R1-다')],
      ),
      _fact(
        const Msg(
          '교통약자와 함께 가거나(65세 이상, 임신부, 7세 이하 아동 동반 등) 우도 숙박시설을 이용하면 렌터카 반입이 허용돼요. 신분증이나 증명 서류를 보여 줘야 해요.',
        ),
        [UdoCite.permitted(udo, 'P1'), UdoCite.permitted(udo, 'P3')],
      ),
      _fact(const Msg('우도 안에서 빌리는 전동킥보드와 원동기장치자전거는 운행이 제한돼요. 자전거는 제외돼요.'), [
        UdoCite.cond(udo, 'R2-나'),
        UdoCite.exclusion(udo, 'R2-나'),
      ]),
      _fact(const Msg('위반하면 과태료나 범칙금이 부과될 수 있어요.'), _penaltyCites(udo)),
      _unknown(
        Msg(
          '위 내용은 {until}까지의 공고문 기준이에요. 그 뒤의 공고 원문은 확보하지 못했어요. 가기 전에 제주특별자치도 공고나 현장 안내를 확인하세요.',
          {'until': udo.validUntil ?? '—'},
        ),
        const [],
        const ['N07'],
      ),
    ],
  ),
  _evidenceSection(udo),
];

const _titles = {
  'policy': '우도 지역 진단 보고서',
  'business': '우도 에코투어리즘 기획 점검표',
  'traveler': '우도 방문 전 안내',
};

List<({String cardId, String cardTitle, String question})> _questionsOf(
  Iterable<RCard> cards, [
  bool Function(String q)? keep,
]) => [
  for (final card in cards)
    for (final q in card.openQuestions)
      if (keep == null || keep(q))
        (cardId: card.cardId, cardTitle: card.title, question: q),
];

Report buildReport(String audience, String today) {
  final udo = rulesData.requireCard(udoVehicleCardId);
  final cons = rulesData.requireCard(conservationCardId);
  final sections = audience == 'traveler'
      ? _travelerReport(udo)
      : audience == 'business'
      ? _businessReport(today, udo, cons)
      : _policyReport(today, udo, cons);
  final citations = uniqueCitations([
    for (final s in sections)
      for (final st in s.statements) ...st.basis,
    for (final s in sections)
      for (final idea in s.ideas) ...idea.check.citations,
  ]);
  final cited = {for (final c in citations) c.cardId};
  return Report(
    scope: 'udo',
    audience: audience,
    title: Msg(_titles[audience] ?? _titles['policy']!),
    today: today,
    asOf: rulesData.dataAsOf(),
    disclaimer: const Msg(
      '이 보고서는 법률 자문이 아니에요. 규제 카드와 수집 대상 목록에서 확인한 것만 근거로 적었고, 확인하지 못한 것은 「확인 필요」로 표시했어요. 최종 확인은 소관 부서에 하세요.',
    ),
    sections: sections,
    openQuestions: _questionsOf(
      rulesData.cards.where((c) => cited.contains(c.cardId)),
    ),
    citations: citations,
  );
}

// ── 제주 전역 요약 ───────────────────────────────────────────
Cell _typeNamesCell(List<String> ids) {
  final names = [
    for (final id in ids) Msg(js(rulesData.getPlaceType(id)?['name']) ?? id),
  ];
  if (names.isEmpty) return const TextCell('—');
  return MsgCell(
    names
        .skip(1)
        .fold(names.first, (acc, n) => Msg('{a}, {b}', {'a': acc, 'b': n})),
  );
}

Report buildJejuReport(String today) {
  final cov = rulesData.coverage;
  final types = jml(cov?['types']);
  int count(Json t, String k) => (jn(jm(t['counts'])?[k]) ?? 0).toInt();
  final withCards = types.where((t) => count(t, 'cards') > 0).toList();
  final withoutCards = types.where((t) => count(t, 'cards') == 0).toList();
  final exp = expiring(today);
  final ended = exp.where((e) => e.state == ExpiryState.ended).toList();
  final soon = exp.where((e) => e.state == ExpiryState.endingSoon).toList();
  final total = rulesData.sources.length + rulesData.jejuSources.length;
  List<Json> unused(Json t) => [
    for (final s in jml(t['sources']))
      if (s['status'] != 'in_card') s,
  ];

  final sections = [
    ReportSection(
      id: 'coverage',
      title: const Msg('1. 장소 유형별 현황'),
      lead: const Msg(
        '행정구역이 아니라 장소 유형으로 나눠 봤어요. 유형마다 규제 카드가 몇 건인지, 모아 둔 문서 가운데 카드가 쓰지 않은 것이 몇 건인지예요.',
      ),
      tables: [
        ReportTable(
          caption: Msg('장소 유형 {n}개의 규제 카드와 수집 대상', {'n': types.length}),
          columns: const [
            Msg('장소 유형'),
            Msg('규제 카드'),
            Msg('검수 완료'),
            Msg('카드가 근거로 씀'),
            Msg('원문만 있음'),
            Msg('원문 없음'),
            Msg('제목만 확인한 후보'),
          ],
          rows: [
            for (final t in types)
              [
                MsgCell(Msg(js(t['name']) ?? '')),
                for (final k in const [
                  'cards',
                  'cards_verified',
                  'in_card',
                  'text_only',
                  'missing',
                  'candidates',
                ])
                  TextCell('${count(t, k)}'),
              ],
          ],
        ),
      ],
      statements: [
        _meta(
          Msg('장소 유형 {n}개 가운데 규제 카드가 있는 유형은 {a}개, 없는 유형은 {b}개예요.', {
            'n': types.length,
            'a': withCards.length,
            'b': withoutCards.length,
          }),
        ),
        if (withoutCards.isNotEmpty)
          _unknown(
            Msg(
              '카드가 없는 유형: {names}. 규제가 없다는 뜻이 아니에요. 문서는 모았지만 읽고 카드로 만들지 않아 이 화면은 판정하지 않아요.',
              {
                'names': [
                  for (final t in withoutCards) Msg(js(t['name']) ?? ''),
                ],
              },
            ),
          ),
        _meta(
          Msg(
            '수집 대상 {total}건(우도 목록 {udo}건, 제주 전역 목록 {jeju}건) 가운데 {n}건은 어느 유형에도 넣지 않았어요.',
            {
              'total': total,
              'udo': rulesData.sources.length,
              'jeju': rulesData.jejuSources.length,
              'n': jn(jm(cov?['totals'])?['sources_unassigned']) ?? 0,
            },
          ),
        ),
      ],
    ),
    ReportSection(
      id: 'cards',
      title: const Msg('2. 규제 카드 현황'),
      lead: const Msg(
        '규제의 내용은 규제 카드 탭에서 인용문과 함께 읽어요. 방문 전 체크와 기획 점검이 이 카드들로 판정해요.',
      ),
      tables: [
        ReportTable(
          caption: Msg('규제 카드 {n}건', {'n': rulesData.cards.length}),
          columns: const [
            Msg('규제'),
            Msg('장소 유형'),
            Msg('원문'),
            Msg('시행 상태'),
            Msg('기간'),
            Msg('근거 등급'),
          ],
          rows: [
            for (final card in rulesData.cards)
              [
                OriginalCell(card.title, pair: true),
                _typeNamesCell(card.placeTypes),
                OriginalCell(js(card.source['document']) ?? '', pair: true),
                _cellOf(labelMsg(statusLabel, card.enforcementStatus)),
                _periodCell(card),
                _cellOf(labelMsg(gradeLabel, card.evidenceGrade)),
              ],
          ],
        ),
      ],
    ),
    ReportSection(
      id: 'expiry',
      title: const Msg('3. 기간을 확인할 규제'),
      lead: Msg(
        '기간이 끝났거나 {days}일 안에 끝나는 규제, 끝나는 날이 날짜로 정해지지 않은 규제예요. 기준일은 {date}이에요.',
        {'days': 90, 'date': today},
      ),
      tables: [
        if (exp.isNotEmpty)
          ReportTable(
            caption: Msg('기간을 확인할 규제 {n}건', {'n': exp.length}),
            columns: const [
              Msg('규제'),
              Msg('대상 장소'),
              Msg('끝나는 날'),
              Msg('상태'),
              Msg('할 일'),
            ],
            rows: [
              for (final e in exp)
                [
                  OriginalCell(e.title, pair: true),
                  e.instance != null
                      ? OriginalCell(e.instance!)
                      : const MsgCell(Msg('카드 전체')),
                  e.validUntil != null
                      ? TextCell(e.validUntil!)
                      : e.until != null
                      ? OriginalCell(e.until!)
                      : const TextCell('—'),
                  MsgCell(Msg(expiryLabel[e.state]!)),
                  MsgCell(Msg(expiryAction[e.state]!)),
                ],
            ],
          ),
      ],
      statements: [
        if (ended.isNotEmpty)
          _unknown(
            Msg(
              '기간이 끝난 규제가 {n}건 있어요. 후속 고시·공고의 원문을 확인하기 전에는 시행 중이라고도, 끝났다고도 단정하지 않아요.',
              {'n': ended.length},
            ),
          ),
        if (soon.isNotEmpty)
          _unknown(
            Msg('{days}일 안에 기간이 끝나는 규제가 {n}건 있어요. 연장 고시가 나오는지 봐야 해요.', {
              'days': 90,
              'n': soon.length,
            }),
          ),
      ],
    ),
    ReportSection(
      id: 'gaps',
      title: const Msg('4. 아직 카드가 없는 규제'),
      lead: const Msg(
        '유형마다 모아 둔 문서 가운데 그 유형의 카드가 근거로 쓰지 않은 것과, 제목이나 존재만 확인한 것이에요. 이 화면은 이 문서들로 판정하지 않아요.',
      ),
      tables: [
        for (final t in types)
          if (unused(t).isNotEmpty || jml(t['candidates']).isNotEmpty)
            ReportTable(
              caption: Msg('{type} — 카드가 쓰지 않은 문서 {n}건, 후보 {m}건', {
                'type': Msg(js(t['name']) ?? ''),
                'n': unused(t).length,
                'm': jml(t['candidates']).length,
              }),
              columns: const [Msg('문서'), Msg('종류'), Msg('상태')],
              rows: [
                for (final s in unused(t))
                  [
                    OriginalCell(js(s['name']) ?? '', pair: true),
                    OriginalCell(js(s['doc_type']) ?? ''),
                    MsgCell(Msg(coverageStatusLabel[s['status']] ?? '')),
                  ],
                for (final c in jml(t['candidates']))
                  [
                    OriginalCell(js(c['name']) ?? '', pair: true),
                    const MsgCell(Msg('후보')),
                    candidateStatusLabel.containsKey(c['status'])
                        ? MsgCell(Msg(candidateStatusLabel[c['status']]!))
                        : TextCell(js(c['status']) ?? ''),
                  ],
              ],
            ),
      ],
      statements: [
        _unknown(
          const Msg(
            '다른 기관의 고시(제주시·서귀포시, 한라산국립공원관리소, 해양경찰 등)는 모으지 않았어요. 이 표에 없는 규제가 더 있을 수 있어요.',
          ),
        ),
      ],
    ),
    ReportSection(
      id: 'evidence',
      title: const Msg('근거와 한계'),
      statements: [
        _meta(_reviewedMsg(_reviewedJudgement)),
        _meta(
          const Msg(
            '장소 유형을 나눈 것과 문서를 유형에 넣은 것은 작성자의 판단이에요. 한 문서가 여러 유형에 들 수 있어요.',
          ),
        ),
        _unknown(
          const Msg('보전지역·도립공원·곶자왈처럼 구역으로 정해지는 규제는 구역 데이터가 없어 위치로 판정하지 않아요.'),
        ),
        _meta(_collectedMsg()),
      ],
    ),
  ];
  return Report(
    scope: 'jeju',
    audience: 'policy',
    title: const Msg('제주 전역 규제 현황 요약'),
    today: today,
    asOf: rulesData.dataAsOf(),
    disclaimer: const Msg(
      '이 보고서는 법률 자문이 아니에요. 무엇을 확인했고 무엇이 빠져 있는지를 적은 요약이에요. 「제주 전역」은 표에 있는 장소 유형과 문서까지를 뜻해요.',
    ),
    sections: sections,
    openQuestions: const [],
    citations: const [],
  );
}

// ── 시 보고서 ────────────────────────────────────────────────
Citation _entryCite(PlaceEntry e) =>
    citation(e.card, e.name, e.location, e.quote, e.locator, e.src);

List<Citation> _entryPeriodCite(PlaceEntry e) => e.periodQuote != null
    ? [
        citation(
          e.card,
          e.name,
          e.liftedOn ?? dateRange(e.validFrom, e.validUntil),
          e.periodQuote,
          e.locator,
          e.src,
        ),
      ]
    : const [];

Cell _noteCell(RCard card) {
  final note = js(card.targetArea?['note']);
  return note != null && note.isNotEmpty
      ? OriginalCell(note)
      : const TextCell('—');
}

Cell _entryPeriodCell(PlaceEntry e) {
  if (!(_has(e.validFrom) || _has(e.validUntil) || _has(e.until))) {
    return const MsgCell(Msg('기간 없음'));
  }
  return _has(e.until) && !_has(e.validUntil)
      ? OriginalCell('${e.validFrom ?? '…'} ~ ${e.until}')
      : TextCell(dateRange(e.validFrom, e.validUntil));
}

final _wholeJeju = RegExp('전역|지역을 한정하지 않');

Statement _jurisdictionStatement(RCard card) {
  final value = js(card.targetArea?['value']);
  final originals = [card.title, if (value != null && value.isNotEmpty) value];
  if (card.enforcementStatus == 'repealed') {
    final r = card.repeal;
    final cites = [
      _areaCite(card),
      if (js(r?['quote']) != null)
        citation(
          card,
          '폐지',
          js(r?['summary']) ?? '',
          r?['quote'],
          r?['locator'],
        ),
      if (js(card.validity?['quote']) != null) _validityCite(card),
    ];
    return _fact(
      const Msg(
        '이 카드의 대상 지역은 시로 나뉘어 있지 않아요. 이 규제는 폐지됐어요. 그 자리에 적용되는 현행 법률은 규제 카드 탭에서 확인하세요.',
      ),
      cites,
      const [],
      originals,
    );
  }
  if (_wholeJeju.hasMatch(value ?? '')) {
    return _fact(
      const Msg(
        '카드의 대상 지역 항목이 제주 전역이거나 지역을 한정하지 않아 이 시에도 적용돼요. 이 항목은 카드가 원문에서 정리한 값이고, 인용한 문장이 범위를 직접 적은 것은 아닐 수 있어요.',
      ),
      [_areaCite(card)],
      const [],
      originals,
    );
  }
  return _unknown(
    const Msg(
      '대상 지역이 행정구역이 아닌 범위로 정해져 있어요. 구역 자료가 없어 이 시의 어느 곳이 해당하는지 판정하지 않아요.',
    ),
    [_areaCite(card)],
    const [],
    originals,
  );
}

Statement _zoneStatement(RCard card) => _unknown(
  card.cardId == naturalParkCardId
      ? const Msg(
          '공원구역은 조례 별표에 말로 적혀 있고 도면은 카드에 없어요. 이 시의 어느 곳이 공원구역인지 판정하지 않아요. 이 시에 공원구역이 없다는 뜻이 아니에요.',
        )
      : const Msg(
          '구역 자료가 없어 이 시의 어느 땅이 해당하는지 판정하지 않아요. 이 시에 이 구역이 없다는 뜻이 아니에요.',
        ),
  [_areaCite(card)],
  const [],
  [card.title],
);

Report buildRegionReport(String id, String today) {
  final city = getCity(id);
  if (city == null) throw StateError('시가 없습니다: $id');
  final name = Msg(city.name);
  final entries = placeEntries();
  final here = entries.where((e) => e.city == id).toList();
  final active = here.where((e) => e.status != 'lifted').toList();
  final lifted = here.where((e) => e.status == 'lifted').toList();
  final unplaced = entries.where((e) => e.city == null).toList();
  final byCard = <RCard>[];
  for (final e in active) {
    if (!byCard.any((c) => c.cardId == e.card.cardId)) byCard.add(e.card);
  }
  final exp = <String, ExpiryItem>{
    for (final x in expiring(today))
      if (x.state != ExpiryState.untilNotice)
        '${x.cardId}|${x.instance ?? ''}': x,
  };
  ExpiryItem? expiryOf(PlaceEntry e) =>
      exp['${e.card.cardId}|${e.instance ?? ''}'];
  Cell entryStatusCell(PlaceEntry e) {
    final status = labelMsg(statusLabel, e.status);
    final x = expiryOf(e);
    return x != null
        ? MsgCell(
            Msg('{a}, {b}', {'a': status, 'b': Msg(expiryLabel[x.state]!)}),
          )
        : _cellOf(status);
  }

  final jurisdiction = rulesData.cards
      .where((c) => jurisdictionTypes.contains(js(c.targetArea?['type']) ?? ''))
      .toList();
  final zones = rulesData.cards.where(isZoneCard).toList();
  final manyCards = byCard.length > 1;

  final sections = [
    ReportSection(
      id: 'named',
      title: const Msg('1. 이 시에 이름으로 적힌 규제 장소'),
      lead: const Msg(
        '규제 카드가 이름으로 정한 장소 가운데 카드에 적힌 소재지가 이 시에 있는 곳이에요. 장소 이름과 소재지는 카드 원문 그대로예요.',
      ),
      tables: [
        if (active.isNotEmpty)
          ReportTable(
            caption: Msg('{region}에 소재지가 있는 규제 장소 {n}곳', {
              'region': name,
              'n': active.length,
            }),
            columns: [
              const Msg('장소'),
              const Msg('소재지'),
              const Msg('시행 상태'),
              const Msg('기간'),
              if (manyCards) const Msg('규제 카드'),
            ],
            rows: [
              for (final e in active)
                [
                  OriginalCell(e.name),
                  OriginalCell(e.location),
                  entryStatusCell(e),
                  _entryPeriodCell(e),
                  if (manyCards) OriginalCell(e.card.title),
                ],
            ],
          ),
      ],
      statements: [
        if (here.any((e) => e.location.contains('우도')))
          _meta(
            const Msg(
              '우도는 제주시에 속해 이 표에도 나와요. 우도만 자세히 본 보고서는 보고서 대상에서 「우도」를 고르면 볼 수 있어요.',
            ),
          ),
        for (final card in byCard)
          ...() {
            final list = active
                .where((e) => e.card.cardId == card.cardId)
                .toList();
            return [
              _fact(
                Msg('이 카드가 이 시의 장소 {n}곳을 이름으로 적었어요.', {'n': list.length}),
                [for (final e in list) _entryCite(e)],
                const [],
                [card.title],
              ),
              for (final e in list)
                if (expiryOf(e) case final x?)
                  _unknown(
                    x.state == ExpiryState.ended
                        ? Msg(
                            '이 장소의 제한 기간이 {date}에 끝났어요. 후속 고시·공고를 확인하기 전에는 시행 중이라고도, 끝났다고도 단정하지 않아요.',
                            {'date': x.validUntil ?? '—'},
                          )
                        : Msg('이 장소의 제한 기간이 {date}에 끝나요. 연장 고시가 나오는지 봐야 해요.', {
                            'date': x.validUntil ?? '—',
                          }),
                    [_entryCite(e)],
                    const [],
                    [e.name],
                  ),
            ];
          }(),
        for (final e in lifted)
          _fact(
            Msg('자연휴식년제가 {date}부터 해제된 오름이에요.', {'date': e.liftedOn ?? '—'}),
            [_entryCite(e), ..._entryPeriodCite(e)],
            const [],
            [e.name, e.card.title],
          ),
      ],
    ),
    ReportSection(
      id: 'jurisdiction',
      title: const Msg('2. 대상 지역을 시로 나누지 않은 규제'),
      lead: const Msg(
        '대상 지역을 제주시·서귀포시로 나누지 않은 카드예요. 제주 전역, 지역을 한정하지 않은 법률, 마을어장처럼 행정구역이 아닌 범위가 대상이에요.',
      ),
      tables: [
        if (jurisdiction.isNotEmpty)
          ReportTable(
            caption: Msg('대상 지역을 시로 나누지 않은 규제 카드 {n}건', {
              'n': jurisdiction.length,
            }),
            columns: const [
              Msg('규제'),
              Msg('대상 지역'),
              Msg('시행 상태'),
              Msg('카드 메모'),
            ],
            rows: [
              for (final card in jurisdiction)
                [
                  OriginalCell(card.title),
                  OriginalCell(js(card.targetArea?['value']) ?? '—'),
                  _cellOf(labelMsg(statusLabel, card.enforcementStatus)),
                  _noteCell(card),
                ],
            ],
          ),
      ],
      statements: [for (final c in jurisdiction) _jurisdictionStatement(c)],
    ),
    ReportSection(
      id: 'zones',
      title: const Msg('3. 구역으로 정해져 위치로 판정하지 않는 규제'),
      lead: const Msg(
        '보전지역·곶자왈·해수욕장·자연공원처럼 지정 고시와 도면으로 구역이 정해지는 규제예요. 이 앱은 구역 자료를 연결하지 않았어요.',
      ),
      tables: [
        if (zones.isNotEmpty)
          ReportTable(
            caption: Msg('구역으로 정해지는 규제 카드 {n}건', {'n': zones.length}),
            columns: const [Msg('규제'), Msg('대상 지역'), Msg('카드 메모')],
            rows: [
              for (final card in zones)
                [
                  OriginalCell(card.title),
                  OriginalCell(js(card.targetArea?['value']) ?? '—'),
                  _noteCell(card),
                ],
            ],
          ),
      ],
      statements: [for (final c in zones) _zoneStatement(c)],
    ),
    ReportSection(
      id: 'evidence',
      title: const Msg('근거와 한계'),
      statements: [
        _meta(
          _reviewedMsg(
            '규제 카드 {total}건 가운데 {n}건이 검수 전(모델 추출·미검수)이에요. 검수 전 카드에 근거한 서술은 사람이 원문과 대조하기 전의 것이에요.',
          ),
        ),
        _meta(
          const Msg(
            '제주시·서귀포시 구분은 이 앱이 카드에 적힌 소재지 글자로 나눈 것이에요. 시·읍·면 이름이 없으면 우도·추자·성산·마라처럼 잘 알려진 지명으로 나눴어요. 원본 자료는 행정구역이 아니라 장소 유형으로 나눠요.',
          ),
        ),
        if (unplaced.isNotEmpty)
          _meta(
            Msg(
              '한라산 탐방로처럼 소재지로 시를 정할 수 없는 장소 {n}곳은 어느 시 보고서에도 넣지 않았어요. 위치를 짐작해 넣지 않았어요. 제주 전역 보고서와 규제 카드 탭에서 확인하세요.',
              {'n': unplaced.length},
            ),
            [for (final e in unplaced) e.name],
          ),
        _unknown(
          const Msg(
            '다른 기관의 고시(제주시·서귀포시, 한라산국립공원관리소, 해양경찰 등)는 모으지 않았어요. 이 표에 없는 규제가 더 있을 수 있어요.',
          ),
        ),
        _meta(_collectedMsg()),
      ],
    ),
  ];
  final citations = uniqueCitations([
    for (final s in sections)
      for (final st in s.statements) ...st.basis,
  ]);
  final named = {for (final e in here) e.card.cardId};
  bool mentions(String q, List<PlaceEntry> list) =>
      list.any((e) => q.contains(e.name));
  final elsewhere = entries
      .where((e) => e.city != null && e.city != id)
      .toList();
  bool otherCityOnly(String q) =>
      (mentions(q, elsewhere) || (id != 'jeju-si' && q.contains('우도'))) &&
      !mentions(q, here);
  return Report(
    scope: id,
    audience: 'policy',
    title: Msg('{region} 규제 현황', {'region': name}),
    today: today,
    asOf: rulesData.dataAsOf(),
    disclaimer: const Msg(
      '이 보고서는 법률 자문이 아니에요. 카드에 적힌 소재지가 이 시에 있는 장소와 대상 지역을 시로 나누지 않은 카드만 적었고, 구역으로 정해지는 규제는 위치로 판정하지 않았어요. 최종 확인은 소관 부서에 하세요.',
    ),
    sections: sections,
    openQuestions: _questionsOf(
      rulesData.cards.where((c) => named.contains(c.cardId)),
      (q) => !otherCityOnly(q),
    ),
    citations: citations,
  );
}

/// 화면이 그리는 보고서.
Report buildScopeReport(String scope, String audience, String today) {
  if (scope == 'jeju') return buildJejuReport(today);
  if (scope == 'udo') return buildReport(audience, today);
  return buildRegionReport(scope, today);
}

/// 시마다 이름으로 적힌 장소 수 — 시험용.
Map<String, int> cityPlaceCounts() {
  final entries = placeEntries();
  return {
    for (final c in cities)
      c.value: entries.where((e) => e.city == c.value).length,
  };
}
