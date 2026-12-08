/// 개인정보처리방침 주소 (client/lib/privacy.ts PRIVACY_URL).
///
/// The server sends `legal/privacy.html` as `/privacy` (src/server.ts). The
/// address is always the production site's — like the web's Capacitor app,
/// which puts the server origin in front — and not `ApiConfig.siteOrigin()`:
/// on a Flutter web deployment that is the Flutter host, which answers
/// `/privacy` with the app itself. It opens in the external browser.
library;

import 'api/api_config.dart';

const privacyUrl = '${ApiConfig.productionOrigin}/privacy';
