import 'dart:async';

import 'package:blue_notify/services/logs.dart';
import 'package:blue_notify/services/push_messaging.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Manages the push token that identifies this device to the backend.
///
/// The latest token is remembered between runs, so most callers don't have to
/// wait for Firebase.
class PushTokens {
  PushTokens({
    required SharedPreferences preferences,
    required PushMessaging messaging,
  })  : _preferences = preferences,
        _messaging = messaging;

  static const _lastTokenKey = 'lastToken';

  /// Stops an unanswered Firebase request from blocking the app forever.
  static const _timeout = Duration(seconds: 30);

  /// How long the user has to answer the permission prompt.
  ///
  /// Browsers can hide the prompt behind a small icon, so it might never be
  /// answered.
  static const _permissionTimeout = Duration(minutes: 1);

  final SharedPreferences _preferences;
  final PushMessaging _messaging;

  /// The most recent token, or null if this device has never had one.
  String? get last => _preferences.getString(_lastTokenKey);

  /// Returns the remembered token, asking Firebase only if there is none.
  Future<String> get() async => last ?? await refresh();

  /// Asks Firebase for the current token and remembers it.
  ///
  /// Throws a [StateError] if this device has no token, or a [TimeoutException]
  /// if Firebase does not answer.
  Future<String> refresh() async {
    final token = await _messaging.getToken().timeout(_timeout) ?? last;
    if (token == null) {
      throw StateError('No push notification token is available');
    }
    Logs.info('FCM token: $token');
    await _preferences.setString(_lastTokenKey, token);
    return token;
  }

  /// Asks for permission to notify and, if allowed, fetches the token.
  ///
  /// Returns whether notifications are allowed. Throws a [TimeoutException] if
  /// the user does not answer.
  Future<bool> requestPermission() async {
    if (!await _messaging.requestPermission().timeout(_permissionTimeout)) {
      Logs.error('Notifications not authorized.');
      return false;
    }
    await refresh();
    Logs.info('Notifications authorized.');
    return true;
  }

  /// Discards the current token and requests a new one.
  Future<void> reset() async {
    Logs.info('Resetting FCM token');
    await _preferences.remove(_lastTokenKey);
    await _messaging.deleteToken().timeout(_timeout);
    await requestPermission();
  }
}
