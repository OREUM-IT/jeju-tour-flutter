import 'package:flutter/foundation.dart';

/// Public configuration shared by every API call.
///
/// The OREUM IT server (https://www.oreumit.com) remains the backend. Never use
/// the apex domain (oreumit.com): it 308-redirects and drops request bodies.
/// Only public values live here (the Supabase publishable key is public by
/// design, see src/shared/supabase.ts in the web source).
abstract final class ApiConfig {
  /// The production site. Static assets (dictionaries, airline-data.json …) are
  /// served from `<siteOrigin>/assets/…`.
  static const productionOrigin = 'https://www.oreumit.com';

  /// Override with `--dart-define=API_BASE_URL=https://host/api/`.
  static const _configuredBase = String.fromEnvironment('API_BASE_URL');

  /// Override with `--dart-define=SITE_ORIGIN=https://host`.
  static const _configuredSite = String.fromEnvironment('SITE_ORIGIN');

  /// The Seoul (ap-northeast-2) project the service moved to on 2026-11-30;
  /// both values are copied from src/shared/supabase.ts and change together.
  static const supabaseUrl = 'https://siwuksvbbcdojsvmkffz.supabase.co';
  static const supabasePublishableKey =
      'sb_publishable_ZjUWFQ5UCxYYtvbyTwG6lw_o3LgMQeo';

  /// Default request timeout (web: none; app: 60 s).
  static const defaultTimeout = Duration(seconds: 60);

  /// POST /api/plan can take up to ~120 s.
  static const planTimeout = Duration(seconds: 120);

  /// /api/course/overtourism* (AI gateway).
  static const overtourismTimeout = Duration(seconds: 90);

  /// KMA reads (client/lib/kma-client.ts uses AbortSignal.timeout(35000)).
  static const kmaTimeout = Duration(seconds: 35);

  /// Hub place restore (usePlaces.ts restorePlace, 30 s).
  static const hubPlaceTimeout = Duration(seconds: 30);

  /// Base URL ending in `/api/`.
  /// - `--dart-define=API_BASE_URL` wins;
  /// - Flutter web: same-origin `/api/` (vercel.json / scripts/preview.py proxy
  ///   to https://www.oreumit.com);
  /// - native: https://www.oreumit.com/api/.
  static Uri baseUri() {
    final base = _configuredBase.isNotEmpty
        ? _configuredBase
        : kIsWeb
        ? '${Uri.base.origin}/api/'
        : '$productionOrigin/api/';
    return Uri.parse(base.endsWith('/') ? base : '$base/');
  }

  /// Origin for static site assets (`/assets/i18n/*.json`, `/assets/data/*`).
  static Uri siteOrigin() {
    if (_configuredSite.isNotEmpty) return Uri.parse(_configuredSite);
    return Uri.parse(kIsWeb ? Uri.base.origin : productionOrigin);
  }

  /// GET paths readable without a member session (client/lib/api.ts
  /// `publicRead`). The Bearer token is not attached to these.
  static bool isPublicRead(String method, String path) {
    if (method.toUpperCase() != 'GET') return false;
    var p = path.split('?').first;
    if (!p.startsWith('/')) p = '/$p';
    const exact = {'/course/places', '/weather', '/meta', '/bike'};
    const prefixes = [
      '/course/hub/',
      '/course/catalogue/',
      '/course/transport/',
      '/kma/',
      '/bike/',
    ];
    return exact.contains(p) || prefixes.any(p.startsWith);
  }

  /// Whether [target] is inside the API base [base] — the scope of the
  /// record-owner cookie (`Path=/api`, src/record-access.ts). On native every
  /// such call carries it.
  static bool isUnderBase(Uri base, Uri target) =>
      target.scheme == base.scheme &&
      target.host == base.host &&
      target.port == base.port &&
      target.path.startsWith(base.path);

  /// Community calls carry the guest cookie (src/community.ts).
  static bool isCommunityPath(String path) {
    var p = path.split('?').first;
    if (!p.startsWith('/')) p = '/$p';
    return p == '/community' || p.startsWith('/community/');
  }
}
