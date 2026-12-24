import 'package:blue_notify/services/blue_notify_api.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';

void main() {
  late FakeBackend backend;
  setUp(() => backend = FakeBackend());

  test('uses the backend routes', () async {
    final api = backend.api;
    await api.getNotifications('t');
    await api.deleteNotification('t', 7);
    await api.clearNotifications('t');
    await api.markNotificationOpened('t');
    await api.deleteSettings('t');
    await api.deleteAccount(token: 't');
    expect(backend.log, [
      'GET /notifications/t',
      'DELETE /notifications/t/7',
      'DELETE /notifications/t/clear',
      'POST /notifications/t/opened',
      'DELETE /settings/t',
      'DELETE /account',
    ]);
  });

  test('decodes notifications as UTF-8', () async {
    backend.notifications = [
      {'id': 1, 'created_at': '2025-01-01T00:00:00', 'title': 'Zoë 🎉'},
    ];
    final notification = (await backend.api.getNotifications('t')).single;
    expect(notification.title, 'Zoë 🎉');
    expect(notification.url, isNull);
  });

  test('uploads settings in the format the backend expects', () async {
    await backend.api.uploadSettings(
      token: 't',
      accounts: [alice],
      notificationSettings: [settingFor('Carol')],
      deviceUuid: 'uuid',
    );
    expect(backend.requests.single.headers['content-type'],
        startsWith('application/json'));
    expect(backend.uploads.single, {
      'notification_settings': [settingFor('Carol').toApiJson()],
      'accounts': [
        {'account_did': 'did:alice'},
      ],
      'fcm_token': 't',
      'device_uuid': 'uuid',
    });
  });

  test('leaves out the device ID when there is none', () async {
    await backend.api.uploadSettings(
      token: 't',
      accounts: [],
      notificationSettings: [],
    );
    expect(backend.uploads.single, isNot(contains('device_uuid')));
  });

  test('throws if the backend returns an error', () {
    backend.statusCode = 500;
    expect(
      backend.api.getNotifications('t'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 500)),
    );
  });

  test('escapes the image URL when proxying it', () {
    expect(
      backend.api.proxiedImageUrl('https://cdn/a?b=c'),
      'https://test/image/https%3A%2F%2Fcdn%2Fa%3Fb%3Dc',
    );
  });
}
