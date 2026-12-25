/// Dialog and snack bar helpers shared by several screens.
library;

import 'dart:async';

import 'package:blue_notify/services/logs.dart';
import 'package:flutter/material.dart';

/// Asks the user to confirm an action. Returns true only if they confirmed.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Runs [action] behind a loading dialog.
///
/// The user can close the dialog early with the back button, which does not stop
/// [action], unless [canClose] is false.
///
/// The dialog always closes, even if [action] throws. The error is then passed
/// on to the caller.
Future<T> runWithLoadingDialog<T>(
  BuildContext context,
  Future<T> Function() action, {
  bool canClose = true,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final route = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: canClose,
      child: const _LoadingDialog(),
    ),
  );
  unawaited(navigator.push(route));
  try {
    return await action();
  } finally {
    // Remove this exact route, in case another one is now on top of it or the
    // user has already closed it with the back button.
    if (route.isActive) navigator.removeRoute(route);
  }
}

/// Shows a short [message] at the bottom of the screen.
void showSnackBar(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

/// Tells the user if [upload] fails, for a change already saved on the device.
///
/// Takes a [messenger] rather than a context, as the widget that made the
/// change may be gone by the time the upload fails.
Future<void> warnIfUploadFails(
  ScaffoldMessengerState messenger,
  Future<void> upload, {
  String message =
      'Saved on this device, but the server could not be updated. Try "Force Resync" in Settings.',
}) async {
  try {
    await upload;
  } catch (e, stackTrace) {
    Logs.report('Could not upload settings', e, stackTrace);
    if (!messenger.mounted) return;
    // Several quick changes can all fail; one warning is enough.
    messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _LoadingDialog extends StatelessWidget {
  const _LoadingDialog();

  @override
  Widget build(BuildContext context) {
    return const AlertDialog(
      content: Row(
        children: [
          CircularProgressIndicator(),
          SizedBox(width: 5),
          Text('Loading'),
        ],
      ),
    );
  }
}
