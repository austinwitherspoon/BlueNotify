import 'dart:async';

import 'package:blue_notify/models/account_reference.dart';
import 'package:blue_notify/models/profile.dart';
import 'package:blue_notify/pages/notification_settings/follow_picker_controller.dart';
import 'package:blue_notify/pages/notification_settings/username_display.dart';
import 'package:blue_notify/services/bluesky_service.dart';
import 'package:blue_notify/services/settings.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Lets the user choose who to be notified about.
///
/// Returns the chosen profiles, or null if the user cancels.
class FollowPickerDialog extends StatefulWidget {
  const FollowPickerDialog({super.key, required this.account});

  /// The connected account whose follows are listed.
  final AccountReference account;

  @override
  State<FollowPickerDialog> createState() => _FollowPickerDialogState();
}

class _FollowPickerDialogState extends State<FollowPickerDialog> {
  late final FollowPickerController _controller;

  @override
  void initState() {
    super.initState();
    final settings = context.read<Settings>();
    final accountDid = widget.account.did;
    final alreadyAdded = {
      for (final setting in settings.notificationSettings)
        if (setting.accountDid == accountDid) setting.followDid,
    };
    _controller = FollowPickerController(
      bluesky: context.read<BlueskyService>(),
      accountDid: accountDid,
      isAlreadyAdded: (profile) => alreadyAdded.contains(profile.did),
      // While the latest names are at hand, update the ones already saved.
      onLoaded: settings.updateNames,
    );
    unawaited(_controller.loadFollowing());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Choose users to receive notifications for:'),
      content: SizedBox(
        // AlertDialog measures its content to choose a width, but a lazily
        // built list can't be measured. A fixed width avoids that; smaller
        // screens still shrink it to fit.
        width: 480,
        child: Column(
          children: [
            TextField(
              decoration: const InputDecoration(
                labelText: 'Search',
                hintText: 'Search for users',
              ),
              onChanged: _controller.search,
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: _controller,
                builder: (context, _) => _FollowList(controller: _controller),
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
          onPressed: () => Navigator.of(context).pop(_controller.selected),
          child: const Text('Add'),
        ),
      ],
    );
  }
}

/// The users that match the current search.
///
/// Rows are built only as they scroll into view, because an account can follow
/// thousands of users.
class _FollowList extends StatelessWidget {
  const _FollowList({required this.controller});

  final FollowPickerController controller;

  @override
  Widget build(BuildContext context) {
    if (controller.isLoading) {
      return const Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: EdgeInsets.all(16),
          child: CircularProgressIndicator(),
        ),
      );
    }

    final results = controller.results;
    final message = controller.message;
    return CustomScrollView(
      slivers: [
        if (message != null)
          SliverToBoxAdapter(
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: controller.isMessageWarning
                  ? const TextStyle(color: Colors.red)
                  : null,
            ),
          ),
        SliverList.builder(
          itemCount: results.length,
          itemBuilder: (context, index) => _FollowTile(
            profile: results[index],
            controller: controller,
          ),
        ),
      ],
    );
  }
}

class _FollowTile extends StatelessWidget {
  _FollowTile({required this.profile, required this.controller})
      : super(key: ValueKey(profile.did));

  final Profile profile;
  final FollowPickerController controller;

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      title: UsernameDisplay(
        displayName: profile.displayName ?? profile.handle,
        handle: profile.handle,
      ),
      value: controller.isSelected(profile),
      onChanged: (selected) =>
          controller.setSelected(profile, selected: selected ?? false),
    );
  }
}
