import 'package:flutter/material.dart';

/// Asks the user what went wrong before sending an error report.
///
/// Returns what they typed, or null if they cancel.
class ErrorReportDialog extends StatefulWidget {
  const ErrorReportDialog({super.key});

  @override
  State<ErrorReportDialog> createState() => _ErrorReportDialogState();
}

class _ErrorReportDialogState extends State<ErrorReportDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Send Error Report to Developer'),
      content: TextField(
        controller: _controller,
        decoration:
            const InputDecoration(hintText: 'What went wrong in the app?'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('Send'),
        ),
      ],
    );
  }
}
