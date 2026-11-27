/// 저장한 등반 일정 — App.tsx `useFetch<SavedProduct[]>('/products', token)`:
/// the header's 내 여행 count and the list the 내 여행 / 등반 플래너 screens
/// reload after saving. Signed out = empty.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../auth/auth_controller.dart';
import '../auth/auth_providers.dart';
import '../core/api/api_client.dart';
import '../data/providers.dart';
import '../models/plan.dart';

class SavedProductsStore extends ChangeNotifier {
  SavedProductsStore(this._api, this._auth) {
    _auth.addListener(_onAuth);
    _user = _auth.state.userId;
    if (_user != null) unawaited(reload());
  }

  final ApiClient _api;
  final AuthController _auth;
  String? _user;
  int _seq = 0;

  List<SavedProduct> items = const [];
  bool loading = false;
  Object? error;

  int get count => items.length;

  void _onAuth() {
    final next = _auth.state.userId;
    if (next == _user) return;
    _user = next;
    items = const [];
    error = null;
    notifyListeners();
    if (next != null) unawaited(reload());
  }

  /// saved.reload — refetch (no-op when signed out).
  Future<void> reload() async {
    if (_user == null) return;
    final seq = ++_seq;
    loading = true;
    notifyListeners();
    try {
      final data = await _api.get('/products', auth: ApiAuth.required);
      if (seq != _seq) return;
      items = SavedProduct.listFrom(data);
      error = null;
    } catch (e) {
      if (seq != _seq) return;
      error = e;
    } finally {
      if (seq == _seq) {
        loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuth);
    super.dispose();
  }
}

final savedProductsProvider = ChangeNotifierProvider<SavedProductsStore>(
  (ref) => SavedProductsStore(
    ref.watch(apiClientProvider),
    ref.read(authControllerProvider),
  ),
);
