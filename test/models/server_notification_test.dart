import 'package:blue_notify/models/server_notification.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String timeAgo(String createdAt) =>
      ServerNotification.fromJson({'created_at': createdAt})
          .timeAgo(now: DateTime.utc(2025, 1, 10, 12));

  test('describes how long ago it was sent, treating the time as UTC', () {
    expect(timeAgo('2025-01-10T11:59:30.123456'), 'Just now');
    expect(timeAgo('2025-01-10T11:55:00'), '5 minutes ago');
    expect(timeAgo('2025-01-10T09:00:00'), '3 hours ago');
    expect(timeAgo('2025-01-08T12:00:00'), '2 days ago');
  });

  test('shows nothing for a time that cannot be read', () {
    expect(timeAgo(''), '');
  });
}
