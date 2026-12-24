import 'package:blue_notify/models/server_notification.dart';
import 'package:blue_notify/services/notification_opener.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestServices services;
  late NotificationOpener opener;
  late List<String> opened;
  String? intentExtra;

  setUp(() async {
    services = await TestServices.create();
    opened = [];
    intentExtra = null;
    opener = NotificationOpener(
      settings: services.app.settings,
      api: services.backend.api,
      tokens: services.app.tokens,
      messaging: services.messaging,
      openUrl: (url) async => opened.add(url),
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('receive_intent'),
      (_) async => {'extra': intentExtra},
    );
  });

  RemoteMessage message({String? url}) => RemoteMessage(
        notification: const RemoteNotification(title: 'Carol posted'),
        data: {if (url != null) 'url': url},
      );

  test('opens the post, then tells the backend', () async {
    await opener.openFromPush(message(url: 'https://post'));
    expect(opened, ['https://post']);
    expect(services.backend.log, ['POST /notifications/token/opened']);
  });

  test('opens the post even if the backend is down', () async {
    services.backend.statusCode = 500;
    await opener.openFromHistory(
      ServerNotification(
        id: 1,
        createdAt: '',
        title: '',
        body: '',
        url: 'https://post',
      ),
    );
    expect(opened, ['https://post']);
  });

  test('does nothing if there is no post to open', () async {
    await opener.openFromPush(message());
    await opener.openInitialNotification();
    expect(opened, isEmpty);
    expect(services.backend.requests, isEmpty);
  });

  test('falls back to the URL in the Android intent', () async {
    intentExtra = '{"url":"https://from-intent"}';
    await opener.openInitialNotification();
    services.messaging.initialMessage = message();
    await opener.openInitialNotification();
    services.messaging.initialMessage = message(url: 'https://from-push');
    await opener.openInitialNotification();
    expect(
      opened,
      ['https://from-intent', 'https://from-intent', 'https://from-push'],
    );
  });
}
