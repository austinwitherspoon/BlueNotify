import 'package:blue_notify/pages/overview/notification_card.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/pump_app.dart';

void main() {
  late TestServices services;
  setUp(() async {
    services = await TestServices.create(accounts: [alice]);
    services.backend.notifications = [
      for (var day = 1; day <= 2; day++)
        {
          'id': day,
          'created_at': '2025-01-0${day}T00:00:00',
          'title': 'Post $day',
          'body': 'Body $day',
        },
    ];
  });

  List<String> titles(WidgetTester t) => [
        for (final card in t.widgetList<NotificationCard>(
          find.byType(NotificationCard),
        ))
          card.notification.title,
      ];

  testWidgets('lists notifications and changes the order', (t) async {
    await t.pumpApp(services);
    expect(titles(t), ['Post 2', 'Post 1']);
    await t.tapAndSettle(find.byTooltip('Sort Newest First'));
    expect(titles(t), ['Post 1', 'Post 2']);
    expect(find.byTooltip('Sort Oldest First'), findsOneWidget);
  });

  testWidgets('swiping deletes a notification', (t) async {
    await t.pumpApp(services);
    await t.drag(find.text('Post 2'), const Offset(600, 0));
    await t.pumpAndSettle();
    expect(titles(t), ['Post 1']);
    expect(find.text('Notification dismissed'), findsOneWidget);
    expect(services.backend.log, contains('DELETE /notifications/token/2'));
  });

  testWidgets('clears everything only once confirmed', (t) async {
    await t.pumpApp(services);
    await t.tapAndSettle(find.byIcon(Icons.delete));
    await t.tapAndSettle(find.text('Cancel'));
    expect(titles(t), hasLength(2));

    await t.tapAndSettle(find.byIcon(Icons.delete));
    await t.tapAndSettle(find.text('Clear'));
    expect(find.text('No notifications available.'), findsOneWidget);
    expect(services.backend.log.last, 'DELETE /notifications/token/clear');
  });

  testWidgets('shows an error instead of loading forever', (t) async {
    services.backend.statusCode = 500;
    await t.pumpApp(services);
    expect(
      find.text('Error loading notifications: network error 500'),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('pulling down loads the list again', (t) async {
    await t.pumpApp(services);
    services.backend.notifications = [];
    await t.fling(find.text('Post 2'), const Offset(0, 400), 1000);
    await t.pumpAndSettle();
    expect(find.text('No notifications available.'), findsOneWidget);
  });

  testWidgets('a push message updates the list while the app is open',
      (t) async {
    await t.pumpApp(services);
    services.backend.notifications.add({
      'id': 3,
      'created_at': '2025-01-03T00:00:00',
      'title': 'Post 3',
    });
    services.messaging.messages.add(const RemoteMessage());
    await t.pumpAndSettle();
    expect(titles(t).first, 'Post 3');
  });
}
