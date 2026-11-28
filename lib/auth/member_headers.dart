import '../core/api/api_client.dart';
import 'auth_controller.dart';

/// memberHeaders(expectedUser) — JSON + Bearer headers for a member call,
/// with the owner guard: when there is no session, or the session (after a
/// token refresh) belongs to another member than [expectedUser] — an account
/// switch while the request was being prepared — it throws
/// '로그인 후 이용해 주세요.'.
///
/// [expectedUser] defaults to the current member; pass the owner captured
/// when the work started.
Future<Map<String, String>> memberHeaders(
  AuthController auth, [
  String? expectedUser,
]) async {
  final expected = expectedUser ?? auth.userId;
  final token = await auth.accessToken();
  final session = auth.auth?.currentSession;
  if (token == null ||
      token.isEmpty ||
      session == null ||
      expected == null ||
      session.user.id != expected) {
    throw ApiException(
      ApiClient.signInMessage,
      status: 401,
      failure: ApiFailure.unauthenticated,
    );
  }
  return {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'};
}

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
