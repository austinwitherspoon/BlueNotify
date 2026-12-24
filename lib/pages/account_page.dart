import 'package:blue_notify/models/account_reference.dart';
import 'package:blue_notify/services/bluesky_service.dart';
import 'package:blue_notify/services/logs.dart';
import 'package:blue_notify/services/settings.dart';
import 'package:blue_notify/widgets/dialogs.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Lets the user connect a Bluesky account by entering its handle.
class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  /// Opens this page on top of the current one.
  static Future<void> open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const AccountPage()),
      );

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final _usernameController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  String? _error;

  @override
  void dispose() {
    _usernameController.dispose();
    super.dispose();
  }

  Future<void> _addAccount() async {
    if (!_formKey.currentState!.validate()) return;
    final handle = normalizeHandle(_usernameController.text);
    _usernameController.text = handle;

    final bluesky = context.read<BlueskyService>();
    final AccountReference account;
    try {
      final profile = await runWithLoadingDialog(
        context,
        () => bluesky.getProfile(handle),
      );
      account = AccountReference(login: handle, did: profile.did);
    } catch (e, stackTrace) {
      Logs.error('Invalid account!: $e', stackTrace: stackTrace);
      if (mounted) setState(() => _error = 'Could not find account');
      return;
    }

    if (!mounted) return;
    context.read<Settings>().addAccount(account);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final error = _error;
    return Scaffold(
      appBar: AppBar(title: const Text('Add Account')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Please enter your bluesky handle! (e.g. alice.bsky.social).\n'
                "We use this to grab a list of people you're following.",
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _usernameController,
                decoration: const InputDecoration(labelText: 'Username'),
                autocorrect: false,
                enableSuggestions: false,
                validator: (value) => value == null || value.isEmpty
                    ? 'Please enter your username'
                    : null,
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    error,
                    style: theme.textTheme.bodyMedium!
                        .copyWith(color: theme.colorScheme.error),
                  ),
                ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _addAccount,
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: theme.colorScheme.onPrimary,
                ),
                child: const Text('Add Account'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Turns what the user typed into a full Bluesky handle.
///
/// Removes spaces and a leading `@`, and adds `.bsky.social` if there is no
/// domain. For example, `@Alice` becomes `alice.bsky.social`.
@visibleForTesting
String normalizeHandle(String input) {
  var handle = input.replaceAll(' ', '').toLowerCase();
  if (handle.startsWith('@')) handle = handle.substring(1);
  return handle.contains('.') ? handle : '$handle.bsky.social';
}
