import 'package:blue_notify/models/account_reference.dart';
import 'package:blue_notify/pages/account_page.dart';
import 'package:blue_notify/pages/settings/settings_button.dart';
import 'package:blue_notify/services/logs.dart';
import 'package:blue_notify/services/settings.dart';
import 'package:blue_notify/widgets/dialogs.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Lists the connected accounts, with buttons to add or remove them.
class AccountSection extends StatelessWidget {
  const AccountSection({super.key});

  @override
  Widget build(BuildContext context) {
    final accounts = context.watch<Settings>().accounts;
    return Column(
      children: [
        const ListTile(title: Text('Accounts')),
        if (accounts.isEmpty)
          const ListTile(title: Text('No active accounts.')),
        for (final account in accounts)
          ListTile(
            title: Text(account.login),
            trailing: IconButton(
              icon: const Icon(Icons.remove_circle),
              onPressed: () => _confirmAndRemove(context, account),
            ),
          ),
        SettingsButton(
          label: 'Add an Account',
          onPressed: () => AccountPage.open(context),
        ),
      ],
    );
  }

  Future<void> _confirmAndRemove(
    BuildContext context,
    AccountReference account,
  ) async {
    final settings = context.read<Settings>();
    final confirmed = await showConfirmDialog(
      context,
      title: 'Confirm Removal',
      message:
          'Are you sure you want to remove this account and all notifications associated with it?',
      confirmLabel: 'Remove',
    );
    if (!confirmed) return;
    try {
      await settings.removeAccount(account.did);
    } catch (e, stackTrace) {
      Logs.report('Could not remove account from backend', e, stackTrace);
      if (!context.mounted) return;
      showSnackBar(
        context,
        'Account removed, but its notifications may continue. Try "Force Resync".',
      );
    }
  }
}
