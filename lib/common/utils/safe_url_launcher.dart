import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher_string.dart' as launcher;
import 'package:webinar/common/common.dart';

Future<bool> safeLaunchUrlString(
  String url, {
  launcher.LaunchMode mode = launcher.LaunchMode.platformDefault,
  launcher.WebViewConfiguration webViewConfiguration =
      const launcher.WebViewConfiguration(),
}) async {
  try {
    final uri = Uri.tryParse(url.trim());
    if (uri != null &&
        uri.hasScheme &&
        (!(uri.scheme == 'http' || uri.scheme == 'https') ||
            uri.host.isNotEmpty)) {
      if (await launcher.launchUrlString(url.trim(),
          mode: mode, webViewConfiguration: webViewConfiguration)) {
        return true;
      }
    }
  } catch (_) {
    // Unsupported or unavailable activity must not become a fatal error.
  }
  final context = navigatorKey.currentContext;
  if (context != null && context.mounted) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Unable to open this link.')));
  }
  return false;
}
