import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/json.dart';
import '../models/meta.dart';

/// Social sign-in providers (client/lib/social-auth.ts SOCIAL_PROVIDERS).
/// `custom:naver` and `custom:line*` are Supabase custom (OIDC) providers;
/// LINE has one channel per region (src/shared/line-regions.ts).
enum SocialProvider {
  google('google'),
  kakao('kakao'),
  naver('custom:naver'),
  line('custom:line'),
  lineTw('custom:line-tw'),
  lineTh('custom:line-th');

  const SocialProvider(this.id);

  /// The Supabase provider identifier (also `identities[].provider`).
  final String id;

  /// Shown only while enabled (CUSTOM_PROVIDERS).
  bool get isCustom => id.startsWith('custom:');
  bool get isLine => this == line || this == lineTw || this == lineTh;

  /// Extra authorize parameters (beginSocialAuth):
  /// - Google always shows the account chooser;
  /// - Kakao: an empty scope asks for the consent items configured on Kakao
  ///   (none), so members are identified by their Kakao ID only, and
  ///   `prompt=login` opens Kakao's account screen;
  /// - Naver and LINE use the scopes configured on the Supabase provider.
  Map<String, String> get queryParams => switch (this) {
    google => const {'prompt': 'select_account'},
    kakao => const {'scope': '', 'prompt': 'login'},
    _ => const {},
  };

  static SocialProvider? tryParse(Object? id) {
    for (final p in values) {
      if (p.id == id) return p;
    }
    return null;
  }
}

/// LINE login regions — jp = custom:line, tw = custom:line-tw, th = custom:line-th.
enum LineRegion {
  jp('jp', SocialProvider.line, '일본'),
  tw('tw', SocialProvider.lineTw, '대만'),
  th('th', SocialProvider.lineTh, '태국');

  const LineRegion(this.id, this.provider, this.label);
  final String id;
  final SocialProvider provider;

  /// Korean label (an i18n key).
  final String label;

  /// Default region for a screen language (LINE_REGION_BY_LOCALE).
  static LineRegion? forLocale(String locale) => switch (locale) {
    'ja' => jp,
    'zh-TW' => tw,
    'th' => th,
    _ => null,
  };

  /// Enabled regions, the screen language's region first (SocialAuth.tsx).
  static List<LineRegion> ordered(
    Map<SocialProvider, bool> providers,
    String locale,
  ) {
    final first = forLocale(locale)?.provider;
    final on = values.where((r) => providers[r.provider] == true).toList();
    // Stable sort: the locale's region first, the rest in table order.
    return [
      ...on.where((r) => r.provider == first),
      ...on.where((r) => r.provider != first),
    ];
  }
}

/// What the two sources behind the buttons have answered so far, and the
/// web's rules over them (SocialAuth.tsx `external` · `config` ·
/// `settingsError`, `on()` and `waiting()`).
///
/// Supabase `/auth/v1/settings` (Google · 카카오, and custom providers it
/// lists) and the server's `/api/config` (네이버 · LINE) are asked together
/// and each answer is used as soon as it arrives.
@immutable
class SocialSwitches {
  const SocialSwitches({
    this.external,
    this.settingsError = false,
    this.configAnswered = false,
    this.config,
  });

  /// The `external` object of the Supabase settings; null while there is no
  /// answer (still asking, or the call failed — then [settingsError]).
  final Map<String, Object?>? external;

  /// The settings call failed (HTTP error, unreadable body, 10 s).
  final bool settingsError;

  /// `/api/config` has answered; [config] is then null when it could not be
  /// read (the web's `undefined` → `null` / value).
  final bool configAnswered;
  final AppConfig? config;

  /// The `external` of a settings body (anything odd counts as "all off").
  static Map<String, Object?> externalOf(Object? settings) =>
      asMap(asMap(settings)['external']);

  SocialSwitches withSettings(Object? settings) => SocialSwitches(
    external: externalOf(settings),
    configAnswered: configAnswered,
    config: config,
  );

  SocialSwitches withSettingsError() => SocialSwitches(
    external: external,
    settingsError: true,
    configAnswered: configAnswered,
    config: config,
  );

  SocialSwitches withConfig(AppConfig? answer) => SocialSwitches(
    external: external,
    settingsError: settingsError,
    configAnswered: true,
    config: answer,
  );

  /// on() — 누를 수 있는 수단. Google · 카카오 count as enabled until a
  /// settings answer arrives (they are the always-on basics) and are off
  /// when the answer says so or the call failed. 네이버 · LINE need a "yes":
  /// listed in the Supabase settings, or enabled by `/api/config` alone.
  bool on(SocialProvider p) {
    final lineProviders = config?.lineProviders;
    return external?[p.id] == true ||
        (!p.isCustom && external == null && !settingsError) ||
        (p == SocialProvider.naver && config?.naverLogin == true) ||
        (p.isLine &&
            ((lineProviders?.contains(p.id) ?? false) ||
                (p == SocialProvider.line &&
                    config?.lineLogin == true &&
                    lineProviders == null)));
  }

  /// waiting() — 아직 답을 기다리는 네이버 · LINE: the place is shown but
  /// cannot be pressed (once both answers say "off" the place goes away).
  bool waiting(SocialProvider p) =>
      !on(p) && (!configAnswered || (external == null && !settingsError));

  /// '준비 중' — only Google · 카카오, and only once a settings answer says
  /// they are off (not while waiting and not after a failed call).
  bool notReady(SocialProvider p) =>
      external != null && p != SocialProvider.naver && !on(p);

  /// [on] for every provider (the input of [LineRegion.ordered]).
  Map<SocialProvider, bool> get enabled => {
    for (final p in SocialProvider.values) p: on(p),
  };
}

/// A social sign-in or link started on this device (SocialAttempt). The OS
/// may kill the app during the browser round trip, so it is persisted with a
/// 30-minute TTL.
@immutable
class SocialAttempt {
  const SocialAttempt({
    required this.provider,
    required this.owner,
    required this.startedAt,
  });

  static const ttl = Duration(minutes: 30);
  static const prefKey = 'oreum-social-attempt';

  final SocialProvider provider;

  /// The member linking a new provider; null for a sign-in.
  final String? owner;

  /// Epoch milliseconds.
  final int startedAt;

  String encode() => jsonEncode({
    'provider': provider.id,
    'owner': owner,
    'startedAt': startedAt,
  });

  /// readAttempt — null unless the provider is known, the owner is a string
  /// or null, and it started within the last 30 minutes.
  static SocialAttempt? decode(String? raw, {DateTime? now}) {
    if (raw == null) return null;
    try {
      final a = jsonDecode(raw);
      if (a is! Map) return null;
      final p = SocialProvider.tryParse(a['provider']);
      final owner = a['owner'];
      final at = a['startedAt'];
      if (p == null || (owner != null && owner is! String) || at is! num) {
        return null;
      }
      if (!at.isFinite) return null;
      final age = (now ?? DateTime.now()).millisecondsSinceEpoch - at;
      if (age < 0 || age >= ttl.inMilliseconds) return null;
      return SocialAttempt(
        provider: p,
        owner: owner as String?,
        startedAt: at.round(),
      );
    } catch (_) {
      return null;
    }
  }
}

/// How a social callback ended (socialReturnResult).
enum SocialReturn { failed, mismatch, linked, signedIn }

/// socialReturnResult — [userId]/[identityProviders] describe the user after
/// the callback (null user = failed).
SocialReturn socialReturnResult(
  SocialAttempt attempt,
  String? userId,
  Iterable<String>? identityProviders,
) {
  if (userId == null) return SocialReturn.failed;
  if (attempt.owner != null && userId != attempt.owner) {
    return SocialReturn.mismatch;
  }
  if (!(identityProviders?.contains(attempt.provider.id) ?? false)) {
    return SocialReturn.failed;
  }
  return attempt.owner != null ? SocialReturn.linked : SocialReturn.signedIn;
}

/// The subset of the Supabase auth client the social flow needs (the web's
/// `Pick<SupabaseClient['auth'], …>`), so the flow can be tested offline.
typedef SocialUser = ({String id, List<String> identities});

abstract interface class SocialAuthBackend {
  /// GET /auth/v1/user — the verified current user (throws on failure).
  Future<SocialUser?> verifiedUser();

  /// The stored session's user id (null when signed out).
  Future<String?> sessionUserId();

  /// The authorize URL for a sign-in (PKCE verifier stored by the SDK).
  Future<String> signInUrl(
    SocialProvider provider, {
    required String redirectTo,
    required Map<String, String> queryParams,
  });

  /// The authorize URL for linking [provider] to the signed-in member.
  Future<String> linkUrl(
    SocialProvider provider, {
    required String redirectTo,
    required Map<String, String> queryParams,
  });
}

/// Errors with the web's codes ('account_changed', 'missing_redirect', or
/// the Supabase error code such as 'identity_already_exists').
class SocialAuthException implements Exception {
  const SocialAuthException(this.code);
  final String code;
  @override
  String toString() => code;
}

/// beginSocialAuth — linking keeps the authenticated Supabase user id (saved
/// courses are never reassigned). With an [owner] the current user must still
/// be that member; without one nobody may be signed in. Returns the URL to
/// open.
Future<String> beginSocialAuth(
  SocialAuthBackend auth,
  SocialProvider provider,
  String? owner,
  String redirectTo,
) async {
  final params = provider.queryParams;
  String url;
  if (owner != null) {
    String? id;
    try {
      id = (await auth.verifiedUser())?.id;
    } catch (_) {
      throw const SocialAuthException('account_changed');
    }
    if (id != owner) throw const SocialAuthException('account_changed');
    url = await auth.linkUrl(
      provider,
      redirectTo: redirectTo,
      queryParams: params,
    );
  } else {
    if (await auth.sessionUserId() != null) {
      throw const SocialAuthException('account_changed');
    }
    url = await auth.signInUrl(
      provider,
      redirectTo: redirectTo,
      queryParams: params,
    );
  }
  if (url.isEmpty) throw const SocialAuthException('missing_redirect');
  return url;
}

/// Messages (i18n keys) shown by the social block (SocialAuth.tsx).
abstract final class SocialAuthMessages {
  static const failed = '소셜 로그인이 취소되었거나 실패했습니다. 다시 시도해 주세요.';
  static const mismatch = '로그인 계정이 변경되었습니다. 기존 계정으로 로그인해 연결해 주세요.';
  static const linked = '로그인 수단을 연결했어요. 기존 내 여행을 그대로 사용할 수 있어요.';
  static const signedIn = '로그인했어요. 내 여행에서 저장한 코스를 확인하세요.';
  static const identityExists = '이미 다른 회원 계정에 연결된 로그인 수단입니다. 기존 계정으로 로그인해 주세요.';
  static const linkingDisabled = '계정 연결을 준비 중입니다. 기존 로그인 방법을 이용해 주세요.';

  /// The message for an error code thrown while starting.
  static String forStartError(String? code) => switch (code) {
    'identity_already_exists' => identityExists,
    'manual_linking_disabled' => linkingDisabled,
    'account_changed' => mismatch,
    _ => failed,
  };

  static String forReturn(SocialReturn r) => switch (r) {
    SocialReturn.mismatch => mismatch,
    SocialReturn.failed => failed,
    SocialReturn.linked => linked,
    SocialReturn.signedIn => signedIn,
  };
}
