import 'package:blue_notify/models/notification_setting.dart';
import 'package:blue_notify/pages/notification_settings/notification_setting_options.dart';
import 'package:blue_notify/pages/notification_settings/username_display.dart';
import 'package:blue_notify/services/settings.dart';
import 'package:blue_notify/widgets/dialogs.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// One followed user, which expands to show their notification options.
class NotificationSettingTile extends StatelessWidget {
  const NotificationSettingTile({
    super.key,
    required this.setting,
    required this.initiallyExpanded,
    required this.onExpansionChanged,
  });

  final NotificationSetting setting;
  final bool initiallyExpanded;
  final ValueChanged<bool> onExpansionChanged;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      title: UsernameDisplay(
        displayName: setting.displayName,
        handle: setting.cachedHandle,
        owner: _ownerName(context.read<Settings>()),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      initiallyExpanded: initiallyExpanded,
      onExpansionChanged: onExpansionChanged,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.expand_more),
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed: () => _confirmAndDelete(context),
          ),
        ],
      ),
      children: [NotificationSettingOptions(setting: setting)],
    );
  }

  /// The account this setting belongs to, or null if there is only one account
  /// and so no need to say which.
  String? _ownerName(Settings settings) {
    if (settings.accounts.length <= 1) return null;
    for (final account in settings.accounts) {
      if (account.did == setting.accountDid) return account.login;
    }
    return setting.accountDid;
  }

  Future<void> _confirmAndDelete(BuildContext context) async {
    final settings = context.read<Settings>();
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: 'Confirm Deletion',
      message: 'Are you sure you want to delete this notification setting?',
      confirmLabel: 'Delete',
    );
    if (!confirmed) return;
    await warnIfUploadFails(
      messenger,
      settings.removeNotificationSetting(setting.key),
    );
  }
}
