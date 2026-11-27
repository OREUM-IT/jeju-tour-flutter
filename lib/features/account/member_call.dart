/// Member-call helpers for the WP9 screens.
library;

import '../../auth/auth_controller.dart';
import '../../core/api/api_client.dart';

/// memberHeaders(expectedUser) (client/lib/auth.ts) from the controller's
/// own session state — the Bearer header for a member call. Throws
/// '로그인 후 이용해 주세요.' when signed out, or when the signed-in member is no
/// longer [expectedUser] (an account switch while the work was prepared).
Future<Map<String, String>> memberAuthHeaders(
  AuthController auth, [
  String? expectedUser,
]) async {
  final expected = expectedUser ?? auth.userId;
  final token = await auth.accessToken();
  if (token == null ||
      token.isEmpty ||
      expected == null ||
      auth.userId != expected) {
    throw ApiException(
      ApiClient.signInMessage,
      status: 401,
      failure: ApiFailure.unauthenticated,
    );
  }
  return {'Authorization': 'Bearer $token'};
}

/// errMsg(e) — the Korean message key of a failure.
String errorKey(Object e) => e is ApiException
    ? e.message
    : e is StateError
    ? e.message
    : '요청을 완료하지 못했습니다. 다시 시도해 주세요.';
