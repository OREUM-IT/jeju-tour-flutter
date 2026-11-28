import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens an http(s) or tel: link in the external app (browser, dialer);
/// a short snackbar tells the user when it could not be opened.
Future<void> openLink(BuildContext context, String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || !['http', 'https', 'tel'].contains(uri.scheme)) return;
  if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
      context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('링크를 열지 못했어요.')));
  }
}
