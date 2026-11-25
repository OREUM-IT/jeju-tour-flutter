import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Where to send the traveller after signing in (client/lib/account-return.ts).
/// Only internal destinations.
enum AccountReturn {
  courseSave('course-save'),
  saved('saved'),
  themeCreate('theme-create'),
  ecoStamps('eco-stamps');

  const AccountReturn(this.id);
  final String id;

  static AccountReturn? tryParse(Object? id) {
    for (final r in values) {
      if (r.id == id) return r;
    }
    return null;
  }
}

/// Remembers the traveller's task across an auth redirect — `{target, at}` in
/// prefs `oreum-account-return` with a 30-minute TTL. The web keeps it in
/// sessionStorage; the app persists it because the OS may kill the app while
/// the browser is open.
class AccountReturnStore {
  AccountReturnStore(this._prefs, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  static const key = 'oreum-account-return';
  static const ttl = Duration(minutes: 30);

  final SharedPreferences? _prefs;
  final DateTime Function() _now;

  void remember(AccountReturn? target) {
    try {
      if (target != null) {
        _prefs?.setString(
          key,
          jsonEncode({
            'target': target.id,
            'at': _now().millisecondsSinceEpoch,
          }),
        );
      } else {
        _prefs?.remove(key);
      }
    } catch (_) {
      // A blocked store must not prevent login.
    }
  }

  AccountReturn? read() {
    try {
      final raw = _prefs?.getString(key);
      if (raw == null) return null;
      final v = jsonDecode(raw);
      if (v is! Map || v['at'] is! num) return null;
      final target = AccountReturn.tryParse(v['target']);
      final age = _now().millisecondsSinceEpoch - (v['at'] as num);
      if (target != null && age >= 0 && age < ttl.inMilliseconds) return target;
    } catch (_) {
      // Ignore malformed state.
    }
    return null;
  }

  /// Reads and clears.
  AccountReturn? take() {
    final target = read();
    remember(null);
    return target;
  }
}
