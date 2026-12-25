import 'package:blue_notify/pages/settings/settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';
import 'support/pump_app.dart';

void main() {
  Future<void> leaveAndReturn(WidgetTester tester) async {
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
  }

  testWidgets('returning to the app loads the latest notifications', (t) async {
    final services = await TestServices.create(accounts: [alice]);
    await t.pumpApp(services);
    services.backend.notifications = [
      {'id': 1, 'created_at': '2025-01-01T00:00:00', 'title': 'New post'},
    ];
    await leaveAndReturn(t);
    expect(find.text('New post'), findsOneWidget);
  });

  testWidgets('returning to the app keeps the user where they were', (t) async {
    final services = await TestServices.create(accounts: [alice]);
    await t.pumpApp(services, tab: 'Settings');
    await t.tapAndSettle(find.byIcon(Icons.remove_circle));
    await leaveAndReturn(t);
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text('Confirm Removal'), findsOneWidget);
  });
}
