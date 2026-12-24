import 'package:blue_notify/pages/account_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/pump_app.dart';

void main() {
  test('normalizes handles', () {
    expect(normalizeHandle('alice'), 'alice.bsky.social');
    expect(normalizeHandle('@Alice'), 'alice.bsky.social');
    expect(normalizeHandle(' @alice.example.com '), 'alice.example.com');
  });

  Future<void> submit(WidgetTester tester, String handle) async {
    await tester.tapAndSettle(find.text('Add Account'));
    await tester.enterText(find.byType(TextFormField), handle);
    await tester
        .tapAndSettle(find.widgetWithText(ElevatedButton, 'Add Account'));
  }

  testWidgets('connects an account and returns to the overview', (t) async {
    final services = await TestServices.create();
    await t.pumpApp(services);
    expect(find.text('No accounts set up.'), findsOneWidget);
    await submit(t, '@Alice');
    expect(find.byType(AccountPage), findsNothing);
    expect(find.text('No accounts set up.'), findsNothing);
    expect(
      services.app.settings.accounts.single.toJson(),
      {'login': 'alice.bsky.social', 'did': 'did:alice.bsky.social'},
    );
  });

  testWidgets('explains when the account cannot be found', (t) async {
    final services = await TestServices.create();
    services.bluesky.error = Exception('no such user');
    await t.pumpApp(services);
    await submit(t, 'nobody');
    expect(find.text('Could not find account'), findsOneWidget);
    expect(find.text('Loading'), findsNothing);
    expect(services.app.settings.accounts, isEmpty);
  });

  testWidgets('requires a username', (t) async {
    await t.pumpApp(await TestServices.create());
    await submit(t, '');
    expect(find.text('Please enter your username'), findsOneWidget);
  });
}
