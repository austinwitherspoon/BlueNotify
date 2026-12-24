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
}
