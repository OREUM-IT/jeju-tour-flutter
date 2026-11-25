import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Jeju time — Korea Standard Time (UTC+9, no daylight saving). Overseas
/// devices see the same Jeju "today" as the server (client/lib/kst.ts and
/// course/schedule.ts todayKst).
abstract final class Kst {
  static const offset = Duration(hours: 9);
  static final _iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  /// The instant shifted so that its UTC fields read as KST wall time.
  static DateTime wall([DateTime? now]) =>
      (now ?? DateTime.now()).toUtc().add(offset);

  /// 'YYYY-MM-DD' in Jeju.
  static String today([DateTime? now]) => isoDate(wall(now));

  /// Minutes since Jeju midnight.
  static int nowMinute([DateTime? now]) {
    final k = wall(now);
    return k.hour * 60 + k.minute;
  }

  /// Weekday in Jeju, 0 = Sunday (JS getUTCDay).
  static int weekday([DateTime? now]) => wall(now).weekday % 7;

  /// [KstNow] for the given instant.
  static KstNow now([DateTime? now]) {
    final k = wall(now);
    return KstNow(isoDate(k), k.hour * 60 + k.minute, k.weekday % 7);
  }

  /// UTC fields of [d] as 'YYYY-MM-DD'.
  static String isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${_pad2(d.month)}-${_pad2(d.day)}';

  /// Instant (ISO string or epoch ms) → Jeju 'YYYY-MM-DD HH:MM'; '' when
  /// unreadable (kstStamp).
  static String stamp(Object? at) {
    DateTime? t;
    if (at is int) {
      t = DateTime.fromMillisecondsSinceEpoch(at, isUtc: true);
    } else if (at is num && at.isFinite) {
      t = DateTime.fromMillisecondsSinceEpoch(at.round(), isUtc: true);
    } else if (at is String) {
      t = DateTime.tryParse(at);
    } else if (at is DateTime) {
      t = at;
    }
    if (t == null) return '';
    final k = wall(t);
    return '${isoDate(k)} ${_pad2(k.hour)}:${_pad2(k.minute)}';
  }

  /// Parses 'YYYY-MM-DD' as a UTC calendar date (null when invalid, e.g.
  /// 2026-02-30).
  static DateTime? parseDate(String? iso) {
    final m = iso == null ? null : _iso.firstMatch(iso);
    if (m == null) return null;
    final y = int.parse(m[1]!), mo = int.parse(m[2]!), d = int.parse(m[3]!);
    final dt = DateTime.utc(y, mo, d);
    return dt.year == y && dt.month == mo && dt.day == d ? dt : null;
  }

  static bool isIsoDate(Object? v) => v is String && parseDate(v) != null;

  /// Calendar arithmetic in UTC (no DST surprises): addDays('2026-12-31', 1)
  /// = '2027-01-01'.
  static String addDays(String iso, int n) {
    final d = parseDate(iso);
    if (d == null) throw FormatException('Invalid date', iso);
    return isoDate(DateTime.utc(d.year, d.month, d.day + n));
  }

  /// Whole days from [a] to [b] (negative when b is earlier).
  static int daysBetween(String a, String b) {
    final da = parseDate(a), db = parseDate(b);
    if (da == null || db == null) {
      throw FormatException('Invalid date', '$a/$b');
    }
    return (db.difference(da).inHours / 24).round();
  }

  /// Weekday of a calendar date, 0 = Sunday (independent of device zone).
  static int weekdayOf(String iso) {
    final d = parseDate(iso);
    if (d == null) throw FormatException('Invalid date', iso);
    return d.weekday % 7;
  }

  /// 'HH:MM' for minutes since midnight (wraps past 24 h).
  static String hhmm(int minutes) {
    final m = ((minutes % 1440) + 1440) % 1440;
    return '${_pad2(m ~/ 60)}:${_pad2(m % 60)}';
  }

  /// Minutes since midnight for 'HH:MM' (null when invalid).
  static int? minutesOf(String? hhmm) {
    final m = hhmm == null
        ? null
        : RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$').firstMatch(hhmm);
    return m == null ? null : int.parse(m[1]!) * 60 + int.parse(m[2]!);
  }

  static String _pad2(int v) => v.toString().padLeft(2, '0');
}

/// Jeju now: date 'YYYY-MM-DD', minutes since midnight, weekday (0 = Sun).
@immutable
class KstNow {
  const KstNow(this.date, this.min, this.wd);
  final String date;
  final int min;
  final int wd;
  @override
  bool operator ==(Object other) =>
      other is KstNow &&
      other.date == date &&
      other.min == min &&
      other.wd == wd;
  @override
  int get hashCode => Object.hash(date, min, wd);
  @override
  String toString() => 'KstNow($date, $min, $wd)';
}

/// Screen clock: re-reads Jeju time every 30 s and on app resume, and only
/// notifies when the minute (or date) changed — like useKstNow/useTodayKst.
class KstClock extends ChangeNotifier
    with WidgetsBindingObserver
    implements ValueListenable<KstNow> {
  KstClock({
    DateTime Function()? clock,
    Duration tick = const Duration(seconds: 30),
    bool observeLifecycle = true,
  }) : _clock = clock ?? DateTime.now {
    _value = Kst.now(_clock());
    _timer = Timer.periodic(tick, (_) => refresh());
    if (observeLifecycle) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    }
  }

  final DateTime Function() _clock;
  late KstNow _value;
  Timer? _timer;
  bool _observing = false;

  @override
  KstNow get value => _value;
  String get today => _value.date;

  /// Re-reads the clock; notifies only when the minute changed.
  void refresh() {
    final n = Kst.now(_clock());
    if (n == _value) return;
    _value = n;
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_observing) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
