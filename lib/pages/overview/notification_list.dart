import 'dart:async';

import 'package:blue_notify/pages/overview/notification_card.dart';
import 'package:blue_notify/services/notification_history.dart';
import 'package:blue_notify/services/notification_opener.dart';
import 'package:blue_notify/widgets/dialogs.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// The notification history. Pull down to refresh; swipe to delete.
class NotificationList extends StatelessWidget {
  const NotificationList({super.key});

  @override
  Widget build(BuildContext context) {
    final history = context.watch<NotificationHistory>();
    if (history.isLoading) {
      return const Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: EdgeInsets.all(16),
          child: CircularProgressIndicator(),
        ),
      );
    }

    final notifications = history.notifications;
    return Padding(
      padding: const EdgeInsets.all(8),
      child: RefreshIndicator(
        // The refresh indicator already shows progress.
        onRefresh: () => history.reload(showLoading: false),
        child: notifications.isEmpty
            ? ListView(
                children: const [
                  Center(child: Text('No notifications available.')),
                ],
              )
            : ListView.builder(
                itemCount: notifications.length,
                itemBuilder: (context, index) {
                  final notification = notifications[index];
                  return Dismissible(
                    key: ValueKey(notification.id),
                    onDismissed: (_) {
                      unawaited(history.remove(notification));
                      showSnackBar(context, 'Notification dismissed');
                    },
                    background: const ColoredBox(color: Colors.red),
                    child: NotificationCard(
                      notification: notification,
                      onTap: () => context
                          .read<NotificationOpener>()
                          .openFromHistory(notification),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
