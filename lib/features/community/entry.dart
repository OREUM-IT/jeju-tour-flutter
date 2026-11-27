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

import '../../app/entry_placeholder.dart';

class CommunityEntry extends StatelessWidget {
  const CommunityEntry({super.key, this.postId});
  final String? postId;

  @override
  Widget build(BuildContext context) =>
      const EntryPlaceholder(title: '커뮤니티', package: 'WP9', icon: 'chat');
}
