import 'package:blue_notify/models/server_notification.dart';
import 'package:blue_notify/services/blue_notify_api.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// One entry in the notification history.
class NotificationCard extends StatelessWidget {
  const NotificationCard({
    super.key,
    required this.notification,
    required this.onTap,
  });

  final ServerNotification notification;
  final VoidCallback onTap;

  static final _timeStyle =
      TextStyle(fontSize: 12, color: Colors.grey.withOpacity(0.6));

  @override
  Widget build(BuildContext context) {
    final image = notification.image;
    return Card(
      child: ListTile(
        leading: const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Icon(Icons.notifications_sharp),
        ),
        titleAlignment: ListTileTitleAlignment.top,
        title: Text(notification.title),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(notification.body),
            if (image != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _PostImage(url: image),
              ),
            Text(notification.timeAgo(), style: _timeStyle),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}

/// An image attached to a post.
class _PostImage extends StatelessWidget {
  const _PostImage({required this.url});

  final String url;

  /// Fixed because a browser window can be very wide.
  static const _webWidth = 300.0;

  @override
  Widget build(BuildContext context) {
    return Image.network(
      kIsWeb ? context.read<BlueNotifyApi>().proxiedImageUrl(url) : url,
      width: kIsWeb ? _webWidth : null,
      cacheWidth: _decodeWidth(context),
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : const Center(child: CircularProgressIndicator(color: Colors.blue)),
      errorBuilder: (context, error, stackTrace) => const Text(
        'Image failed to load, this post may have been deleted.',
        style: TextStyle(fontSize: 12, color: Colors.red),
      ),
    );
  }

  /// The width, in physical pixels, to shrink the image to while decoding.
  ///
  /// Photos are often far larger than the screen, and decoding them at full
  /// size can use up the memory of a low-end phone. Browsers decode full-size
  /// images faster than resized ones, so this returns null on web.
  static int? _decodeWidth(BuildContext context) {
    if (kIsWeb) return null;
    final width = MediaQuery.sizeOf(context).width;
    return (width * MediaQuery.devicePixelRatioOf(context)).ceil();
  }
}
