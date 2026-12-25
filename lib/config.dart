/// Build-time configuration shared across the app.
library;

import 'package:flutter/foundation.dart';

/// The Sentry project that errors are reported to.
///
/// Empty in debug builds, which turns Sentry off.
const sentryDsn = kDebugMode
    ? ''
    : 'https://476441eeec8d8ababd12e7e148193d62@sentry.austinwitherspoon.com/2';

/// Base URL of the BlueNotify backend.
///
/// Debug builds on mobile talk to a backend running on the development machine
/// (`10.0.2.2` is the Android emulator's alias for the host's localhost).
const apiServer = (kDebugMode && !kIsWeb)
    ? 'http://10.0.2.2:8004'
    : 'https://api.bluenotify.app';

/// Public VAPID key that identifies this app to browser push services.
const webPushVapidKey =
    'BCZ1teaHiX4IfEBaVnYAzWEbuHvBFryInhf9gf0qVHORHB7j9Mlkr59PAmgvMJD-vMRzaAqYkumtRHNNqo93H2I';
