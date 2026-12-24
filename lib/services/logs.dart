import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:f_logs/f_logs.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show DateUtils;
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App-wide logging.
///
/// Every message is stored on the device, so a user can choose to send recent
/// logs to the developer, and is also added to Sentry as a breadcrumb that
/// gives context to crash reports.
abstract final class Logs {
  /// Only the most recent lines are sent in an error report.
  static const _maxLinesToSend = 5000;

  /// Where messages are stored. Tests can replace this.
  @visibleForTesting
  static LogStore store = kIsWeb ? MemoryLogStore() : DeviceLogStore();

  /// Records normal activity.
  static void info(String message) => _log(LogLevel.INFO, message);

  /// Records something unexpected that the app recovered from.
  static void warning(String message) => _log(LogLevel.WARNING, message);

  /// Records a failure. Uses the current stack trace if none is given.
  static void error(String message, {StackTrace? stackTrace}) =>
      _log(LogLevel.ERROR, message, stackTrace ?? StackTrace.current);

  /// Records a failure and also reports it to Sentry as an event.
  static void report(String message, Object error, StackTrace stackTrace) {
    _log(LogLevel.ERROR, '$message: $error', stackTrace);
    unawaited(Sentry.captureException(error, stackTrace: stackTrace));
  }

  /// Deletes old logs the first time the app runs each day.
  static void clearOncePerDay(SharedPreferences preferences, {DateTime? now}) {
    const key = 'lastClearLogHistory';
    final today = now ?? DateTime.now();
    final lastClear =
        DateTime.fromMillisecondsSinceEpoch(preferences.getInt(key) ?? 0);
    if (DateUtils.isSameDay(lastClear, today)) return;
    unawaited(preferences.setInt(key, today.millisecondsSinceEpoch));
    store.clear();
    info('Log history cleared');
  }

  /// Sends recent logs to the developer and returns whether that succeeded.
  static Future<bool> sendToDeveloper() async {
    try {
      final logs = lastLines(await store.export(), _maxLinesToSend);
      final attachment = SentryAttachment.fromIntList(
        utf8.encode(logs),
        'logs.txt',
        contentType: 'text/plain',
      );
      await Sentry.captureMessage(
        'User Sent Logs',
        withScope: (scope) => scope.addAttachment(attachment),
      );
      info('Logs sent');
      return true;
    } catch (e, stackTrace) {
      report('Failed to send logs', e, stackTrace);
      return false;
    }
  }

  static void _log(LogLevel level, String message, [StackTrace? stackTrace]) {
    // Looking up the caller means capturing and parsing a stack trace. On web
    // that is very slow in debug builds, and the names are not usable in any
    // build, so it is only done on mobile.
    final caller = kIsWeb ? null : callerFromStackTrace(StackTrace.current, 2);

    unawaited(
      Sentry.addBreadcrumb(
        Breadcrumb(
          message: message,
          category: caller?.className,
          level: _sentryLevels[level],
        ),
      ),
    );
    store.write(level, message, caller: caller, stackTrace: stackTrace);
  }

  static const _sentryLevels = {
    LogLevel.INFO: SentryLevel.info,
    LogLevel.WARNING: SentryLevel.warning,
    LogLevel.ERROR: SentryLevel.error,
  };
}

/// The function that wrote a log message.
///
/// The class name is empty for top-level functions.
typedef LogCaller = ({String className, String methodName});

final _stackFrame = RegExp(r'^#\d+\s+(\S.*) \(.+\)$');

/// Finds the function at [depth] in [stackTrace], where 0 is the innermost.
///
/// Only that one line is parsed, which is much cheaper than parsing the whole
/// trace. Returns null if the line is not in the Dart VM's format, for example
/// because the build has had its symbols stripped.
@visibleForTesting
LogCaller? callerFromStackTrace(StackTrace stackTrace, int depth) {
  final lines = const LineSplitter().convert(stackTrace.toString());
  if (depth >= lines.length) return null;
  final member = _stackFrame.firstMatch(lines[depth])?.group(1);
  if (member == null) return null;
  final parts = member.replaceAll('<anonymous closure>', '<fn>').split('.');
  return parts.length == 1
      ? (className: '', methodName: parts.first)
      : (className: parts[0], methodName: parts[1]);
}

/// Returns the last [count] lines of [text].
@visibleForTesting
String lastLines(String text, int count) {
  final lines = text.split('\n');
  if (lines.length <= count) return text;
  return lines.sublist(lines.length - count).join('\n');
}

/// Stores log messages until they are exported or cleared.
abstract interface class LogStore {
  void write(
    LogLevel level,
    String message, {
    LogCaller? caller,
    StackTrace? stackTrace,
  });

  /// Returns everything stored, oldest first.
  Future<String> export();

  void clear();
}

/// Keeps logs in a database on the device. Not available on web.
class DeviceLogStore implements LogStore {
  @override
  void write(
    LogLevel level,
    String message, {
    LogCaller? caller,
    StackTrace? stackTrace,
  }) {
    FLog.logThis(
      className: caller?.className ?? '',
      methodName: caller?.methodName ?? '',
      text: message,
      type: level,
      stacktrace: stackTrace,
    );
  }

  @override
  Future<String> export() async => (await FLog.exportLogs()).readAsString();

  @override
  void clear() => unawaited(FLog.clearLogs());
}

/// Keeps the most recent logs in memory, for platforms with no file system.
class MemoryLogStore implements LogStore {
  MemoryLogStore({this.maxEntries = 5000});

  /// Older entries are dropped, so a long session can't use unlimited memory.
  final int maxEntries;

  final _entries = ListQueue<String>();

  @override
  void write(
    LogLevel level,
    String message, {
    LogCaller? caller,
    StackTrace? stackTrace,
  }) {
    final entry = [
      '$level: $message',
      if (stackTrace != null) 'Stacktrace: $stackTrace',
    ].join('\n');
    debugPrint(entry);
    _entries.add(entry);
    if (_entries.length > maxEntries) _entries.removeFirst();
  }

  @override
  Future<String> export() async => _entries.join('\n');

  @override
  void clear() => _entries.clear();
}
