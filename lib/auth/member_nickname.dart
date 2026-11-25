import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/api/api_client.dart';
import '../models/json.dart';
import 'auth_controller.dart';
import 'member_headers.dart';

/// The member's nickname for the header greeting (client/lib/member-nickname.ts).
/// GET /api/member/profile once per signed-in member; [publish] (after the
/// account screen or the Naver sync saved a nickname) replaces it at once
/// and wins over a slower initial fetch. Only the nickname is kept — never
/// the profile's private contact fields.
class MemberNicknameService extends ChangeNotifier {
  MemberNicknameService(this._api, this._auth) {
    _auth.addListener(_authChanged);
    _authChanged();
  }

  final ApiClient _api;
  final AuthController _auth;

  String? _userId;
  ({String userId, String nickname})? _value;
  CancelToken? _cancel;
  bool _disposed = false;

  /// '' while unknown or signed out.
  String get nickname {
    final v = _value;
    return _userId != null && v != null && v.userId == _userId
        ? v.nickname
        : '';
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _authChanged() {
    final id = _auth.userId;
    if (id == _userId) return;
    _cancel?.cancel();
    _cancel = null;
    _userId = id;
    _value = null;
    _notify();
    if (id != null) unawaited(_fetch(id));
  }

  Future<void> _fetch(String userId) async {
    final cancel = _cancel = CancelToken();
    try {
      final headers = await memberHeaders(_auth, userId);
      final data = await _api.get(
        '/member/profile',
        headers: headers,
        cancel: cancel,
      );
      final nick = asMap(data)['nickname'];
      if (cancel.isCancelled || nick is! String) return;
      if (_auth.userId == userId) {
        _value = (userId: userId, nickname: nick);
        _notify();
      }
    } catch (_) {
      // The account button stays usable when the profile cannot be loaded.
    }
  }

  /// publishMemberNickname — a nickname that was just saved.
  void publish(String userId, String nickname) {
    if (userId != _userId || _auth.userId != userId) return;
    // A slower initial fetch must not replace a nickname just saved.
    _cancel?.cancel();
    _value = (userId: userId, nickname: nickname);
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancel?.cancel();
    _auth.removeListener(_authChanged);
    super.dispose();
  }
}
