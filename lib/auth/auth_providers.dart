/// Riverpod wiring for sign-in (F5). Read these instead of touching
/// supabase_flutter directly:
///
/// ```dart
/// final auth = ref.watch(authControllerProvider).state;   // session/loading
/// final headers = await memberHeaders(ref.read(authControllerProvider), owner);
/// ref.read(accountReturnProvider).remember(AccountReturn.saved);
/// ```
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/providers.dart';
import 'account_return.dart';
import 'auth_controller.dart';
import 'member_nickname.dart';
import 'naver_profile_sync.dart';
import 'social_auth_service.dart';
import 'supabase_bootstrap.dart';

/// The Supabase auth client; null until [SupabaseBootstrap.initialize] ran
/// (tests override it).
final goTrueClientProvider = Provider<GoTrueClient?>(
  (ref) => SupabaseBootstrap.client?.auth,
);

/// Session state + the account-change bus. Creating it:
/// - hooks the API client's Bearer token;
/// - clears the course draft when the account changes away from a member
///   (store.ts subscribeAuth);
/// - runs the Naver profile sync after a Naver sign-in.
final ChangeNotifierProvider<AuthController> authControllerProvider =
    ChangeNotifierProvider<AuthController>((ref) {
      final controller = AuthController(ref.watch(goTrueClientProvider));
      final api = ref.watch(apiClientProvider);
      api.bearer = controller.accessToken;
      final offChange = controller.onUserChanged((previous, next) {
        if (previous != null) {
          ref.read(courseDraftProvider).resetForAccountChange();
        }
      });
      void naver() {
        final s = controller.session;
        if (s == null) return;
        unawaited(
          ref
              .read(naverProfileSyncProvider)
              .sync(NaverProfileSync.fromSession(s)),
        );
      }

      controller.addListener(naver);
      naver();
      ref.onDispose(() {
        offChange();
        controller.removeListener(naver);
        if (api.bearer == controller.accessToken) api.bearer = null;
      });
      return controller;
    });

final accountReturnProvider = Provider<AccountReturnStore>(
  (ref) => AccountReturnStore(ref.watch(sharedPreferencesProvider)),
);

final ChangeNotifierProvider<MemberNicknameService> memberNicknameProvider =
    ChangeNotifierProvider<MemberNicknameService>(
      (ref) => MemberNicknameService(
        ref.watch(apiClientProvider),
        ref.read(authControllerProvider),
      ),
    );

final Provider<NaverProfileSync> naverProfileSyncProvider =
    Provider<NaverProfileSync>(
      (ref) => NaverProfileSync(
        ref.watch(apiClientProvider),
        prefs: ref.watch(sharedPreferencesProvider),
        onNickname: (userId, nickname) =>
            ref.read(memberNicknameProvider).publish(userId, nickname),
      ),
    );

/// Social sign-in / linking. On Flutter web a callback page load is
/// classified once at start-up; on devices the app-link stream does it.
final socialAuthProvider = ChangeNotifierProvider<SocialAuthService>((ref) {
  final service = SocialAuthService.withAppLinks(
    auth: ref.read(authControllerProvider),
    prefs: ref.watch(sharedPreferencesProvider),
    config: ref.watch(configRepositoryProvider),
  );
  final initial = AuthRedirectStartup.consume();
  if (kIsWeb && initial != null) unawaited(service.handleLink(initial));
  return service;
});
