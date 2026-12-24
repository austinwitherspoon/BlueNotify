import 'package:blue_notify/models/post_type.dart';
import 'package:blue_notify/models/profile.dart';
import 'package:blue_notify/pages/notification_settings/follow_picker_dialog.dart';
import 'package:blue_notify/pages/notification_settings/notification_setting_tile.dart';
import 'package:blue_notify/pages/notification_settings/notification_settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/pump_app.dart';

void main() {
  const tab = 'Edit Notifications';

  test('filters by name or handle and sorts by name', () {
    final settings = ['dave', 'Carol', 'Erin'].map(settingFor);
    List<String?> names(String query) => [
          for (final setting in filterNotificationSettings(settings, query))
            setting.cachedName,
        ];
    expect(names(''), ['Carol', 'dave', 'Erin']);
    expect(names('erin.bsky'), ['Erin']);
    expect(names('nobody'), isEmpty);
  });

  testWidgets('a row stays open while its options change', (t) async {
    final services = await TestServices.create(
      accounts: [alice],
      settings: [settingFor('Carol')],
    );
    await t.pumpApp(services, tab: tab);
    await t.tapAndSettle(find.text('Carol'));
    final state = t.state(find.byType(ExpansionTile));

    await t.tapAndSettle(find.text('Repost'));
    expect(
      services.app.settings.notificationSettings.single.postTypes,
      {PostType.post, PostType.repost},
    );
    expect(
      t
          .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'Repost'))
          .value,
      isTrue,
    );
    // The row must be updated in place: rebuilding every row from scratch on
    // each change is what made this screen slow.
    expect(t.state(find.byType(ExpansionTile)), same(state));
  });

  testWidgets('searching filters and collapses the rows', (t) async {
    final services = await TestServices.create(
      accounts: [alice],
      settings: [settingFor('Carol'), settingFor('Dave')],
    );
    await t.pumpApp(services, tab: tab);
    await t.tapAndSettle(find.text('Carol'));
    expect(find.byType(SwitchListTile), findsWidgets);
    await t.enterText(find.byType(TextField), 'CAR');
    await t.pumpAndSettle();
    expect(find.byType(SwitchListTile), findsNothing);
    expect(find.byType(NotificationSettingTile), findsOneWidget);
  });

  testWidgets('says which account a row is for if there are several',
      (t) async {
    final services = await TestServices.create(
      accounts: [alice, bob],
      settings: [settingFor('Carol')],
    );
    await t.pumpApp(services, tab: tab);
    expect(find.text('Account: alice.bsky.social'), findsOneWidget);
  });

  testWidgets('deletes a row only once confirmed', (t) async {
    final services = await TestServices.create(
      accounts: [alice],
      settings: [settingFor('Carol')],
    );
    await t.pumpApp(services, tab: tab);
    await t.tapAndSettle(find.byIcon(Icons.delete));
    await t.tapAndSettle(find.text('Cancel'));
    expect(find.text('Carol'), findsOneWidget);
    await t.tapAndSettle(find.byIcon(Icons.delete));
    await t.tapAndSettle(find.text('Delete'));
    expect(find.text('Carol'), findsNothing);
    expect(services.backend.uploads.last['notification_settings'], isEmpty);
  });

  testWidgets('edits blocked words, ignoring blank ones', (t) async {
    final services = await TestServices.create(
      accounts: [alice],
      settings: [settingFor('Carol')],
    );
    await t.pumpApp(services, tab: tab);
    await t.tapAndSettle(find.text('Carol'));
    await t.ensureVisible(find.text('Blocked words'));
    await t.tapAndSettle(find.text('Blocked words'));

    final field = find.widgetWithText(TextField, 'Add a word');
    for (final word in ['spoiler', '  ', ' ads ']) {
      await t.enterText(field, word);
      await t.tapAndSettle(find.widgetWithText(ElevatedButton, 'Add'));
    }
    await t.tapAndSettle(find.text('Save'));
    expect(
      services.app.settings.notificationSettings.single.wordBlockList,
      ['spoiler', 'ads'],
    );
    expect(find.text('spoiler, ads'), findsOneWidget);
  });

  testWidgets('adds the chosen users and expands their rows', (t) async {
    final services = await TestServices.create(
      accounts: [alice],
      settings: [settingFor('Carol')],
    );
    services.bluesky.following = [
      Profile(did: 'did:Carol', handle: 'carol.bsky.social'),
      Profile(did: 'did:Dave', handle: 'dave.example', displayName: 'Dave'),
    ];
    await t.pumpApp(services, tab: tab);
    await t.tapAndSettle(find.byType(FloatingActionButton));
    expect(services.messaging.permissionRequests, 1);
    expect(find.byType(CheckboxListTile), findsOneWidget);

    await t.tapAndSettle(find.text('Dave'));
    await t.tapAndSettle(find.widgetWithText(TextButton, 'Add'));
    expect(find.byType(FollowPickerDialog), findsNothing);
    expect(
      services.app.settings.notificationSettings.map((s) => s.followDid),
      ['did:Carol', 'did:Dave'],
    );
    expect(find.byType(SwitchListTile), findsNWidgets(PostType.values.length));
  });

  testWidgets('opening the picker refreshes the names already listed',
      (t) async {
    final services = await TestServices.create(
      accounts: [alice],
      settings: [settingFor('Carol')],
    );
    services.bluesky.following = [
      Profile(did: 'did:Carol', handle: 'caz.example', displayName: 'Caz'),
    ];
    await t.pumpApp(services, tab: tab);
    await t.tapAndSettle(find.byType(FloatingActionButton));
    await t.tapAndSettle(find.text('Cancel'));
    expect(find.text('Caz'), findsOneWidget);
    expect(find.text('caz.example'), findsOneWidget);
    expect(find.text('Carol'), findsNothing);
  });

  testWidgets('asks which account to use if there are several', (t) async {
    final services = await TestServices.create(accounts: [alice, bob]);
    services.bluesky.following = [Profile(did: 'did:d', handle: 'dave.test')];
    await t.pumpApp(services, tab: tab);
    await t.tapAndSettle(find.byType(FloatingActionButton));
    await t.tapAndSettle(find.text('bob.bsky.social'));
    await t.tapAndSettle(find.byType(CheckboxListTile));
    await t.tapAndSettle(find.widgetWithText(TextButton, 'Add'));
    expect(
      services.app.settings.notificationSettings.single.accountDid,
      bob.did,
    );
  });

  testWidgets('says so if there is no push token, and can be retried',
      (t) async {
    final services = await TestServices.create(accounts: [alice], token: null);
    services.messaging.token = null;
    await t.pumpApp(services, tab: tab);
    await t.tapAndSettle(find.byType(FloatingActionButton));
    expect(
      find.textContaining('Could not set up notifications'),
      findsOneWidget,
    );
    expect(find.byType(FollowPickerDialog), findsNothing);

    // Wait for the message to go away, as it covers the button.
    await t.pumpAndSettle(const Duration(seconds: 5));
    services.messaging.token = 'token';
    await t.tapAndSettle(find.byType(FloatingActionButton));
    expect(find.byType(FollowPickerDialog), findsOneWidget);
  });

  testWidgets('offers to connect an account if there is none', (t) async {
    await t.pumpApp(await TestServices.create(), tab: tab);
    await t.tapAndSettle(find.byType(FloatingActionButton));
    expect(find.text('No Accounts'), findsOneWidget);
    await t.tapAndSettle(find.text('Add Account'));
    expect(find.widgetWithText(AppBar, 'Add Account'), findsOneWidget);
  });

  group('warns if the backend could not be updated', () {
    final warning = find.textContaining('server could not be updated');
    late TestServices services;

    Future<void> open(WidgetTester t) async {
      services = await TestServices.create(
        accounts: [alice],
        settings: [settingFor('Carol')],
      );
      await t.pumpApp(services, tab: tab);
      services.backend.statusCode = 500;
    }

    testWidgets('after flipping switches, showing one warning', (t) async {
      await open(t);
      await t.tapAndSettle(find.text('Carol'));
      await t.tap(find.text(PostType.repost.label));
      await t.tap(find.text(PostType.post.label));
      await t.pumpAndSettle();
      expect(warning, findsOneWidget);
      expect(
        services.app.settings.notificationSettings.single.postTypes,
        {PostType.repost},
      );
      // The warning would come back if more than one was waiting.
      await t.pumpAndSettle(const Duration(seconds: 5));
      expect(warning, findsNothing);
    });

    testWidgets('after editing words', (t) async {
      await open(t);
      await t.tapAndSettle(find.text('Carol'));
      await t.ensureVisible(find.text('Required words'));
      await t.tapAndSettle(find.text('Required words'));
      await t.tapAndSettle(find.text('Save'));
      expect(warning, findsOneWidget);
    });

    testWidgets('after deleting a row', (t) async {
      await open(t);
      await t.tapAndSettle(find.byIcon(Icons.delete));
      await t.tapAndSettle(find.text('Delete'));
      expect(find.text('Carol'), findsNothing);
      expect(warning, findsOneWidget);
    });

    testWidgets('after adding someone', (t) async {
      await open(t);
      services.bluesky.following = [
        Profile(did: 'did:Dave', handle: 'dave.example', displayName: 'Dave'),
      ];
      await t.tapAndSettle(find.byType(FloatingActionButton));
      await t.tapAndSettle(find.text('Dave'));
      await t.tapAndSettle(find.widgetWithText(TextButton, 'Add'));
      expect(find.text('Dave'), findsOneWidget);
      expect(warning, findsOneWidget);
    });
  });
}
