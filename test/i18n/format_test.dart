import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';

void main() {
  test('minToHM per locale (format.ts)', () {
    const want = {
      AppLocale.ko: ['1시간 30분', '45분', '2시간'],
      AppLocale.en: ['1h 30m', '45m', '2h'],
      AppLocale.ja: ['1時間30分', '45分', '2時間'],
      AppLocale.zh: ['1小时30分', '45分', '2小时'],
      AppLocale.zhTW: ['1小時30分', '45分', '2小時'],
      AppLocale.yue: ['1小時30分鐘', '45分鐘', '2小時'],
      AppLocale.th: ['1 ชม. 30 นาที', '45 นาที', '2 ชม.'],
      AppLocale.id: ['1 jam 30 mnt', '45 mnt', '2 jam'],
      AppLocale.ms: ['1 jam 30 min', '45 min', '2 jam'],
    };
    want.forEach((l, w) {
      expect(
        [minToHM(90, l), minToHM(45, l), minToHM(120, l)],
        w,
        reason: l.code,
      );
    });
    expect(durLabel(0, AppLocale.ko), '0분');
    expect(durLabel(-5, AppLocale.yue), '0分鐘');
    expect(durLabel(75, AppLocale.en), '1h 15m');
    expect(fmtMin(null), '-');
  });

  test(
    'dateLabel and weekday use the calendar date (KST), not the device zone',
    () {
      const iso = '2026-11-16'; // a Monday
      expect(dateLabel(iso, AppLocale.ko), '11월 16일(월)');
      expect(dateLabel(iso, AppLocale.en), 'Nov 16 (Mon)');
      expect(dateLabel(iso, AppLocale.ja), '11月16日(月)');
      expect(dateLabel(iso, AppLocale.zh), '11月16日(周一)');
      expect(dateLabel(iso, AppLocale.zhTW), '11月16日(週一)');
      expect(dateLabel(iso, AppLocale.yue), '11月16日(星期一)');
      expect(dateLabel(iso, AppLocale.th), '16 พ.ย. (จ.)');
      expect(dateLabel(iso, AppLocale.id), '16 Nov (Sen)');
      expect(dateLabel(iso, AppLocale.ms), '16 Nov (Isn)');
      expect(weekday('2026-11-22', AppLocale.ms), 'Ahd');
      expect(weekday('2026-11-22', AppLocale.ko), '일');
      expect(tomorrow(DateTime.utc(2026, 11, 24, 15, 30)), '2026-11-26');
    },
  );

  test('stampLabel, hm helpers, won and m2', () {
    expect(stampLabel('202611171200', AppLocale.en), '11/17 12:00');
    expect(stampLabel('202611171200', AppLocale.id), '17/11 12:00');
    expect(stampLabel('2026', AppLocale.en), '–');
    expect(hmToMin('09:30'), 570);
    expect(hmToMin('9'), 540);
    expect(minToHMs(-30), '23:30');
    expect(minToHMs(1500), '01:00');
    expect(won(30000, korean: true), '3만원');
    expect(won(12500, korean: true), '12,500원');
    expect(won(12500, korean: false), '₩12,500');
    expect(m2(1069157), '1,069,157㎡');
    expect(m2(12.5), '12.5㎡');
  });

  test("nightsLabel goes through the '{n}박 {m}일' key", () {
    final i18n = I18n()
      ..putDictionary(AppLocale.en, {'{n}박 {m}일': '{n} nights {m} days'});
    I18n.install(i18n);
    addTearDown(() => I18n.install(I18n()));
    expect(nightsLabel(2, AppLocale.ko), '2박 3일');
    expect(nightsLabel(2, AppLocale.en), '2 nights 3 days');
  });
}
