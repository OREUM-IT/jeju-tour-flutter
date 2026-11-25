import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show Session, UserIdentity;

import '../core/api/api_client.dart';
import '../models/json.dart';

/// The session fields the Naver sync needs (a Supabase Session in the app).
typedef NaverSyncSession = ({
  String userId,
  String accessToken,
  String? providerToken,
  String? lastSignInAt,
  List<String> identityProviders,
  List<String> appProviders,
});

/// Naver sign-in members: right after a sign-in, once, fill the empty
/// nickname / name of the account from the Naver profile (client/lib/
/// naver-profile.ts). Supabase (OIDC) keeps only the Naver member id, so the
/// server reads the profile with the session's Naver access token
/// (`provider_token`): POST /api/member/profile/naver. Values the member
/// edited are never overwritten. A successful update publishes the nickname
/// so the header greeting changes at once.
class NaverProfileSync {
  NaverProfileSync(this._api, {SharedPreferences? prefs, this.onNickname})
    : _prefs = prefs;

  final ApiClient _api;
  final SharedPreferences? _prefs;

  /// publishMemberNickname(userId, nickname).
  final void Function(String userId, String nickname)? onNickname;

  final _done = <String>{};

  static String keyFor(NaverSyncSession s) =>
      'oreum-naver-sync:${s.userId}:${s.lastSignInAt ?? ''}';

  /// From a Supabase session.
  static NaverSyncSession fromSession(Session session) => (
    userId: session.user.id,
    accessToken: session.accessToken,
    providerToken: session.providerToken,
    lastSignInAt: session.user.lastSignInAt,
    identityProviders: [
      for (final i in session.user.identities ?? const <UserIdentity>[])
        i.provider,
    ],
    appProviders: asStrings(session.user.appMetadata['providers']),
  );

  /// Returns true when the server call was made.
  Future<bool> sync(NaverSyncSession s) async {
    final token = s.providerToken;
    final naver =
        s.identityProviders.contains('custom:naver') ||
        s.appProviders.contains('custom:naver');
    if (token == null || token.isEmpty || !naver) return false;
    // Once per sign-in (same last sign-in time).
    final key = keyFor(s);
    if (_done.contains(key)) return false;
    try {
      if (_prefs?.getBool(key) == true) return false;
      await _prefs?.setBool(key, true);
    } catch (_) {}
    _done.add(key);
    try {
      final j = await _api.requestEnvelope(
        'POST',
        '/member/profile/naver',
        body: {'providerToken': token},
        headers: {'Authorization': 'Bearer ${s.accessToken}'},
      );
      final nick = asMap(j['data'])['nickname'];
      if (j['updated'] == true && nick is String) {
        onNickname?.call(s.userId, nick);
      }
    } catch (_) {
      // Tried again at the next sign-in.
    }
    return true;
  }
}
