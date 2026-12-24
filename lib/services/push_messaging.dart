import 'package:blue_notify/config.dart';
import 'package:blue_notify/services/logs.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Wraps Firebase Cloud Messaging so the rest of the app can be tested without
/// it.
class PushMessaging {
  const PushMessaging();

  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  /// Emits messages that arrive while the app is open.
  Stream<RemoteMessage> get onMessage => FirebaseMessaging.onMessage;

  /// Emits a message when the user taps it while the app is in the background.
  Stream<RemoteMessage> get onMessageOpenedApp =>
      FirebaseMessaging.onMessageOpenedApp;

  /// Returns the message whose tap launched the app, if there was one.
  Future<RemoteMessage?> getInitialMessage() => _messaging.getInitialMessage();

  /// Lets Firebase create a token for this device as soon as it can.
  Future<void> enableAutoInit() => _messaging.setAutoInitEnabled(true);

  /// Asks the user to allow notifications, if they haven't decided yet.
  ///
  /// Returns whether notifications are allowed.
  Future<bool> requestPermission() async {
    final permissions = await _messaging.requestPermission();
    return permissions.authorizationStatus == AuthorizationStatus.authorized;
  }

  /// Returns the token that identifies this device, or null if there is none.
  Future<String?> getToken() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      // On iOS, Firebase can only create a token once Apple's own is ready.
      if (await _messaging.getAPNSToken() == null) {
        Logs.error('No APNS token found');
        throw StateError('No APNS token found');
      }
    }
    return _messaging.getToken(vapidKey: kIsWeb ? webPushVapidKey : null);
  }

  /// Invalidates the current token, so the next [getToken] returns a new one.
  Future<void> deleteToken() => _messaging.deleteToken();
}
