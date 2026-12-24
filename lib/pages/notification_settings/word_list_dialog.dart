import 'package:flutter/material.dart';

/// Lets the user edit a list of words.
///
/// Returns the new list if the user saves it, or null if they cancel.
class WordListDialog extends StatefulWidget {
  const WordListDialog({
    super.key,
    required this.title,
    required this.description,
    required this.words,
  });

  final String title;
  final String description;

  /// The words to start with.
  final List<String> words;

  @override
  State<WordListDialog> createState() => _WordListDialogState();
}

class _WordListDialogState extends State<WordListDialog> {
  final _controller = TextEditingController();
  late final List<String> _words = [...widget.words];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _addWord() {
    // Every post contains the empty string, so adding it as a blocked word
    // would silently stop all notifications.
    final word = _controller.text.trim();
    if (word.isNotEmpty) setState(() => _words.add(word));
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.description),
            const SizedBox(height: 10),
            TextField(
              controller: _controller,
              decoration: const InputDecoration(
                labelText: 'Add a word',
                hintText: 'Enter a word',
              ),
              onSubmitted: (_) => _addWord(),
            ),
            ElevatedButton(onPressed: _addWord, child: const Text('Add')),
            const SizedBox(height: 10),
            for (final (index, word) in _words.indexed)
              ListTile(
                title: Text(word),
                trailing: IconButton(
                  icon: const Icon(Icons.delete),
                  onPressed: () => setState(() => _words.removeAt(index)),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_words),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
