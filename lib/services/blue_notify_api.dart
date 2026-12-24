import 'dart:convert';

import 'package:blue_notify/config.dart';
import 'package:blue_notify/models/account_reference.dart';
import 'package:blue_notify/models/notification_setting.dart';
import 'package:blue_notify/models/server_notification.dart';
import 'package:blue_notify/services/logs.dart';
import 'package:http/http.dart' as http;

/// Thrown when the BlueNotify backend rejects a request.
class ApiException implements Exception {
  const ApiException(this.statusCode);

  final int statusCode;

  @override
  String toString() => 'network error $statusCode';
}

/// Client for the BlueNotify backend.
///
/// The backend identifies each device by its Firebase Cloud Messaging token.
/// Every method throws an [ApiException] if the backend returns an error.
class BlueNotifyApi {
  BlueNotifyApi({http.Client? client, this.baseUrl = apiServer})
      : _client = client ?? http.Client();

  /// Stops a stalled connection from blocking the app forever.
  static const _timeout = Duration(seconds: 30);

  static const _jsonHeaders = {'Content-Type': 'application/json'};

  final String baseUrl;

  // Sharing one client lets requests reuse the same connection.
  final http.Client _client;

  /// Returns the notifications previously sent to this device.
  Future<List<ServerNotification>> getNotifications(String token) async {
    final response = await _send(_client.get(_uri('/notifications/$token')));
    final json = jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
    return [
      for (final item in json)
        ServerNotification.fromJson(item as Map<String, dynamic>),
    ];
  }

  /// Deletes one notification from this device's history.
  Future<void> deleteNotification(String token, int id) =>
      _send(_client.delete(_uri('/notifications/$token/$id')));

  /// Deletes this device's whole notification history.
  Future<void> clearNotifications(String token) =>
      _send(_client.delete(_uri('/notifications/$token/clear')));

  /// Records that the user opened a notification.
  Future<void> markNotificationOpened(String token) =>
      _send(_client.post(_uri('/notifications/$token/opened')));

  /// Replaces all of this device's settings on the backend.
  Future<void> uploadSettings({
    required String token,
    required Iterable<AccountReference> accounts,
    required Iterable<NotificationSetting> notificationSettings,
    String? deviceUuid,
  }) {
    final body = jsonEncode({
      'notification_settings': [
        for (final setting in notificationSettings) setting.toApiJson(),
      ],
      'accounts': [
        for (final account in accounts) {'account_did': account.did},
      ],
      'fcm_token': token,
      if (deviceUuid != null) 'device_uuid': deviceUuid,
    });
    Logs.info('Uploading settings to api: $body');
    return _send(
      _client.post(_uri('/settings/$token'), headers: _jsonHeaders, body: body),
    );
  }

  /// Deletes this device's notification settings.
  Future<void> deleteSettings(String token) =>
      _send(_client.delete(_uri('/settings/$token')));

  /// Deletes everything the backend stores about this user.
  Future<void> deleteAccount({required String token, String? deviceUuid}) {
    return _send(
      _client.delete(
        _uri('/account'),
        headers: _jsonHeaders,
        body: jsonEncode({
          'fcm_token': token,
          if (deviceUuid != null) 'device_uuid': deviceUuid,
        }),
      ),
    );
  }

  /// Returns a URL that serves [imageUrl] through the backend.
  ///
  /// Browsers need this because Bluesky's image host does not allow requests
  /// from other websites.
  String proxiedImageUrl(String imageUrl) =>
      '$baseUrl/image/${Uri.encodeComponent(imageUrl)}';

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  Future<http.Response> _send(Future<http.Response> request) async {
    final response = await request.timeout(_timeout);
    if (response.statusCode != 200) {
      Logs.error('network error ${response.statusCode}');
      throw ApiException(response.statusCode);
    }
    return response;
  }
}
