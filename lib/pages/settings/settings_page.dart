import 'dart:convert';

import 'package:blue_notify/pages/settings/account_section.dart';
import 'package:blue_notify/pages/settings/error_report_dialog.dart';
import 'package:blue_notify/pages/settings/settings_button.dart';
import 'package:blue_notify/services/logs.dart';
import 'package:blue_notify/services/notification_history.dart';
import 'package:blue_notify/services/push_tokens.dart';
import 'package:blue_notify/services/settings.dart';
import 'package:blue_notify/widgets/dialogs.dart';
import 'package:blue_notify/widgets/shoutout.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// The tab for managing accounts, backups and troubleshooting.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    // Leave the banner out if it would crowd out the settings.
    final hasRoomForShoutOut = MediaQuery.sizeOf(context).height > 650 &&
        MediaQuery.textScalerOf(context).scale(10) < 20;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              children: [
                SettingsButton(
                  label: 'Force Resync',
                  onPressed: () => _forceResync(context),
                ),
                SettingsButton(
                  label: 'Send Error Report to Developer',
                  onPressed: () => _sendErrorReport(context),
                ),
                const Divider(),
                const AccountSection(),
                const Divider(),
                SettingsButton(
                  label: 'Backup Settings',
                  onPressed: () => _backUp(context),
                ),
                SettingsButton(
                  label: 'Restore Settings',
                  onPressed: () => _restore(context),
                ),
                SettingsButton(
                  label: 'Delete all BlueNotify account data',
                  onPressed: () => _deleteAccountData(context),
                ),
              ],
            ),
          ),
          if (hasRoomForShoutOut) const ShoutOut(),
        ],
      ),
    );
  }

  Future<void> _forceResync(BuildContext context) async {
    final settings = context.read<Settings>();
    final tokens = context.read<PushTokens>();
    await _runAndShowResult(
      context,
      failureMessage: 'Resync failed',
      action: () async {
        await tokens.requestPermission();
        await settings.forceResync();
        return 'Resync completed';
      },
    );
  }

  Future<void> _sendErrorReport(BuildContext context) async {
    final settings = context.read<Settings>();
    final description = await showDialog<String>(
      context: context,
      builder: (_) => const ErrorReportDialog(),
    );
    if (description == null || description.isEmpty) return;

    Logs.info('User feedback: $description');
    settings.updateSentryUser();
    final sent = await Logs.sendToDeveloper();
    if (!context.mounted) return;
    showSnackBar(
      context,
      sent
          ? 'Error report sent successfully.'
          : 'Failed to send error report! Please try again later.',
    );
  }

  Future<void> _backUp(BuildContext context) async {
    final settings = context.read<Settings>();
    await _runAndShowResult(
      context,
      failureMessage: 'Backup failed',
      action: () async {
        final path = await FilePicker.platform.saveFile(
          dialogTitle: 'Select location to save settings backup',
          fileName: 'blue_notify_settings.json',
          bytes: utf8.encode(settings.exportToJson()),
        );
        // No path means the user cancelled, except on web, where the file is
        // downloaded and the path is never known.
        if (path == null && !kIsWeb) return null;
        return 'Settings backed up successfully.';
      },
    );
  }

  Future<void> _restore(BuildContext context) async {
    final settings = context.read<Settings>();
    final result = await FilePicker.platform.pickFiles(
      dialogTitle: 'Select settings backup file to restore',
      type: FileType.custom,
      allowedExtensions: ['json'],
      withData: true,
    );
    if (result == null || !context.mounted) return;
    await _runAndShowResult(
      context,
      failureMessage: 'Restore failed',
      action: () async {
        final json = utf8.decode(result.files.single.bytes!);
        settings.importFromJson(json);
        try {
          await settings.uploadSettings();
        } catch (e, stackTrace) {
          Logs.report('Could not upload restored settings', e, stackTrace);
          return 'Settings restored on this device, but could not be synced. Try "Force Resync".';
        }
        return 'Settings restored successfully.';
      },
    );
  }

  Future<void> _deleteAccountData(BuildContext context) async {
    final settings = context.read<Settings>();
    final history = context.read<NotificationHistory>();
    final confirmed = await showConfirmDialog(
      context,
      title: 'Confirm Removal',
      message:
          'Are you sure you want to remove all of your data from BlueNotify? You will no longer receive notifications.',
      confirmLabel: 'Remove',
    );
    if (!confirmed || !context.mounted) return;
    await _runAndShowResult(
      context,
      failureMessage: 'Could not remove account data',
      action: () async {
        await settings.deleteAccountData();
        history.reset();
        return 'Account data removed.';
      },
    );
  }

  /// Runs [action] behind a loading dialog, then shows the message it returns.
  ///
  /// Nothing is shown if it returns null. If it throws, [failureMessage] is
  /// shown with the error.
  Future<void> _runAndShowResult(
    BuildContext context, {
    required String failureMessage,
    required Future<String?> Function() action,
  }) async {
    String? message;
    try {
      message = await runWithLoadingDialog(context, action);
    } catch (e, stackTrace) {
      Logs.report(failureMessage, e, stackTrace);
      message = '$failureMessage: $e';
    }
    if (message != null && context.mounted) showSnackBar(context, message);
  }
}
