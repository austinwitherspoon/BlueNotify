import 'package:blue_notify/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

extension PumpApp on WidgetTester {
  /// Shows the whole app and, if given, switches to the tab named [tab].
  Future<void> pumpApp(TestServices services, {String? tab}) async {
    await pumpWidget(Application(services: services.app));
    await pumpAndSettle();
    if (tab != null) await openTab(tab);
  }

  Future<void> openTab(String tab) async {
    await tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(tab),
      ),
    );
    await pumpAndSettle();
  }

  /// Taps [finder], then waits for the result to finish appearing.
  Future<void> tapAndSettle(Finder finder) async {
    await tap(finder);
    await pumpAndSettle();
  }
}
