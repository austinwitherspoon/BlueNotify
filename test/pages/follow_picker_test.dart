import 'dart:async';

import 'package:blue_notify/models/profile.dart';
import 'package:blue_notify/pages/notification_settings/follow_picker_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/pump_app.dart';

void main() {
  Profile person(String name) =>
      Profile(did: 'did:$name', handle: '$name.test', displayName: name);

  group('FollowPickerController', () {
    late FakeBlueskyService bluesky;
    late FollowPickerController controller;
    List<Profile>? loaded;

    setUp(() {
      bluesky = FakeBlueskyService()
        ..following = [person('Dave'), person('Carol'), person('Erin')];
      controller = FollowPickerController(
        bluesky: bluesky,
        accountDid: alice.did,
        isAlreadyAdded: (profile) => profile.did == 'did:Erin',
        onLoaded: (following) => loaded = following,
      );
      addTearDown(controller.dispose);
    });

    List<String?> names() =>
        [for (final profile in controller.results) profile.displayName];

    test('lists follows by name, without those already added', () async {
      await controller.loadFollowing();
      expect(names(), ['Carol', 'Dave']);
      expect(controller.message, isNull);
      expect(loaded, hasLength(3));
    });

    testWidgets('searches follows without using the network', (t) async {
      await controller.loadFollowing();
      controller.search('CAR');
      await t.pump(FollowPickerController.searchDelay);
      expect(names(), ['Carol']);
      expect(bluesky.searches, isEmpty);
    });

    testWidgets('searches Bluesky once typing pauses', (t) async {
      bluesky.onSearch = (_) async => [person('Zed')];
      await controller.loadFollowing();
      for (final query in ['z', 'ze', 'zed']) {
        controller.search(query);
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(controller.message, contains('searching all of bluesky'));
      await t.pump(FollowPickerController.searchDelay);
      expect(bluesky.searches, ['zed']);
      expect(names(), ['Zed']);
      expect(
        controller.message,
        'No users found, searching all of bluesky.',
      );

      controller.search('');
      expect(names(), ['Carol', 'Dave']);
    });

    testWidgets('does not keep showing results for an earlier search',
        (t) async {
      bluesky.onSearch = (query) => query == 'zed'
          ? Future.value([person('Zed')])
          : Future.error(Exception('offline'));
      await controller.loadFollowing();
      controller.search('zed');
      await t.pump(FollowPickerController.searchDelay);
      expect(names(), ['Zed']);

      controller.search('zedd');
      expect(names(), isEmpty);
      expect(controller.message, contains('searching all of bluesky'));
      await t.pump(FollowPickerController.searchDelay);
      expect(names(), isEmpty);
      expect(controller.message, 'No users found.');
    });

    testWidgets('ignores a slow response to an earlier search', (t) async {
      final slow = Completer<List<Profile>>();
      bluesky.onSearch =
          (query) => query == 'x' ? slow.future : Future.value([person('Y')]);
      await controller.loadFollowing();
      controller.search('x');
      await t.pump(FollowPickerController.searchDelay);
      controller.search('y');
      await t.pump(FollowPickerController.searchDelay);
      slow.complete([person('X')]);
      await t.pump();
      expect(names(), ['Y']);
    });

    testWidgets('ignores a late failure after searching for the same again',
        (t) async {
      final responses = [
        Completer<List<Profile>>(),
        Completer<List<Profile>>(),
      ];
      var searches = 0;
      bluesky.onSearch = (_) => responses[searches++].future;
      await controller.loadFollowing();
      controller.search('x');
      await t.pump(FollowPickerController.searchDelay);
      controller
        ..search('xy')
        ..search('x');
      await t.pump(FollowPickerController.searchDelay);
      responses[1].complete([person('X')]);
      await t.pump();
      expect(names(), ['X']);

      responses[0].completeError(Exception('offline'));
      await t.pump();
      expect(names(), ['X']);
    });

    test('remembers who is ticked across searches', () async {
      await controller.loadFollowing();
      controller
        ..setSelected(controller.results.last, selected: true)
        ..search('carol')
        ..setSelected(controller.results.single, selected: true)
        ..setSelected(person('Dave'), selected: false);
      expect(controller.selected.single.displayName, 'Carol');
    });

    test('does not load follows if there are too many', () async {
      bluesky.followingCount = FollowPickerController.maxFollowing + 1;
      await controller.loadFollowing();
      expect(controller.tooManyFollowing, isTrue);
      expect(controller.isMessageWarning, isTrue);
      expect(controller.results, isEmpty);
    });

    test('says so if follows cannot be loaded', () async {
      bluesky.error = Exception('offline');
      await controller.loadFollowing();
      expect(controller.isLoading, isFalse);
      expect(controller.message, contains('Could not load'));
    });
  });

  testWidgets('only builds the rows that are visible', (t) async {
    final services = await TestServices.create(accounts: [alice]);
    services.bluesky.following = [
      for (var i = 0; i < 5000; i++) person('Person ${'$i'.padLeft(4, '0')}'),
    ];
    await t.pumpApp(services, tab: 'Edit Notifications');
    await t.tapAndSettle(find.byType(FloatingActionButton));
    expect(find.text('Person 0000'), findsOneWidget);
    expect(
      find.byType(CheckboxListTile).evaluate().length,
      lessThan(30),
    );
  });

  testWidgets('warns when following too many people', (t) async {
    final services = await TestServices.create(accounts: [alice]);
    services.bluesky.followingCount = 1000000;
    await t.pumpApp(services, tab: 'Edit Notifications');
    await t.tapAndSettle(find.byType(FloatingActionButton));
    expect(find.textContaining('too many people'), findsOneWidget);
  });

  testWidgets('closing the dialog before loading finishes is safe', (t) async {
    final services = await TestServices.create(accounts: [alice]);
    final loading = Completer<void>();
    services.bluesky.loadingGate = loading.future;
    await t.pumpApp(services, tab: 'Edit Notifications');
    await t.tap(find.byType(FloatingActionButton));
    // The loading spinner never settles, so wait a fixed time instead.
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.tapAndSettle(find.text('Cancel'));
    loading.complete();
    // Fails the test if the closed dialog tries to update.
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });
}
