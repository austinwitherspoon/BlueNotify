import 'package:flutter/foundation.dart';

/// A notification the backend has sent to this device, shown in the history.
@immutable
class ServerNotification {
  ServerNotification({
    required this.id,
    required this.createdAt,
    required this.title,
    required this.body,
    this.url,
    this.image,
  });

  factory ServerNotification.fromJson(Map<String, dynamic> json) {
    return ServerNotification(
      id: json['id'] as int? ?? 0,
      createdAt: json['created_at'] as String? ?? '',
      title: json['title'] as String? ?? '',
      body: json['body'] as String? ?? '',
      url: json['url'] as String?,
      image: json['image'] as String?,
    );
  }

  final int id;

  /// When the notification was sent: an ISO 8601 UTC time with no zone suffix.
  ///
  /// The fixed format means these sort chronologically as plain strings.
  final String createdAt;

  final String title;
  final String body;

  /// The post to open when tapped.
  final String? url;

  /// URL of an image attached to the post.
  final String? image;

  late final DateTime? _sentAt = DateTime.tryParse('${createdAt}Z');

  /// How long ago the notification was sent, e.g. `5 minutes ago`.
  ///
  /// Empty if the server sent a time that can't be read. [now] can be set in
  /// tests.
  String timeAgo({DateTime? now}) {
    final sentAt = _sentAt;
    if (sentAt == null) return '';
    final age = (now ?? DateTime.now()).difference(sentAt);
    if (age.inDays > 0) return '${age.inDays} days ago';
    if (age.inHours > 0) return '${age.inHours} hours ago';
    if (age.inMinutes > 0) return '${age.inMinutes} minutes ago';
    return 'Just now';
  }

  @override
  String toString() =>
      'ServerNotification{id: $id, createdAt: $createdAt, title: $title, '
      'body: $body, url: $url, image: $image}';
}
