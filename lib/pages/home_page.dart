import 'package:blue_notify/pages/notification_settings/notification_settings_page.dart';
import 'package:blue_notify/pages/overview/overview_page.dart';
import 'package:blue_notify/pages/settings/settings_page.dart';
import 'package:flutter/material.dart';

/// The app's main screen: a navigation bar that switches between tabs.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _pages = [
    OverviewPage(),
    NotificationSettingsPage(),
    SettingsPage(),
  ];

  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _pages[_selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        indicatorColor: Theme.of(context).colorScheme.secondary,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Overview'),
          NavigationDestination(
            icon: Icon(Icons.notification_add),
            label: 'Edit Notifications',
          ),
          NavigationDestination(icon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }
}
