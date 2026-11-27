/// client/features/rules/format.ts — dates, money, areas, ordinance numbers.
library;

import '../../../core/kst.dart';
import '../../../i18n/format.dart' as f;

/// 오늘 날짜(KST, YYYY-MM-DD).
String todayKst([DateTime? now]) => Kst.today(now);

/// YYYY-MM-DD and a real calendar date.
bool isIsoDate(Object? value) => Kst.isIsoDate(value);

String dateRange(String? from, String? until) =>
    '${from ?? '…'} ~ ${until ?? '…'}';

/// 금액 — 한국어는 만원 단위, 다른 언어는 원 기호와 숫자.
String won(num amount, bool korean) => f.won(amount.round(), korean: korean);

/// 넓이 — 1069157 → "1,069,157㎡".
String m2(num n) => f.m2(n);

/// 조례 호 번호 — "3의2" → "제3호의2", "7" → "제7호".
String itemNo(String no) {
  final parts = no.split('의');
  final main = parts[0];
  final branch = parts.length > 1 ? parts[1] : '';
  return branch.isNotEmpty ? '제$main호의$branch' : '제$main호';
}
