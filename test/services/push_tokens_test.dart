import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('asks Firebase only when no token is remembered', () async {
    final services = await TestServices.create(token: 'remembered');
    expect(await services.app.tokens.get(), 'remembered');
    expect(await services.app.tokens.refresh(), 'token');
    expect(services.app.tokens.last, 'token');
  });

  test('falls back to the remembered token', () async {
    final services = await TestServices.create(token: 'remembered');
    services.messaging.token = null;
    expect(await services.app.tokens.refresh(), 'remembered');
  });

  test('throws if there is no token at all', () async {
    final services = await TestServices.create(token: null);
    services.messaging.token = null;
    await expectLater(services.app.tokens.get(), throwsStateError);
  });

  test('does not fetch a token if notifications are refused', () async {
    final services = await TestServices.create(token: null);
    services.messaging.isPermitted = false;
    expect(await services.app.tokens.requestPermission(), isFalse);
    expect(services.app.tokens.last, isNull);
  });

  testWidgets('gives up if Firebase does not answer', (t) async {
    final services = await TestServices.create(settings: [settingFor('Carol')]);
    services.messaging.tokenGate = Completer<void>().future;
    final errors = <Object>[];
    for (final action in [
      services.app.tokens.refresh,
      services.app.tokens.reset,
      services.app.settings.saveNotificationSettings,
    ]) {
      unawaited(action().then<void>((_) {}, onError: errors.add));
    }

    await t.pump(const Duration(seconds: 29));
    expect(errors, isEmpty);
    await t.pump(const Duration(seconds: 1));
    expect(errors, everyElement(isA<TimeoutException>()));
    expect(errors, hasLength(3));
    expect(services.backend.requests, isEmpty);
  });
}
