import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/pump_app.dart';

/// Answers file dialogs without showing them.
class FakeFilePicker extends FilePicker {
  Uint8List? fileToOpen;
  Uint8List? savedFile;
  bool isCancelled = false;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    dynamic Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    int compressionQuality = 30,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    final bytes = fileToOpen;
    if (bytes == null) return null;
    return FilePickerResult(
      [PlatformFile(name: 'backup.json', size: bytes.length, bytes: bytes)],
    );
  }

  @override
  Future<String?> saveFile({
    String? dialogTitle,
    String? fileName,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Uint8List? bytes,
    bool lockParentWindow = false,
  }) async {
    if (isCancelled) return null;
    savedFile = bytes;
    return '/backups/$fileName';
  }
}

void main() {
  late TestServices services;
  late FakeFilePicker filePicker;

  setUp(() async {
    FilePicker.platform = filePicker = FakeFilePicker();
    services = await TestServices.create(
      accounts: [alice],
      settings: [settingFor('Carol')],
    );
  });

  /// Opens the settings tab on a screen tall enough to show every button.
  Future<void> open(WidgetTester t) async {
    t.view
      ..physicalSize = const Size(400, 1200)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpApp(services, tab: 'Settings');
  }

  testWidgets('force resync reports success', (t) async {
    await open(t);
    await t.tapAndSettle(find.text('Force Resync'));
    expect(find.text('Resync completed'), findsOneWidget);
    expect(services.backend.log, contains('POST /settings/new-token'));
  });

  testWidgets('a failed resync does not leave the app stuck', (t) async {
    await open(t);
    services.backend.statusCode = 503;
    await t.tapAndSettle(find.text('Force Resync'));
    expect(find.text('Loading'), findsNothing);
    expect(find.text('Resync failed: network error 503'), findsOneWidget);
  });

  testWidgets('a resync gives up if the permission prompt is not answered',
      (t) async {
    await open(t);
    services.messaging.permissionGate = Completer<void>().future;
    await t.tap(find.text('Force Resync'));
    await t.pump();
    await t.pump(const Duration(seconds: 59));
    expect(find.text('Loading'), findsOneWidget);

    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(find.text('Loading'), findsNothing);
    expect(find.textContaining('Resync failed'), findsOneWidget);
    expect(services.backend.uploads, isEmpty);
  });

  testWidgets('removes an account and its notifications once confirmed',
      (t) async {
    await open(t);
    await t.tapAndSettle(find.byIcon(Icons.remove_circle));
    await t.tapAndSettle(find.text('Remove'));
    expect(find.text('No active accounts.'), findsOneWidget);
    expect(services.app.settings.accounts, isEmpty);
    expect(services.backend.uploads.single['notification_settings'], isEmpty);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('warns if the backend still has a removed account', (t) async {
    await open(t);
    services.backend.statusCode = 500;
    await t.tapAndSettle(find.byIcon(Icons.remove_circle));
    await t.tapAndSettle(find.text('Remove'));
    expect(find.text('No active accounts.'), findsOneWidget);
    expect(find.textContaining('may continue'), findsOneWidget);
  });

  testWidgets('backs up settings', (t) async {
    await open(t);
    await t.tapAndSettle(find.text('Backup Settings'));
    expect(find.text('Settings backed up successfully.'), findsOneWidget);
    expect(
      utf8.decode(filePicker.savedFile!),
      services.app.settings.exportToJson(),
    );
  });

  testWidgets('does not claim a cancelled backup was saved', (t) async {
    await open(t);
    filePicker.isCancelled = true;
    await t.tapAndSettle(find.text('Backup Settings'));
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Loading'), findsNothing);
  });

  testWidgets('restores settings', (t) async {
    await open(t);
    filePicker.fileToOpen = utf8.encode(
      jsonEncode({
        'accounts': [bob],
        'notificationSettings': [settingFor('Dave')],
      }),
    );
    await t.tapAndSettle(find.text('Restore Settings'));
    expect(find.text('Settings restored successfully.'), findsOneWidget);
    expect(find.text('bob.bsky.social'), findsOneWidget);
    expect(services.backend.uploads, hasLength(1));
  });

  testWidgets('says so if restored settings could not be synced', (t) async {
    await open(t);
    filePicker.fileToOpen = utf8.encode(
      jsonEncode({
        'accounts': [bob],
        'notificationSettings': [settingFor('Dave')],
      }),
    );
    services.backend.statusCode = 500;
    await t.tapAndSettle(find.text('Restore Settings'));
    expect(find.textContaining('could not be synced'), findsOneWidget);
    expect(find.textContaining('Restore failed'), findsNothing);
    expect(find.text('bob.bsky.social'), findsOneWidget);
  });

  testWidgets('a broken backup file shows an error and changes nothing',
      (t) async {
    await open(t);
    filePicker.fileToOpen = Uint8List.fromList([0xff, 0xfe]);
    await t.tapAndSettle(find.text('Restore Settings'));
    expect(find.textContaining('Restore failed'), findsOneWidget);
    expect(find.text('alice.bsky.social'), findsOneWidget);
  });

  testWidgets('deletes all data once confirmed', (t) async {
    await open(t);
    services.backend.notifications = [
      {'id': 1, 'created_at': '2025-01-01T00:00:00'},
    ];
    await services.app.history.reload();
    expect(services.app.history.notifications, hasLength(1));
    await t.tapAndSettle(find.text('Delete all BlueNotify account data'));
    await t.tapAndSettle(find.text('Remove'));
    expect(find.text('Account data removed.'), findsOneWidget);
    expect(services.app.history.notifications, isEmpty);
    await services.app.history.reload();
    expect(services.app.history.notifications, isEmpty);
    expect(find.text('No active accounts.'), findsOneWidget);
  });

  testWidgets('going back does not interrupt a resync', (t) async {
    await open(t);
    final token = Completer<void>();
    services.messaging.tokenGate = token.future;
    await t.tap(find.text('Force Resync'));
    // The loading spinner never settles, so wait a fixed time instead.
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.binding.handlePopRoute();
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Loading'), findsOneWidget);

    token.complete();
    await t.pumpAndSettle();
    expect(find.text('Loading'), findsNothing);
    expect(find.text('Resync completed'), findsOneWidget);
  });

  testWidgets('going back does not interrupt deleting all data', (t) async {
    await open(t);
    final deletion = Completer<void>();
    services.backend.beforeResponse = (_) => deletion.future;
    await t.tapAndSettle(find.text('Delete all BlueNotify account data'));
    await t.tap(find.text('Remove'));
    // The loading spinner never settles, so wait a fixed time instead.
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Loading'), findsOneWidget);

    await t.binding.handlePopRoute();
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Loading'), findsOneWidget);

    deletion.complete();
    await t.pumpAndSettle();
    expect(find.text('Loading'), findsNothing);
    expect(find.text('Account data removed.'), findsOneWidget);
  });

  testWidgets('sends an error report', (t) async {
    await open(t);
    await t.tapAndSettle(find.text('Send Error Report to Developer'));
    await t.enterText(find.byType(TextField), 'It broke');
    await t.tapAndSettle(find.text('Send'));
    expect(find.text('Error report sent successfully.'), findsOneWidget);
  });
}
