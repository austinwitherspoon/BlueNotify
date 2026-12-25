import 'dart:async';
import 'dart:collection';

import 'package:blue_notify/models/server_notification.dart';
import 'package:blue_notify/services/blue_notify_api.dart';
import 'package:blue_notify/services/logs.dart';
import 'package:blue_notify/services/push_tokens.dart';
import 'package:blue_notify/services/settings.dart';
import 'package:flutter/foundation.dart';

/// The notifications previously sent to this device.
///
/// Lives for as long as the app does, so switching tabs doesn't have to load
/// the history again.
class NotificationHistory extends ChangeNotifier {
  NotificationHistory({
    required Settings settings,
    required BlueNotifyApi api,
    required PushTokens tokens,
  })  : _settings = settings,
        _api = api,
        _tokens = tokens;

  /// How long a loaded history is shown before it is loaded again.
  static const _maxAge = Duration(minutes: 1);

  final Settings _settings;
  final BlueNotifyApi _api;
  final PushTokens _tokens;
  final _errors = StreamController<String>.broadcast();

  List<ServerNotification> _notifications = [];
  bool _isLoading = true;
  DateTime? _loadedAt;
  int _latestReload = 0;

  /// IDs the user has deleted. A reload that started before the backend
  /// deleted them would otherwise bring them back.
  final _removedIds = <int>{};

  /// Changes whenever the whole history is discarded.
  int _generation = 0;

  /// The notifications, in the order chosen by the user.
  List<ServerNotification> get notifications =>
      UnmodifiableListView(_notifications);

  /// Whether to show a loading indicator in place of [notifications].
  bool get isLoading => _isLoading;

  /// Whether the newest notifications are listed first.
  bool get newestFirst => _settings.newestFirst;

  /// Emits a message to show the user when something fails.
  Stream<String> get errors => _errors.stream;

  /// Loads the history again unless that was done within the last minute.
  ///
  /// Safe to call from `initState`: listeners are only notified later.
  void loadIfStale() {
    final loadedAt = _loadedAt;
    if (loadedAt != null && DateTime.now().difference(loadedAt) < _maxAge) {
      return;
    }
    _isLoading = true;
    scheduleMicrotask(reload);
  }

  /// Loads the history from the backend. Failures are sent to [errors].
  ///
  /// The current notifications stay visible if [showLoading] is false.
  Future<void> reload({bool showLoading = true}) async {
    if (_tokens.last == null) {
      Logs.info('No token available, cannot reload notifications');
      _isLoading = false;
      notifyListeners();
      return;
    }
    if (showLoading) {
      _isLoading = true;
      notifyListeners();
    }

    final thisReload = ++_latestReload;
    try {
      final notifications = await _api.getNotifications(await _tokens.get());
      if (thisReload != _latestReload) return;
      _notifications = [
        for (final notification in notifications)
          if (!_removedIds.contains(notification.id)) notification,
      ];
      _sort();
      _loadedAt = DateTime.now();
    } catch (e, stackTrace) {
      if (thisReload != _latestReload) return;
      _reportError('Error loading notifications', e, stackTrace);
    }
    _isLoading = false;
    notifyListeners();
  }

  /// Deletes [notification], putting it back if the backend can't.
  Future<void> remove(ServerNotification notification) async {
    final index = _notifications.indexOf(notification);
    if (index < 0) return;
    Logs.info('Removing notification at index $index');
    final generation = _generation;
    _notifications.removeAt(index);
    _removedIds.add(notification.id);
    notifyListeners();
    try {
      await _api.deleteNotification(await _tokens.get(), notification.id);
      Logs.info('Notification deleted successfully');
    } catch (e, stackTrace) {
      _removedIds.remove(notification.id);
      // There is nothing to put back if everything has since been deleted.
      if (generation != _generation) return;
      _notifications.add(notification);
      _sort();
      notifyListeners();
      _reportError('Error deleting notification', e, stackTrace);
    }
  }

  /// Deletes every notification.
  Future<void> clear() async {
    final generation = _generation;
    final latestReload = _latestReload;
    try {
      await _api.clearNotifications(await _tokens.get());
    } catch (e, stackTrace) {
      if (generation != _generation) return;
      _reportError('Error clearing notifications', e, stackTrace);
      return;
    }
    // If the history was discarded in the meantime, what is listed now is newer.
    if (generation != _generation) return;
    Logs.info('Notifications cleared');
    final reloadedMeanwhile = latestReload != _latestReload;
    _discardAll();
    // That reload may have found a notification sent after the backend cleared
    // the history, so load it again rather than lose it.
    if (reloadedMeanwhile) await reload(showLoading: false);
  }

  /// Forgets the history, for when the backend no longer has it.
  void reset() {
    _loadedAt = null;
    _discardAll();
  }

  /// Switches between newest first and oldest first.
  void toggleSortOrder() {
    _settings.newestFirst = !_settings.newestFirst;
    _sort();
    notifyListeners();
  }

  void _discardAll() {
    _generation++;
    // Ignore any reload that has already started.
    _latestReload++;
    _notifications = [];
    _isLoading = false;
    notifyListeners();
  }

  void _sort() {
    final direction = newestFirst ? -1 : 1;
    _notifications
        .sort((a, b) => direction * a.createdAt.compareTo(b.createdAt));
  }

  void _reportError(String message, Object error, StackTrace stackTrace) {
    Logs.error('$message: $error', stackTrace: stackTrace);
    if (!_errors.isClosed) _errors.add('$message: $error');
  }

  @override
  void dispose() {
    unawaited(_errors.close());
    super.dispose();
  }
}
