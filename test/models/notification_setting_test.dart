import 'dart:convert';

import 'package:blue_notify/models/notification_setting.dart';
import 'package:blue_notify/models/post_type.dart';
import 'package:flutter_test/flutter_test.dart';

NotificationSetting parse(String json) =>
    NotificationSetting.fromJson(jsonDecode(json) as Map<String, dynamic>);

void main() {
  // Exactly what version 1.2.5 saved. Changing this format would lose the
  // settings of everyone who updates the app.
  const savedByOldVersion =
      '{"followDid":"did:carol","accountDid":"did:alice","cachedHandle":"carol.bsky.social","cachedName":"Carol","postTypes":["post","replyToFriend"],"wordBlockList":["spoiler"],"wordAllowList":null}';

  test('reads and writes the saved format unchanged', () {
    final setting = parse(savedByOldVersion);
    expect(setting.key, (accountDid: 'did:alice', followDid: 'did:carol'));
    expect(setting.postTypes, {PostType.post, PostType.replyToFriend});
    expect(setting.wordBlockList, ['spoiler']);
    expect(setting.wordAllowList, isEmpty);
    expect(jsonEncode(setting), savedByOldVersion);
  });

  test('uses defaults for missing values and skips unknown post types', () {
    final minimal = parse('{"followDid":"a","accountDid":"b"}');
    expect(minimal.postTypes, {PostType.post});
    expect(minimal.cachedHandle, '');

    final newer =
        parse('{"followDid":"a","accountDid":"b","postTypes":["quote"]}');
    expect(newer.postTypes, isEmpty);
  });

  test('uses the names the backend expects', () {
    final setting = NotificationSetting(
      followDid: 'did:carol',
      accountDid: 'did:alice',
      cachedHandle: 'carol.bsky.social',
      postTypes: PostType.values.toSet(),
      wordAllowList: const ['news'],
    );
    expect(setting.toApiJson(), {
      'user_account_did': 'did:alice',
      'following_did': 'did:carol',
      'post_type': ['Post', 'Repost', 'ReplyToFriend', 'Reply'],
      'word_block_list': null,
      'word_allow_list': ['news'],
    });
  });

  test('shows the handle if there is no display name', () {
    NotificationSetting named(String? name) => NotificationSetting(
          followDid: 'a',
          accountDid: 'b',
          cachedHandle: 'carol.bsky.social',
          cachedName: name,
        );
    expect(named('Carol').displayName, 'Carol');
    expect(named('').displayName, 'carol.bsky.social');
    expect(named(null).displayName, 'carol.bsky.social');
  });
}
