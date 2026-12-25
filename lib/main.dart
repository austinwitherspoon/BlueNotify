import 'dart:async';

import 'package:blue_notify/app.dart';
import 'package:blue_notify/config.dart';
import 'package:blue_notify/firebase_options.dart';
import 'package:blue_notify/services/app_services.dart';
import 'package:blue_notify/services/logs.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final (preferences, _) = await (
    SharedPreferences.getInstance(),
    Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform),
  ).wait;

  Logs.clearOncePerDay(preferences);
  final services = AppServices(preferences: preferences);
  try {
    await services.messaging.enableAutoInit();
  } catch (e, stackTrace) {
    // The app is still usable, and the token is requested again when saving.
    Logs.error('Failed to enable FCM auto-init: $e', stackTrace: stackTrace);
  }
  // Not awaited, so a slow network can't delay showing the app.
  unawaited(services.opener.openInitialNotification());

  await SentryFlutter.init(
    _configureSentry,
    appRunner: () =>
        runApp(SentryWidget(child: Application(services: services))),
  );
}

void _configureSentry(SentryFlutterOptions options) {
  options
    ..dsn = sentryDsn
    ..debug = false
    ..sampleRate = 1.0
    ..tracesSampleRate = 0.2
    ..profilesSampleRate = 0.1
    ..attachScreenshot = true;
  options.experimental.replay
    ..sessionSampleRate = 0.05
    ..onErrorSampleRate = 1.0;
  options.experimental.privacy
    ..maskAllImages = false
    ..maskAllText = false
    ..maskAssetImages = false;
}
