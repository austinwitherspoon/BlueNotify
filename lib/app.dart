import 'dart:async';

import 'package:blue_notify/pages/home_page.dart';
import 'package:blue_notify/services/app_services.dart';
import 'package:blue_notify/services/logs.dart';
import 'package:blue_notify/theme.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// The root widget.
///
/// Provides [services] to the widgets below it, and responds to push messages
/// and to the app moving in and out of the background.
class Application extends StatefulWidget {
  const Application({super.key, required this.services});

  final AppServices services;

  @override
  State<Application> createState() => _ApplicationState();
}

class _ApplicationState extends State<Application> {
  late final AppLifecycleListener _lifecycleListener;
  late final List<StreamSubscription<void>> _subscriptions;
  Key _appKey = UniqueKey();
  bool _wasPaused = false;

  AppServices get _services => widget.services;

  @override
  void initState() {
    super.initState();
    _services.settings.updateSentryUser();
    _lifecycleListener =
        AppLifecycleListener(onStateChange: _onLifecycleChange);
    _subscriptions = [
      _services.messaging.onMessageOpenedApp
          .listen(_services.opener.openFromPush),
      _services.messaging.onMessage.listen((_) {
        Logs.info('Got a message whilst in the foreground!');
        unawaited(_services.history.reload(showLoading: false));
      }),
    ];
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _lifecycleListener.dispose();
    super.dispose();
  }

  void _onLifecycleChange(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      Logs.info('App paused.');
      _wasPaused = true;
    } else if (state == AppLifecycleState.resumed && _wasPaused) {
      _wasPaused = false;
      unawaited(_refresh());
    }
  }

  /// Loads anything that may have changed while the app was in the background.
  Future<void> _refresh() async {
    Logs.info('App resumed, reloading settings');
    await _services.settings.reload();
    if (!mounted) return;
    setState(() => _appKey = UniqueKey());
    await _services.history.reload(showLoading: false);
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider.value(value: _services.api),
        Provider.value(value: _services.bluesky),
        Provider.value(value: _services.tokens),
        Provider.value(value: _services.opener),
        ChangeNotifierProvider.value(value: _services.settings),
        ChangeNotifierProvider.value(value: _services.history),
      ],
      child: MaterialApp(
        key: _appKey,
        title: 'BlueNotify - Bluesky Notifications',
        theme: lightTheme,
        darkTheme: darkTheme,
        home: const HomePage(),
      ),
    );
  }
}
