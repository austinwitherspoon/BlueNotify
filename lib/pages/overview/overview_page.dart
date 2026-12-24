import 'dart:async';
import 'dart:math' as math;

import 'package:blue_notify/pages/account_page.dart';
import 'package:blue_notify/pages/overview/notification_list.dart';
import 'package:blue_notify/services/notification_history.dart';
import 'package:blue_notify/services/settings.dart';
import 'package:blue_notify/widgets/dialogs.dart';
import 'package:blue_notify/widgets/shoutout.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// The home tab: a history of the notifications sent to this device.
class OverviewPage extends StatefulWidget {
  const OverviewPage({super.key});

  @override
  State<OverviewPage> createState() => _OverviewPageState();
}

class _OverviewPageState extends State<OverviewPage> {
  late final StreamSubscription<String> _errorSubscription;

  @override
  void initState() {
    super.initState();
    final history = context.read<NotificationHistory>()..loadIfStale();
    _errorSubscription = history.errors.listen((message) {
      if (mounted) showSnackBar(context, message);
    });
  }

  @override
  void dispose() {
    unawaited(_errorSubscription.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasAccounts =
        context.select((Settings settings) => settings.accounts.isNotEmpty);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Overview'),
        actions: hasAccounts ? const [_SortButton(), _ClearButton()] : null,
      ),
      body: hasAccounts
          ? const Column(
              children: [
                Expanded(child: NotificationList()),
                ShoutOut.small(),
              ],
            )
          : const _NoAccounts(),
    );
  }
}

/// Switches between newest first and oldest first.
class _SortButton extends StatelessWidget {
  const _SortButton();

  @override
  Widget build(BuildContext context) {
    final newestFirst =
        context.select((NotificationHistory history) => history.newestFirst);
    return IconButton(
      icon: Transform(
        alignment: Alignment.center,
        transform: Matrix4.rotationX(newestFirst ? 0 : math.pi),
        child: const Icon(Icons.sort),
      ),
      onPressed: context.read<NotificationHistory>().toggleSortOrder,
      tooltip: newestFirst ? 'Sort Newest First' : 'Sort Oldest First',
    );
  }
}

/// Deletes the whole history, after asking the user to confirm.
class _ClearButton extends StatelessWidget {
  const _ClearButton();

  Future<void> _confirmAndClear(BuildContext context) async {
    final history = context.read<NotificationHistory>();
    final confirmed = await showConfirmDialog(
      context,
      title: 'Confirm Clear',
      message: 'Are you sure you want to clear all notifications?',
      confirmLabel: 'Clear',
    );
    if (confirmed) await history.clear();
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.delete),
      onPressed: () => _confirmAndClear(context),
    );
  }
}

/// Shown in place of the history until the user connects an account.
class _NoAccounts extends StatelessWidget {
  const _NoAccounts();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('No accounts set up.', style: TextStyle(fontSize: 18)),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () => AccountPage.open(context),
            child: const Text('Add Account'),
          ),
        ],
      ),
    );
  }
}
