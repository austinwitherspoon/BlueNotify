import 'package:blue_notify/services/logs.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens [url] in the Bluesky app if it is installed, or else in a browser.
Future<void> openUrl(String url) async {
  Logs.info('Opening URL: $url');
  // The iOS default is a browser inside this app, which can't hand the link
  // over to the Bluesky app.
  final isIOS = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  final launched = await launchUrl(
    Uri.parse(url),
    mode: isIOS ? LaunchMode.externalApplication : LaunchMode.platformDefault,
  );
  if (!launched) Logs.error('Could not launch $url');
}
