import 'package:blue_notify/services/logs.dart';
import 'package:f_logs/f_logs.dart' show LogLevel;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fakes.dart';

LogCaller? topLevelFunction() => callerFromStackTrace(StackTrace.current, 0);

class Example {
  LogCaller? method() => callerFromStackTrace(StackTrace.current, 0);
}

class RecordingLogStore extends FakeLogStore {
  LogCaller? lastCaller;

  @override
  void write(
    LogLevel level,
    String message, {
    LogCaller? caller,
    StackTrace? stackTrace,
  }) =>
      lastCaller = caller;
}

class Component {
  Future<void> start() async {
    await Future<void>.delayed(Duration.zero);
    Logs.info('started');
  }
}

void main() {
  tearDown(() => Logs.store = FakeLogStore());

  test('finds the calling class and method', () {
    expect(Example().method(), (className: 'Example', methodName: 'method'));
    expect(
      topLevelFunction(),
      (className: '', methodName: 'topLevelFunction'),
    );
  });

  test('copes with a stack trace it cannot read', () {
    final stripped = StackTrace.fromString('*** *** ***\n#00 abs 00000');
    expect(callerFromStackTrace(stripped, 1), isNull);
    expect(callerFromStackTrace(stripped, 9), isNull);
  });

  test('records who logged a message', () async {
    final store = RecordingLogStore();
    Logs.store = store;
    await Component().start();
    expect(
      store.lastCaller,
      (className: 'Component', methodName: 'start'),
    );
  });

  test('keeps only the last lines', () {
    expect(lastLines('a\nb\nc', 2), 'b\nc');
    expect(lastLines('a\nb', 2), 'a\nb');
  });

  test('limits how much is kept in memory', () async {
    final store = MemoryLogStore(maxEntries: 2);
    for (final message in ['one', 'two', 'three']) {
      store.write(LogLevel.INFO, message);
    }
    expect(await store.export(), 'LogLevel.INFO: two\nLogLevel.INFO: three');
  });

  test('clears old logs once per day', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final store = FakeLogStore();
    Logs.store = store;
    Logs.clearOncePerDay(preferences, now: DateTime(2025, 1, 1, 9));
    Logs.clearOncePerDay(preferences, now: DateTime(2025, 1, 1, 23));
    expect(store.clearCount, 1);
    Logs.clearOncePerDay(preferences, now: DateTime(2025, 1, 2, 1));
    expect(store.clearCount, 2);
  });
}
