/// Who is signed in, and their request headers — the small surface member
/// stores need (the shared [SavedPlansStore] and its tests).
library;

import 'package:flutter/foundation.dart';

import 'auth_controller.dart';
import 'member_headers.dart';

abstract class MemberSession implements Listenable {
  String? get userId;
  bool get loading;

  /// Bearer headers; throws '로그인 후 이용해 주세요.' when [owner] is no longer
  /// the session's member.
  Future<Map<String, String>> headers(String owner);
}

/// [MemberSession] over the Supabase [AuthController]. [headers] defaults to
/// [memberAuthHeaders] (the controller's own state, so test doubles of the
/// controller work too).
class AuthMemberSession implements MemberSession {
  AuthMemberSession(
    this.auth, {
    Future<Map<String, String>> Function(AuthController auth, String owner)?
    headers,
  }) : _headers = headers ?? memberAuthHeaders;
  final AuthController auth;
  final Future<Map<String, String>> Function(AuthController, String) _headers;

  @override
  String? get userId => auth.userId;
  @override
  bool get loading => auth.state.loading;
  @override
  Future<Map<String, String>> headers(String owner) => _headers(auth, owner);
  @override
  void addListener(VoidCallback l) => auth.addListener(l);
  @override
  void removeListener(VoidCallback l) => auth.removeListener(l);
}
