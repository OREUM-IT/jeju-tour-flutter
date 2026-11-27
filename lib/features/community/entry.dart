/// ENTRY SLOT — WP9 (커뮤니티). Owned by WP9: replace this file only.
///
/// Fixed signature (the router builds it; keep it):
///
/// ```dart
/// const CommunityEntry({Key? key, String? postId});
///     // '/community' and '/community/:postId' (web ?community and
///     // ?community=<id>). Open a post with AppIntents.openPost(id); back to
///     // the list with GoRouter.of(context).go(AppPaths.community).
/// ```
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/auth_providers.dart';
import 'community_detail.dart';
import 'community_model.dart';
import 'community_page.dart';

class CommunityEntry extends ConsumerWidget {
  const CommunityEntry({super.key, this.postId});
  final String? postId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider).state;
    if (auth.loading) return const CommunityLoading();
    // Private drafts and ownership state are discarded whenever the
    // signed-in identity changes (the web keys the board by user id).
    final who = auth.userId ?? 'guest';
    final id = postId ?? '';
    if (uuidPattern.hasMatch(id)) {
      return CommunityDetailPage(key: ValueKey('$who:$id'), id: id);
    }
    return CommunityBoard(key: ValueKey(who));
  }
}
