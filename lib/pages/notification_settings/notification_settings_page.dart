import 'package:blue_notify/models/notification_setting.dart';
import 'package:blue_notify/models/profile.dart';
import 'package:blue_notify/pages/notification_settings/account_dialogs.dart';
import 'package:blue_notify/pages/notification_settings/follow_picker_dialog.dart';
import 'package:blue_notify/pages/notification_settings/notification_setting_tile.dart';
import 'package:blue_notify/services/logs.dart';
import 'package:blue_notify/services/push_tokens.dart';
import 'package:blue_notify/services/settings.dart';
import 'package:blue_notify/widgets/dialogs.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// The tab for choosing who to be notified about, and for which posts.
class NotificationSettingsPage extends StatefulWidget {
  const NotificationSettingsPage({super.key});

  @override
  State<NotificationSettingsPage> createState() =>
      _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends State<NotificationSettingsPage> {
  final _searchController = TextEditingController();
  String _query = '';

  /// The rows that are expanded.
  ///
  /// Each row handles being tapped by itself. This remembers the result for
  /// when a row is scrolled out of view and back.
  final _expanded = <NotificationSettingKey>{};

  /// Part of every row's key. Changing it makes all rows start over from
  /// [_expanded], for when rows are expanded or collapsed from here.
  int _expansionVersion = 0;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _search(String query) {
    setState(() {
      _query = query.toLowerCase();
      _collapseAll();
    });
  }

  void _collapseAll() {
    if (_expanded.isEmpty) return;
    _expanded.clear();
    _expansionVersion++;
  }

  Future<void> _addNotifications() async {
    final settings = context.read<Settings>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<PushTokens>().requestPermission();
    } catch (e, stackTrace) {
      Logs.report('Could not get a push token', e, stackTrace);
      if (!mounted) return;
      showSnackBar(
        context,
        'Could not set up notifications. Check your connection and try again.',
      );
      return;
    }
    if (!mounted) return;

    final accounts = settings.accounts;
    if (accounts.isEmpty) return showNoAccountsDialog(context);
    final account = accounts.length == 1
        ? accounts.first
        : await showAccountPicker(context, accounts);
    if (account == null || !mounted) return;

    final profiles = await showDialog<List<Profile>>(
      context: context,
      builder: (_) => FollowPickerDialog(account: account),
    );
    if (profiles == null || profiles.isEmpty) return;

    final added = [
      for (final profile in profiles)
        NotificationSetting(
          followDid: profile.did,
          accountDid: account.did,
          cachedHandle: profile.handle,
          cachedName: profile.displayName,
        ),
    ];
    if (mounted) {
      // Clear the search so that the new rows are listed.
      _searchController.clear();
      setState(() {
        _query = '';
        _expanded.addAll(added.map((setting) => setting.key));
        _expansionVersion++;
      });
    }
    await warnIfUploadFails(messenger, settings.addNotificationSettings(added));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Notification Settings')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                labelText: 'Search',
                hintText: 'Search notification settings',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: _search,
            ),
          ),
          Expanded(
            child: Consumer<Settings>(
              builder: (context, settings, _) {
                final visible = filterNotificationSettings(
                  settings.notificationSettings,
                  _query,
                );
                return ListView.builder(
                  // Leave room to scroll the last row above the add button.
                  padding: const EdgeInsets.only(bottom: 80),
                  itemCount: visible.length,
                  itemBuilder: (context, index) => _buildTile(visible[index]),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addNotifications,
        tooltip: 'Add Notification',
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildTile(NotificationSetting setting) {
    return NotificationSettingTile(
      key: ValueKey((setting.key, _expansionVersion)),
      setting: setting,
      initiallyExpanded: _expanded.contains(setting.key),
      onExpansionChanged: (isExpanded) => isExpanded
          ? _expanded.add(setting.key)
          : _expanded.remove(setting.key),
    );
  }
}

/// Returns the [settings] whose name or handle contains [lowerCaseQuery],
/// sorted by name.
@visibleForTesting
List<NotificationSetting> filterNotificationSettings(
  Iterable<NotificationSetting> settings,
  String lowerCaseQuery,
) {
  final matches = [
    for (final setting in settings)
      (name: setting.displayName.toLowerCase(), setting: setting),
  ]
    ..removeWhere(
      (match) =>
          !match.name.contains(lowerCaseQuery) &&
          !match.setting.cachedHandle.toLowerCase().contains(lowerCaseQuery),
    )
    ..sort((a, b) => a.name.compareTo(b.name));
  return [for (final match in matches) match.setting];
}
