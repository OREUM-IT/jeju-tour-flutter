import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api/api_client.dart';
import '../models/exchange.dart';
import '../models/json.dart';

/// Approximate KRW rates for home-currency annotations
/// (client/lib/home-currency.ts ensureRates): cached 12 h in prefs
/// 'oreum-krw-rates'. A failure leaves only won amounts on screen.
///
/// The kept copy is read when the repository is created, not by the first
/// [ensure] as on the web (cachedRates + emit inside the first render):
/// [ensure] is first called from a build (HomeCurrency.annotate inside t()),
/// and announcing rates there is an error in Flutter and left that first
/// amount without its estimate. Read here, the first amount is drawn with
/// it and nothing is announced.
class ExchangeRatesRepository extends ChangeNotifier
    implements ValueListenable<KrwRates?> {
  ExchangeRatesRepository(this._api, this._prefs, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now {
    // Neither [_fetched] nor [_loading] is touched: rates kept without the
    // chosen currency are still re-fetched once.
    _rates = _cachedRates();
  }

  static const key = 'oreum-krw-rates';
  static const ttl = Duration(hours: 12);

  final ApiClient _api;
  final SharedPreferences _prefs;
  final DateTime Function() _now;
  KrwRates? _rates;
  bool _loading = false;
  bool _fetched = false;

  /// Whether this session already asked the server (home-currency.ts
  /// `fetched`): rates kept without the chosen currency are re-fetched once.
  bool get fetched => _fetched;

  @override
  KrwRates? get value => _rates;
  Map<String, double>? get perUnit => _rates?.perUnit;
  String get basisDate => _rates?.basisDate ?? '';

  KrwRates? _cachedRates() {
    try {
      final s = _prefs.getString(key);
      final c = s == null ? null : KrwRates.fromJson(jsonDecode(s));
      if (c != null && _now().difference(c.at) < ttl) return c;
    } catch (_) {}
    return null;
  }

  /// Asks the server once, when no kept copy younger than 12 h was found at
  /// creation; [fresh] asks even though rates are in use.
  Future<void> ensure({bool fresh = false}) async {
    if ((_rates != null && !fresh) || _loading) return;
    _loading = true;
    _fetched = true;
    try {
      final result = ExchangeRatesResult(
        asMap(await _api.get('/exchange-rates')),
      );
      final s = result.snapshot;
      if (s == null) return;
      final map = s.perUnit;
      if (map.isEmpty) return;
      _rates = KrwRates(at: _now(), basisDate: s.basisDate, perUnit: map);
      try {
        await _prefs.setString(key, jsonEncode(_rates!.toJson()));
      } catch (_) {}
      notifyListeners();
    } catch (_) {
      // Won amounts only.
    } finally {
      _loading = false;
    }
  }

  /// Full GET /api/exchange-rates result (travel-info exchange screen).
  Future<ExchangeRatesResult> fetchResult() async =>
      ExchangeRatesResult(asMap(await _api.get('/exchange-rates')));
}
