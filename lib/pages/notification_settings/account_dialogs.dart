/// Dialogs for deciding which connected account to add notifications for.
library;

import 'package:blue_notify/models/account_reference.dart';
import 'package:blue_notify/pages/account_page.dart';
import 'package:flutter/material.dart';

/// Tells the user they need an account first and offers to connect one.
Future<void> showNoAccountsDialog(BuildContext context) async {
  final addAccount = await showDialog<bool>(
    context: context,
    builder: (context) {
      final colors = Theme.of(context).colorScheme;
      return AlertDialog(
        title: const Text('No Accounts'),
        content: const Text(
          "You aren't connected to a bluesky account yet, would you like to do that now?",
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              backgroundColor: colors.primary,
              foregroundColor: colors.onPrimary,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Add Account'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
        ],
      );
    },
  );
  if (addAccount == true && context.mounted) await AccountPage.open(context);
}

/// Asks which of [accounts] to use. Returns null if the user cancels.
Future<AccountReference?> showAccountPicker(
  BuildContext context,
  List<AccountReference> accounts,
) {
  return showDialog<AccountReference>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Choose one of your accounts to use:'),
      content: SingleChildScrollView(
        child: ListBody(
          children: [
            for (final account in accounts)
              ListTile(
                title: Text(account.login),
                onTap: () => Navigator.of(context).pop(account),
              ),
          ],
        ),
      ),
    ),
  );
}
