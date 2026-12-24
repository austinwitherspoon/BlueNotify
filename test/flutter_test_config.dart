import 'dart:async';

import 'package:blue_notify/services/logs.dart';

import 'support/fakes.dart';

/// Runs before the tests in every file.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  Logs.store = FakeLogStore();
  await testMain();
}
