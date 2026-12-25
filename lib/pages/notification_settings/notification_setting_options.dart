import 'package:blue_notify/models/notification_setting.dart';
import 'package:blue_notify/models/post_type.dart';
import 'package:blue_notify/pages/notification_settings/word_list_dialog.dart';
import 'package:blue_notify/services/settings.dart';
import 'package:blue_notify/widgets/dialogs.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// The switches and word filters for one followed user.
class NotificationSettingOptions extends StatelessWidget {
  const NotificationSettingOptions({super.key, required this.setting});

  final NotificationSetting setting;

  @override
  Widget build(BuildContext context) {
    final settings = context.read<Settings>();
    final messenger = ScaffoldMessenger.of(context);
    return ColoredBox(
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: Column(
        children: [
          for (final type in PostType.values)
            SwitchListTile(
              title: Text(type.label),
              value: setting.postTypes.contains(type),
              onChanged: (enabled) => warnIfUploadFails(
                messenger,
                settings.setPostTypeEnabled(setting, type, enabled: enabled),
              ),
            ),
          _WordListTile(
            title: 'Required words',
            dialogTitle: 'Edit Required Words',
            description:
                'Only posts that contain any of these words will receive a notification. Leave empty to receive all notifications.',
            words: setting.wordAllowList,
            onSaved: (words) => warnIfUploadFails(
              messenger,
              settings.setWordAllowList(setting, words),
            ),
          ),
          _WordListTile(
            title: 'Blocked words',
            dialogTitle: 'Edit Blocked Words',
            description:
                'If a post contains any of these words, you will not receive a notification.',
            words: setting.wordBlockList,
            onSaved: (words) => warnIfUploadFails(
              messenger,
              settings.setWordBlockList(setting, words),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows a word filter and opens a dialog to edit it when tapped.
class _WordListTile extends StatelessWidget {
  const _WordListTile({
    required this.title,
    required this.dialogTitle,
    required this.description,
    required this.words,
    required this.onSaved,
  });

  final String title;
  final String dialogTitle;
  final String description;
  final List<String> words;
  final ValueChanged<List<String>> onSaved;

  Future<void> _edit(BuildContext context) async {
    final edited = await showDialog<List<String>>(
      context: context,
      builder: (_) => WordListDialog(
        title: dialogTitle,
        description: description,
        words: words,
      ),
    );
    if (edited != null) onSaved(edited);
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: () => _edit(context),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(words.isEmpty ? 'Not Set' : words.join(', ')),
      trailing: const Icon(Icons.edit),
    );
  }
}
