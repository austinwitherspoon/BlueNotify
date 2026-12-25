import 'package:blue_notify/models/server_notification.dart';
import 'package:blue_notify/services/blue_notify_api.dart';
import 'package:blue_notify/services/logs.dart';
import 'package:blue_notify/services/push_messaging.dart';
import 'package:blue_notify/services/push_tokens.dart';
import 'package:blue_notify/services/settings.dart';
import 'package:blue_notify/services/url_opener.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:receive_intent/receive_intent.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Opens the post behind a notification and tells the backend it was opened.
class NotificationOpener {
  NotificationOpener({
    required Settings settings,
    required BlueNotifyApi api,
    required PushTokens tokens,
    required PushMessaging messaging,
    Future<void> Function(String url) openUrl = openUrl,
  })  : _settings = settings,
        _api = api,
        _tokens = tokens,
        _messaging = messaging,
        _openUrl = openUrl;

  final Settings _settings;
  final BlueNotifyApi _api;
  final PushTokens _tokens;
  final PushMessaging _messaging;
  final Future<void> Function(String url) _openUrl;

  /// Opens a notification from the in-app history.
  Future<void> openFromHistory(ServerNotification notification) async {
    Logs.info('Tapped notification: $notification');
    final url = notification.url;
    if (url == null) {
      final message = 'No URL to open! Notification: $notification';
      Logs.error(message);
      await Sentry.captureMessage(message, level: SentryLevel.error);
      return;
    }
    await _openAndReport(url);
  }

  /// Opens a push notification the user tapped.
  ///
  /// Uses [fallbackUrl] if the message doesn't include a URL.
  Future<void> openFromPush(
    RemoteMessage message, {
    String? fallbackUrl,
  }) async {
    try {
      _settings.updateSentryUser();
      Logs.info(
        'Tapped a message! ${message.notification?.toMap()}, '
        'data: ${message.data}',
      );
      final url = urlFromMessage(message) ?? fallbackUrl;
      if (url == null) {
        Logs.info('No url found in notification, returning.');
        return;
      }
      await _openAndReport(url);
    } catch (e, stackTrace) {
      Logs.report('Error handling tapped message', e, stackTrace);
    }
  }

  /// Opens the push notification that launched the app, if there was one.
  Future<void> openInitialNotification() async {
    try {
      // Firebase sometimes loses the message on Android, so the URL is also
      // read directly from the intent that launched the app.
      final intentUrl = await _urlFromAndroidIntent();
      final message = await _messaging.getInitialMessage();
      if (message != null) {
        await openFromPush(message, fallbackUrl: intentUrl);
      } else if (intentUrl != null) {
        await _openUrl(intentUrl);
      }
    } catch (e, stackTrace) {
      Logs.report('Error opening initial notification', e, stackTrace);
    }
  }

  /// Returns the URL of the post that [message] is about, if it has one.
  @visibleForTesting
  static String? urlFromMessage(RemoteMessage message) =>
      message.notification == null ? null : message.data['url'] as String?;

  Future<void> _openAndReport(String url) async {
    await _openUrl(url);
    try {
      await _api.markNotificationOpened(await _tokens.get());
    } catch (e, stackTrace) {
      Logs.error(
        'Error marking notification as opened: $e',
        stackTrace: stackTrace,
      );
    }
  }

  Future<String?> _urlFromAndroidIntent() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final intent = await ReceiveIntent.getInitialIntent();
      final url = intent?.extra?['url'] as String?;
      if (url != null) Logs.info('Found url in intent: $url');
      return url;
    } catch (e, stackTrace) {
      Logs.error('Failed to get initial intent: $e', stackTrace: stackTrace);
      return null;
    }
  }
}
