import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:blue_notify/models/account_reference.dart';
import 'package:blue_notify/models/notification_setting.dart';
import 'package:blue_notify/models/post_type.dart';
import 'package:blue_notify/models/profile.dart';
import 'package:blue_notify/services/blue_notify_api.dart';
import 'package:blue_notify/services/logs.dart';
import 'package:blue_notify/services/push_tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_udid/flutter_udid.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The user's connected accounts, notification settings and preferences.
///
/// Changes are saved on the device and listeners are notified straight away.
/// Notification settings are then sent to the backend; methods that change them
/// return a future that completes once the backend has accepted the change.
class Settings extends ChangeNotifier {
  Settings({
    required SharedPreferences preferences,
    required BlueNotifyApi api,
    required PushTokens tokens,
    Future<String?> Function() readDeviceUuid = _readDeviceUuid,
  })  : _preferences = preferences,
        _api = api,
        _tokens = tokens,
        _deviceUuid = readDeviceUuid;

  static const _accountsKey = 'accounts';
  static const _notificationSettingsKey = 'notificationSettings';
  static const _newestFirstKey = 'newestFirst';

  final SharedPreferences _preferences;
  final BlueNotifyApi _api;
  final PushTokens _tokens;
  final Future<String?> Function() _deviceUuid;

  late List<AccountReference> _accounts =
      _readList(_accountsKey, AccountReference.fromJson);
  late List<NotificationSetting> _notificationSettings = _withoutDuplicates(
    _readList(_notificationSettingsKey, NotificationSetting.fromJson),
  );

  /// Completes, without an error, as each upload still running ends.
  final _runningUploads = <Future<void>>{};

  /// The Bluesky accounts the user has connected.
  List<AccountReference> get accounts => UnmodifiableListView(_accounts);

  /// Who the user is notified about, and for which posts.
  List<NotificationSetting> get notificationSettings =>
      UnmodifiableListView(_notificationSettings);

  /// Whether the notification history shows the newest first.
  bool get newestFirst => _preferences.getBool(_newestFirstKey) ?? true;

  set newestFirst(bool value) =>
      unawaited(_preferences.setBool(_newestFirstKey, value));

  /// Connects [account], unless it is already connected.
  void addAccount(AccountReference account) {
    Logs.info('Adding account with DID: ${account.did}');
    if (_accounts.any((existing) => existing.did == account.did)) {
      Logs.info('Account already exists, not adding');
      return;
    }
    _accounts.add(account);
    _saveAccounts();
    notifyListeners();
  }

  /// Disconnects the account with this [did] and stops its notifications.
  ///
  /// The account is removed from this device even if the backend can't be
  /// reached. In that case this throws, as notifications may still arrive.
  Future<void> removeAccount(String did) async {
    Logs.info('Removing account with DID: $did');
    final hadSettings = _notificationSettings.any((s) => s.accountDid == did);
    _accounts.removeWhere((account) => account.did == did);
    _notificationSettings.removeWhere((s) => s.accountDid == did);
    _saveAccounts();
    _saveNotificationSettings();
    notifyListeners();
    if (!hadSettings && _tokens.last == null) {
      // The backend has never heard of this device, so there is nothing to
      // update. Asking for a token now could show a permission prompt.
      return;
    }
    await _afterRunningUploads(_sendSettings);
  }

  /// Adds [settings], skipping any followed user that already has one.
  Future<void> addNotificationSettings(Iterable<NotificationSetting> settings) {
    final existing = {for (final s in _notificationSettings) s.key};
    for (final setting in settings) {
      if (!existing.add(setting.key)) continue;
      Logs.info('Adding notification setting for ${setting.followDid}');
      _notificationSettings.add(setting);
    }
    return saveNotificationSettings();
  }

  /// Turns notifications for one [type] of post on or off.
  Future<void> setPostTypeEnabled(
    NotificationSetting setting,
    PostType type, {
    required bool enabled,
  }) {
    Logs.info(
      '${enabled ? 'Adding' : 'Removing'} post type $type '
      'for ${setting.followDid}',
    );
    return _update(
      setting,
      (current) => current.copyWith(
        postTypes: enabled
            ? {...current.postTypes, type}
            : current.postTypes.difference({type}),
      ),
    );
  }

  /// Only notify about posts containing one of [words]; empty allows all posts.
  Future<void> setWordAllowList(
    NotificationSetting setting,
    List<String> words,
  ) =>
      _update(setting, (current) => current.copyWith(wordAllowList: words));

  /// Never notify about posts containing any of [words].
  Future<void> setWordBlockList(
    NotificationSetting setting,
    List<String> words,
  ) =>
      _update(setting, (current) => current.copyWith(wordBlockList: words));

  /// Updates the saved names of any followed users found in [profiles].
  ///
  /// Names are only for display, so the backend doesn't need to know.
  void updateNames(Iterable<Profile> profiles) {
    final byDid = {for (final profile in profiles) profile.did: profile};
    var changed = false;
    for (final (index, setting) in _notificationSettings.indexed) {
      final profile = byDid[setting.followDid];
      if (profile == null || setting.hasNamesOf(profile)) continue;
      _notificationSettings[index] = setting.withNamesOf(profile);
      changed = true;
    }
    if (!changed) return;
    Logs.info('Updating saved names');
    _saveNotificationSettings();
    notifyListeners();
  }

  /// Stops all notifications for one followed user.
  Future<void> removeNotificationSetting(NotificationSettingKey key) {
    Logs.info(
      'Removing notification setting for ${key.followDid} '
      '(account ${key.accountDid})',
    );
    _notificationSettings.removeWhere((setting) => setting.key == key);
    return saveNotificationSettings();
  }

  /// Saves the settings on the device and sends all of them to the backend.
  Future<void> saveNotificationSettings() {
    Logs.info('Saving notification settings');
    _saveNotificationSettings();
    notifyListeners();
    return uploadSettings();
  }

  /// Gets a new push token and sends all settings to the backend again.
  ///
  /// Fixes devices whose token has stopped receiving notifications.
  Future<void> forceResync() async {
    Logs.info('Forcing resync');
    if (!kIsWeb) await _tokens.reset();
    await saveNotificationSettings();
  }

  /// Rereads preferences from disk, in case they changed in the background.
  Future<void> reload() async {
    await _preferences.reload();
    notifyListeners();
  }

  /// Returns all accounts and notification settings as JSON.
  String exportToJson() => jsonEncode({
        'accounts': _accounts,
        'notificationSettings': _notificationSettings,
      });

  /// Replaces all accounts and settings with a backup from [exportToJson].
  ///
  /// Throws, leaving everything unchanged, if [json] is not a valid backup.
  /// This only changes the device; call [uploadSettings] to update the backend.
  void importFromJson(String json) {
    final data = jsonDecode(json) as Map<String, dynamic>;
    final accounts = [
      for (final account in data['accounts'] as List<dynamic>)
        AccountReference.fromJson(account as Map<String, dynamic>),
    ];
    final notificationSettings = [
      for (final setting in data['notificationSettings'] as List<dynamic>)
        NotificationSetting.fromJson(setting as Map<String, dynamic>),
    ];

    _accounts = accounts;
    _notificationSettings = _withoutDuplicates(notificationSettings);
    _saveAccounts();
    _saveNotificationSettings();
    notifyListeners();
  }

  /// Deletes everything stored about the user, on the backend and then here.
  Future<void> deleteAccountData() {
    Logs.info('Deleting all account data');
    return _afterRunningUploads(() async {
      await _api.deleteAccount(
        token: await _tokens.get(),
        deviceUuid: await _deviceUuid(),
      );
      await _api.deleteSettings(await _tokens.refresh());
      _accounts = [];
      _notificationSettings = [];
      await _preferences.clear();
      notifyListeners();
    });
  }

  /// Attaches the user's identity to any errors reported from now on.
  void updateSentryUser() {
    final account = _accounts.firstOrNull;
    final user = SentryUser(
      id: _tokens.last,
      username: account?.did,
      name: account?.login,
    );
    Sentry.configureScope((scope) => scope.setUser(user));
  }

  /// Applies [change] to the stored setting for the same user as [setting].
  ///
  /// [setting] itself may be out of date if several changes are made quickly.
  Future<void> _update(
    NotificationSetting setting,
    NotificationSetting Function(NotificationSetting current) change,
  ) {
    final index = _notificationSettings.indexWhere((s) => s.key == setting.key);
    if (index < 0) return Future.value();
    _notificationSettings[index] = change(_notificationSettings[index]);
    return saveNotificationSettings();
  }

  /// Keeps only the last setting for each followed user.
  ///
  /// Older versions could store duplicates. The backend keeps the last too, so
  /// this does not change who the user is notified about.
  static List<NotificationSetting> _withoutDuplicates(
    List<NotificationSetting> settings,
  ) =>
      {for (final setting in settings) setting.key: setting}.values.toList();

  /// Sends all accounts and settings to the backend straight away.
  Future<void> uploadSettings() => _track(_sendSettings());

  /// Runs [update] once every upload already running has finished or failed.
  ///
  /// For removing data, as an older upload that arrives later would bring the
  /// data back, and there might never be another upload to correct that.
  Future<void> _afterRunningUploads(Future<void> Function() update) =>
      _track(Future.wait(_runningUploads).then((_) => update()));

  /// Remembers [upload] as running until it finishes or fails.
  Future<void> _track(Future<void> upload) {
    late final Future<void> settled;
    // The caller handles a failure; anything waiting only needs it to be over.
    settled = upload.then((_) {}, onError: (_) {}).whenComplete(() {
      _runningUploads.remove(settled);
    });
    _runningUploads.add(settled);
    return upload;
  }

  Future<void> _sendSettings() async {
    final token = await _tokens.refresh();
    updateSentryUser();
    await _api.uploadSettings(
      token: token,
      accounts: _accounts,
      notificationSettings: _notificationSettings,
      deviceUuid: await _deviceUuid(),
    );
    Logs.info('Notification settings saved');
  }

  void _saveAccounts() {
    Logs.info('Saving accounts');
    unawaited(_writeList(_accountsKey, _accounts));
  }

  void _saveNotificationSettings() =>
      unawaited(_writeList(_notificationSettingsKey, _notificationSettings));

  Future<void> _writeList(String key, List<Object> items) =>
      _preferences.setStringList(key, [for (final i in items) jsonEncode(i)]);

  List<T> _readList<T>(String key, T Function(Map<String, dynamic>) fromJson) {
    Logs.info('Loading $key');
    return [
      for (final item in _preferences.getStringList(key) ?? const <String>[])
        fromJson(jsonDecode(item) as Map<String, dynamic>),
    ];
  }

  /// Reads an ID that stays the same when the push token changes.
  ///
  /// Browsers have no such ID, so this returns null on web.
  static Future<String?> _readDeviceUuid() async =>
      kIsWeb ? null : await FlutterUdid.udid;
}
