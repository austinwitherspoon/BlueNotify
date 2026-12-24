import 'dart:async';
import 'dart:convert';

import 'package:blue_notify/models/notification_setting.dart';
import 'package:blue_notify/models/post_type.dart';
import 'package:blue_notify/models/profile.dart';
import 'package:blue_notify/services/blue_notify_api.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('saves an account once and notifies listeners', () async {
    final services = await TestServices.create();
    final settings = services.app.settings;
    var changes = 0;
    settings
      ..addListener(() => changes++)
      ..addAccount(alice)
      ..addAccount(alice);
    expect(settings.accounts.single.did, alice.did);
    expect(changes, 1);
    expect(
      services.preferences.getStringList('accounts'),
      ['{"login":"alice.bsky.social","did":"did:alice"}'],
    );
  });

  test('removing an account stops its notifications', () async {
    final forBob = NotificationSetting(
      followDid: 'did:Carol',
      accountDid: bob.did,
      cachedHandle: 'carol.bsky.social',
    );
    final services = await TestServices.create(
      accounts: [alice, bob],
      settings: [settingFor('Carol'), forBob],
    );
    final settings = services.app.settings;
    await settings.removeAccount(alice.did);

    expect(settings.notificationSettings.single.accountDid, bob.did);
    expect(
      services.preferences.getStringList('notificationSettings'),
      hasLength(1),
    );
    final upload = services.backend.uploads.single;
    expect(upload['accounts'], [
      {'account_did': bob.did},
    ]);
    expect(upload['notification_settings'], [forBob.toApiJson()]);
  });

  test('removes an account here even if the backend is down', () async {
    final services = await TestServices.create(
      accounts: [alice],
      settings: [settingFor('Carol')],
    );
    services.backend.statusCode = 500;
    await expectLater(
      services.app.settings.removeAccount(alice.did),
      throwsA(isA<ApiException>()),
    );
    expect(services.app.settings.accounts, isEmpty);
    expect(services.app.settings.notificationSettings, isEmpty);
  });

  test('removing an account that was never uploaded stays offline', () async {
    final services = await TestServices.create(accounts: [alice], token: null);
    await services.app.settings.removeAccount(alice.did);
    expect(services.app.settings.accounts, isEmpty);
    expect(services.app.tokens.last, isNull);
    expect(services.backend.requests, isEmpty);
  });

  test('does not let callers modify the lists', () async {
    final settings = (await TestServices.create()).app.settings;
    expect(() => settings.accounts.add(alice), throwsUnsupportedError);
    expect(
      () => settings.notificationSettings.add(settingFor('Carol')),
      throwsUnsupportedError,
    );
  });

  test('changing a setting saves it and uploads everything', () async {
    final carol = settingFor('Carol');
    final services = await TestServices.create(
      accounts: [alice],
      settings: [carol, settingFor('Dave')],
    );
    final settings = services.app.settings;
    await settings.setPostTypeEnabled(
      settings.notificationSettings.first,
      PostType.reply,
      enabled: true,
    );

    expect(
      services.preferences.getStringList('notificationSettings')!.first,
      contains('"postTypes":["post","reply"]'),
    );
    final upload = services.backend.uploads.single;
    expect(upload['device_uuid'], 'device-uuid');
    expect(upload['notification_settings'], hasLength(2));
  });

  test('word lists can be set and cleared', () async {
    final services = await TestServices.create(settings: [settingFor('Carol')]);
    final settings = services.app.settings;
    await settings
        .setWordBlockList(settings.notificationSettings.single, ['spoiler']);
    expect(settings.notificationSettings.single.wordBlockList, ['spoiler']);
    await settings.setWordBlockList(settings.notificationSettings.single, []);
    expect(settings.notificationSettings.single.wordBlockList, isEmpty);
  });

  test('updates saved names without contacting the backend', () async {
    final services = await TestServices.create(
      settings: [settingFor('Carol'), settingFor('Dave')],
    );
    final settings = services.app.settings;
    await settings.setWordBlockList(
      settings.notificationSettings.first,
      ['spoiler'],
    );
    services.backend.requests.clear();
    var changes = 0;
    settings.addListener(() => changes++);

    final renamed =
        Profile(did: 'did:Carol', handle: 'caz.example', displayName: 'Caz');
    settings
      ..updateNames([renamed, Profile(did: 'did:other', handle: 'other.test')])
      ..updateNames([renamed]);

    expect(
      settings.notificationSettings.map((s) => s.displayName),
      ['Caz', 'Dave'],
    );
    final carol = settings.notificationSettings.first;
    expect(carol.cachedHandle, 'caz.example');
    expect(carol.wordBlockList, ['spoiler']);
    expect(
      services.preferences.getStringList('notificationSettings')!.first,
      contains('caz.example'),
    );
    expect(changes, 1);
    expect(services.backend.requests, isEmpty);
  });

  test('does not add the same followed user twice', () async {
    final services = await TestServices.create(settings: [settingFor('Carol')]);
    final settings = services.app.settings;
    await settings
        .addNotificationSettings([settingFor('Carol'), settingFor('Dave')]);
    expect(
      settings.notificationSettings.map((s) => s.cachedName),
      ['Carol', 'Dave'],
    );
  });

  test('drops duplicates from old versions, as the backend does', () async {
    final newest = settingFor('Carol').copyWith(wordBlockList: ['spoiler']);
    final duplicates = [settingFor('Carol'), settingFor('Dave'), newest];
    final services = await TestServices.create(settings: duplicates);
    final settings = services.app.settings;
    void expectNoDuplicates() {
      expect(
        settings.notificationSettings.map((s) => s.cachedName),
        ['Carol', 'Dave'],
      );
      expect(settings.notificationSettings.first.wordBlockList, ['spoiler']);
    }

    expectNoDuplicates();
    settings.importFromJson(
      jsonEncode({'accounts': <Object>[], 'notificationSettings': duplicates}),
    );
    expectNoDuplicates();
  });

  test('keeps every change made before the screen updates', () async {
    final services = await TestServices.create(settings: [settingFor('Carol')]);
    final settings = services.app.settings;
    final shown = settings.notificationSettings.single;
    await Future.wait([
      settings.setPostTypeEnabled(shown, PostType.reply, enabled: true),
      settings.setPostTypeEnabled(shown, PostType.repost, enabled: true),
      settings.setWordAllowList(shown, ['cats']),
      settings.setWordBlockList(shown, ['spoiler']),
    ]);
    final saved = settings.notificationSettings.single;
    expect(saved.postTypes, {PostType.post, PostType.reply, PostType.repost});
    expect(saved.wordAllowList, ['cats']);
    expect(saved.wordBlockList, ['spoiler']);
  });

  test('every change uploads all settings straight away', () async {
    final services = await TestServices.create(
      settings: [settingFor('Carol'), settingFor('Dave')],
    );
    final settings = services.app.settings;
    final stalled = Completer<void>();
    services.backend.beforeResponse = (_) => stalled.future;

    final changes = [
      for (final type in [PostType.reply, PostType.repost])
        settings.setPostTypeEnabled(
          settings.notificationSettings.first,
          type,
          enabled: true,
        ),
    ];
    await pumpEventQueue();

    expect(services.backend.uploads, hasLength(2));
    for (final upload in services.backend.uploads) {
      expect(upload['notification_settings'], hasLength(2));
    }
    expect(
      services.backend.uploads.last['notification_settings'],
      [for (final s in settings.notificationSettings) s.toApiJson()],
    );
    stalled.complete();
    await Future.wait(changes);
  });

  test('a failed upload is reported and does not block the next', () async {
    final services = await TestServices.create();
    services.backend.statusCode = 500;
    await expectLater(
      services.app.settings.saveNotificationSettings(),
      throwsA(isA<ApiException>()),
    );
    services.backend.statusCode = 200;
    await services.app.settings.saveNotificationSettings();
  });

  test('a backup can be restored on another device', () async {
    final source = await TestServices.create(
      accounts: [alice],
      settings: [settingFor('Carol')],
    );
    final backup = source.app.settings.exportToJson();

    final target = await TestServices.create();
    target.app.settings.importFromJson(backup);
    expect(target.app.settings.exportToJson(), backup);
    expect(target.preferences.getStringList('accounts'), hasLength(1));
    expect(
      target.preferences.getStringList('notificationSettings'),
      hasLength(1),
    );
  });

  test('an invalid backup changes nothing', () async {
    final services = await TestServices.create(accounts: [alice]);
    final invalid = jsonEncode({
      'accounts': [bob],
      'notificationSettings': [<String, Object?>{}],
    });
    expect(
      () => services.app.settings.importFromJson(invalid),
      throwsA(anything),
    );
    expect(services.app.settings.accounts.single.did, alice.did);
    expect(services.backend.requests, isEmpty);
  });

  test('force resync replaces the token before uploading', () async {
    final services = await TestServices.create();
    await services.app.settings.forceResync();
    expect(services.backend.log, ['POST /settings/new-token']);
    expect(services.app.tokens.last, 'new-token');
  });

  test('deleting account data clears the backend and the device', () async {
    final services = await TestServices.create(
      accounts: [alice],
      settings: [settingFor('Carol')],
    );
    final settings = services.app.settings;
    await settings.deleteAccountData();
    expect(services.backend.log, ['DELETE /account', 'DELETE /settings/token']);
    expect(settings.accounts, isEmpty);
    expect(settings.notificationSettings, isEmpty);
    expect(services.preferences.getKeys(), isEmpty);
  });

  group('while an earlier change is still uploading', () {
    late TestServices services;
    late Completer<void> stalled;
    late Future<void> earlierChange;

    setUp(() async {
      final forBob = NotificationSetting(
        followDid: 'did:Carol',
        accountDid: bob.did,
        cachedHandle: 'carol.bsky.social',
      );
      services = await TestServices.create(
        accounts: [alice, bob],
        settings: [settingFor('Carol'), forBob],
      );
      stalled = Completer<void>();
      services.backend.beforeResponse = (_) =>
          services.backend.requests.length > 1
              ? Future.value()
              : stalled.future;
      final settings = services.app.settings;
      earlierChange = settings.setPostTypeEnabled(
        settings.notificationSettings.first,
        PostType.reply,
        enabled: true,
      );
      await pumpEventQueue();
    });

    test('removing an account waits, but other changes do not', () async {
      final settings = services.app.settings;
      final uploads = services.backend.uploads;
      expect(uploads.single['accounts'], hasLength(2));

      final removal = settings.removeAccount(alice.did);
      await pumpEventQueue();
      expect(settings.accounts.single.did, bob.did);
      expect(services.backend.uploads, hasLength(1));

      await settings.setPostTypeEnabled(
        settings.notificationSettings.single,
        PostType.repost,
        enabled: true,
      );
      expect(services.backend.uploads, hasLength(2));

      stalled.complete();
      await Future.wait([earlierChange, removal]);
      expect(services.backend.uploads, hasLength(3));
      for (final upload in services.backend.uploads.skip(1)) {
        expect(upload['accounts'], [
          {'account_did': bob.did},
        ]);
      }
    });

    test('deleting all data waits, even if that upload fails', () async {
      final settings = services.app.settings;
      final removal = settings.removeAccount(alice.did);
      final deletion = settings.deleteAccountData();
      await pumpEventQueue();
      expect(services.backend.log, ['POST /settings/token']);

      stalled.completeError(Exception('offline'));
      await expectLater(earlierChange, throwsException);
      await Future.wait([removal, deletion]);
      expect(services.backend.log, [
        'POST /settings/token',
        'POST /settings/token',
        'DELETE /account',
        'DELETE /settings/token',
      ]);
      expect(settings.accounts, isEmpty);
      expect(services.preferences.getKeys(), isEmpty);
    });
  });

  test('keeps local data if the backend cannot delete the account', () async {
    final services = await TestServices.create(accounts: [alice]);
    services.backend.statusCode = 500;
    await expectLater(
      services.app.settings.deleteAccountData(),
      throwsA(isA<ApiException>()),
    );
    expect(services.app.settings.accounts, hasLength(1));
  });
}
