import 'dart:async';
import 'dart:convert';

import 'package:blue_notify/models/account_reference.dart';
import 'package:blue_notify/models/notification_setting.dart';
import 'package:blue_notify/models/profile.dart';
import 'package:blue_notify/services/app_services.dart';
import 'package:blue_notify/services/blue_notify_api.dart';
import 'package:blue_notify/services/bluesky_service.dart';
import 'package:blue_notify/services/logs.dart';
import 'package:blue_notify/services/push_messaging.dart';
import 'package:f_logs/f_logs.dart' show LogLevel;
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const alice = AccountReference(login: 'alice.bsky.social', did: 'did:alice');
const bob = AccountReference(login: 'bob.bsky.social', did: 'did:bob');

/// Creates a setting for Alice's account to follow [name].
NotificationSetting settingFor(String name) => NotificationSetting(
      followDid: 'did:$name',
      accountDid: alice.did,
      cachedHandle: '${name.toLowerCase()}.bsky.social',
      cachedName: name,
    );

/// Keeps test output free of log messages.
class FakeLogStore implements LogStore {
  int clearCount = 0;

  @override
  void write(
    LogLevel level,
    String message, {
    LogCaller? caller,
    StackTrace? stackTrace,
  }) {}

  @override
  Future<String> export() async => '';

  @override
  void clear() => clearCount++;
}

// The streams live as long as the test, so there is no need to close them.
// ignore_for_file: close_sinks

class FakePushMessaging extends PushMessaging {
  String? token = 'token';
  bool isPermitted = true;
  int permissionRequests = 0;
  RemoteMessage? initialMessage;

  /// If set, Firebase does not answer token requests until this completes.
  Future<void>? tokenGate;

  /// If set, the user does not answer the permission prompt until this
  /// completes.
  Future<void>? permissionGate;
  final messages = StreamController<RemoteMessage>.broadcast();
  final openedMessages = StreamController<RemoteMessage>.broadcast();

  @override
  Stream<RemoteMessage> get onMessage => messages.stream;

  @override
  Stream<RemoteMessage> get onMessageOpenedApp => openedMessages.stream;

  @override
  Future<RemoteMessage?> getInitialMessage() async => initialMessage;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    await permissionGate;
    return isPermitted;
  }

  @override
  Future<String?> getToken() async {
    await tokenGate;
    return token;
  }

  @override
  Future<void> deleteToken() async {
    await tokenGate;
    token = 'new-token';
  }
}

class FakeBlueskyService implements BlueskyService {
  List<Profile> following = [];
  int? followingCount;

  /// If set, loading follows does not finish until this does.
  Future<void>? loadingGate;
  Object? error;
  final searches = <String>[];

  /// Answers searches; replace it to control what is found and when.
  Future<List<Profile>> Function(String query) onSearch = (_) async => [];

  @override
  Future<Profile> getProfile(String actor) async {
    if (error case final error?) throw error;
    return Profile(did: 'did:$actor', handle: actor);
  }

  @override
  Future<int> getFollowingCount(String actor) async {
    if (error case final error?) throw error;
    return followingCount ?? following.length;
  }

  @override
  Future<List<Profile>> getFollowing(String actor) async {
    await loadingGate;
    return following;
  }

  @override
  Future<List<Profile>> searchUsers(String query) {
    searches.add(query);
    return onSearch(query);
  }
}

/// A stand-in for the BlueNotify backend that records every request.
class FakeBackend {
  final requests = <http.Request>[];

  /// The notification history, in the backend's JSON format.
  List<Map<String, Object?>> notifications = [];

  /// Status code to answer every request with.
  int statusCode = 200;

  /// Called before answering each request, to delay or fail it.
  Future<void> Function(http.Request request)? beforeResponse;

  late final api = BlueNotifyApi(
    baseUrl: 'https://test',
    client: MockClient((request) async {
      requests.add(request);
      await beforeResponse?.call(request);
      final body = request.method == 'GET' ? jsonEncode(notifications) : '';
      return http.Response.bytes(utf8.encode(body), statusCode);
    }),
  );

  /// Every request as `METHOD /path`.
  List<String> get log =>
      [for (final request in requests) '${request.method} ${request.url.path}'];

  /// The decoded body of every settings upload.
  List<Map<String, dynamic>> get uploads => [
        for (final request in requests)
          if (request.method == 'POST' &&
              request.url.path.startsWith('/settings/'))
            jsonDecode(request.body) as Map<String, dynamic>,
      ];
}

/// Real services connected to fake Firebase, Bluesky and backend.
class TestServices {
  TestServices._(this.preferences, this.messaging, this.bluesky, this.backend);

  /// Starts with these accounts, settings and token saved on the device.
  static Future<TestServices> create({
    List<AccountReference> accounts = const [],
    List<NotificationSetting> settings = const [],
    String? token = 'token',
  }) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('flutter_udid'),
      (_) async => 'device-uuid',
    );
    SharedPreferences.setMockInitialValues({
      'accounts': [for (final account in accounts) jsonEncode(account)],
      'notificationSettings': [
        for (final setting in settings) jsonEncode(setting),
      ],
      if (token != null) 'lastToken': token,
    });
    return TestServices._(
      await SharedPreferences.getInstance(),
      FakePushMessaging(),
      FakeBlueskyService(),
      FakeBackend(),
    );
  }

  final SharedPreferences preferences;
  final FakePushMessaging messaging;
  final FakeBlueskyService bluesky;
  final FakeBackend backend;

  late final app = AppServices(
    preferences: preferences,
    messaging: messaging,
    api: backend.api,
    bluesky: bluesky,
  );
}
