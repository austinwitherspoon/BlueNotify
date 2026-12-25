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

  test('stays quiet if a reload that was replaced fails', () async {
    final history = services.app.history;
    final messages = <String>[];
    history.errors.listen(messages.add);
    final slowFailure = Completer<void>();
    services.backend.beforeResponse = (_) =>
        services.backend.requests.length > 1
            ? Future.value()
            : slowFailure.future;
    final slow = history.reload();
    await pumpEventQueue();
    await history.reload();
    slowFailure.completeError(Exception('offline'));
    await slow;
    await pumpEventQueue();
    expect(messages, isEmpty);
    expect(ids(), [3, 2, 1]);
  });

  for (final reloadFinishesFirst in [true, false]) {
    test(
        'clearing keeps a notification that arrives meanwhile, if its reload '
        'finishes ${reloadFinishesFirst ? 'first' : 'last'}', () async {
      final history = services.app.history;
      await history.reload();
      final clearing = Completer<void>();
      final reloading = Completer<void>();
      services.backend.beforeResponse = (request) =>
          request.method == 'DELETE' ? clearing.future : reloading.future;
      final clear = history.clear();
      await pumpEventQueue();

      services.backend.notifications = [
        {'id': 4, 'created_at': '2025-01-04T00:00:00'},
      ];
      final reload = history.reload(showLoading: false);
      await pumpEventQueue();
      final inOrder =
          reloadFinishesFirst ? [reloading, clearing] : [clearing, reloading];
      for (final response in inOrder) {
        response.complete();
        await pumpEventQueue();
      }
      await Future.wait([clear, reload]);
      expect(ids(), [4]);
    });
  }

  group('while a notification is being deleted', () {
    late Completer<void> deletion;
    late Future<void> removal;
    final messages = <String>[];

    setUp(() async {
      deletion = Completer<void>();
      messages.clear();
      final history = services.app.history;
      history.errors.listen(messages.add);
      await history.reload();
      services.backend.beforeResponse = (request) =>
          request.method == 'DELETE' && request.url.path.endsWith('/2')
              ? deletion.future
              : Future.value();
      removal = history.remove(history.notifications[1]);
      await pumpEventQueue();
    });

    test('a reload does not bring it back', () async {
      await services.app.history.reload();
      expect(ids(), [3, 1]);
      deletion.complete();
      await removal;
      expect(ids(), [3, 1]);
    });

    test('a reload does not stop it being put back on failure', () async {
      await services.app.history.reload();
      deletion.completeError(Exception('offline'));
      await removal;
      expect(ids(), [3, 2, 1]);
    });

    test('clearing everything means it is not put back', () async {
      await services.app.history.clear();
      deletion.completeError(Exception('offline'));
      await removal;
      await pumpEventQueue();
      expect(ids(), isEmpty);
      expect(messages, isEmpty);
    });
  });

  for (final succeeds in [true, false]) {
    test(
        'a late ${succeeds ? 'response' : 'failure'} to clearing does not '
        'affect a history loaded after a reset', () async {
      final history = services.app.history;
      final messages = <String>[];
      history.errors.listen(messages.add);
      final clearing = Completer<void>();
      services.backend.beforeResponse = (request) =>
          request.method == 'DELETE' ? clearing.future : Future.value();
      final clear = history.clear();
      await pumpEventQueue();
      history.reset();
      await history.reload();

      succeeds
          ? clearing.complete()
          : clearing.completeError(Exception('offline'));
      await clear;
      await pumpEventQueue();
      expect(ids(), [3, 2, 1]);
      expect(messages, isEmpty);
    });
  }
}
