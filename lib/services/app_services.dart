import 'package:blue_notify/services/blue_notify_api.dart';
import 'package:blue_notify/services/bluesky_service.dart';
import 'package:blue_notify/services/notification_history.dart';
import 'package:blue_notify/services/notification_opener.dart';
import 'package:blue_notify/services/push_messaging.dart';
import 'package:blue_notify/services/push_tokens.dart';
import 'package:blue_notify/services/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Creates and connects the services the app is built on.
///
/// There is one instance, created in `main`. Widgets reach the services through
/// `Provider`; tests can pass in fakes.
class AppServices {
  AppServices({
    required SharedPreferences preferences,
    this.messaging = const PushMessaging(),
    BlueNotifyApi? api,
    BlueskyService? bluesky,
  })  : api = api ?? BlueNotifyApi(),
        bluesky = bluesky ?? BlueskyService(),
        tokens = PushTokens(preferences: preferences, messaging: messaging) {
    settings =
        Settings(preferences: preferences, api: this.api, tokens: tokens);
    history = NotificationHistory(
      settings: settings,
      api: this.api,
      tokens: tokens,
    );
    opener = NotificationOpener(
      settings: settings,
      api: this.api,
      tokens: tokens,
      messaging: messaging,
    );
  }

  final PushMessaging messaging;
  final BlueNotifyApi api;
  final BlueskyService bluesky;
  final PushTokens tokens;
  late final Settings settings;
  late final NotificationHistory history;
  late final NotificationOpener opener;
}
