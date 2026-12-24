import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestServices services;
  setUp(() async {
    services = await TestServices.create();
    services.backend.notifications = [
      for (final day in [2, 3, 1])
        {'id': day, 'created_at': '2025-01-0${day}T00:00:00'},
    ];
  });
  List<int> ids() => [for (final n in services.app.history.notifications) n.id];

  test('sorts by time and remembers the order', () async {
    final history = services.app.history;
    await history.reload();
    expect(ids(), [3, 2, 1]);
    history.toggleSortOrder();
    expect(ids(), [1, 2, 3]);
    expect(services.preferences.getBool('newestFirst'), isFalse);
  });

  test('does not load again while the history is fresh', () async {
    services.app.history.loadIfStale();
    await pumpEventQueue();
    services.app.history.loadIfStale();
    await pumpEventQueue();
    expect(services.backend.requests, hasLength(1));
    expect(services.app.history.isLoading, isFalse);
  });

  test('stops loading if this device has no token', () async {
    services = await TestServices.create(token: null);
    await services.app.history.reload();
    expect(services.app.history.isLoading, isFalse);
    expect(services.backend.requests, isEmpty);
  });

  test('keeps the old list and reports an error if loading fails', () async {
    final history = services.app.history;
    await history.reload();
    services.backend.statusCode = 500;
    final error = history.errors.first;
    await history.reload();
    expect(await error, 'Error loading notifications: network error 500');
    expect(history.isLoading, isFalse);
    expect(ids(), [3, 2, 1]);
  });

  test('ignores a slow response that a newer reload replaced', () async {
    final history = services.app.history;
    final slowResponse = Completer<void>();
    services.backend.beforeResponse = (_) =>
        services.backend.requests.length > 1
            ? Future.value()
            : slowResponse.future;
    final slow = history.reload();
    await pumpEventQueue();
    await history.clear();
    slowResponse.complete();
    await slow;
    expect(ids(), isEmpty);
    expect(history.isLoading, isFalse);
  });

  test('puts a notification back if it cannot be deleted', () async {
    final history = services.app.history;
    await history.reload();
    services.backend.statusCode = 500;
    final removal = history.remove(history.notifications[1]);
    expect(ids(), [3, 1]);
    await removal;
    expect(ids(), [3, 2, 1]);
  });
}
