import 'package:blue_notify/models/post_type.dart';
import 'package:blue_notify/models/profile.dart';
import 'package:flutter/foundation.dart';

/// Identifies a [NotificationSetting] by the account that follows and the user
/// being followed.
typedef NotificationSettingKey = ({String accountDid, String followDid});

/// Which posts from one followed user should trigger a notification.
///
/// Instances are immutable. Change them through `Settings`, which saves the
/// result and sends it to the backend.
@immutable
class NotificationSetting {
  NotificationSetting({
    required this.followDid,
    required this.accountDid,
    required this.cachedHandle,
    this.cachedName,
    Set<PostType> postTypes = defaultPostTypes,
    List<String> wordAllowList = const [],
    List<String> wordBlockList = const [],
  })  : postTypes = Set.unmodifiable(postTypes),
        wordAllowList = List.unmodifiable(wordAllowList),
        wordBlockList = List.unmodifiable(wordBlockList);

  /// Reads a setting saved by [toJson], on the device or in a backup file.
  factory NotificationSetting.fromJson(Map<String, dynamic> json) {
    return NotificationSetting(
      followDid: json['followDid'] as String,
      accountDid: json['accountDid'] as String,
      cachedHandle: json['cachedHandle'] as String? ?? '',
      cachedName: json['cachedName'] as String?,
      postTypes: _postTypesFromJson(json['postTypes']),
      wordAllowList: _wordsFromJson(json['wordAllowList']),
      wordBlockList: _wordsFromJson(json['wordBlockList']),
    );
  }

  /// The post types enabled when a user is first added.
  static const defaultPostTypes = {PostType.post};

  /// DID of the user whose posts trigger notifications.
  final String followDid;

  /// DID of the connected account that follows them.
  final String accountDid;

  /// The followed user's handle when last seen.
  final String cachedHandle;

  /// The followed user's display name when last seen.
  final String? cachedName;

  /// The kinds of post to notify about.
  final Set<PostType> postTypes;

  /// If not empty, only posts containing one of these words notify.
  final List<String> wordAllowList;

  /// Posts containing any of these words never notify.
  final List<String> wordBlockList;

  NotificationSettingKey get key =>
      (accountDid: accountDid, followDid: followDid);

  /// The best available name to show for the followed user.
  String get displayName {
    final name = cachedName;
    return name == null || name.isEmpty ? cachedHandle : name;
  }

  NotificationSetting copyWith({
    Set<PostType>? postTypes,
    List<String>? wordAllowList,
    List<String>? wordBlockList,
  }) {
    return NotificationSetting(
      followDid: followDid,
      accountDid: accountDid,
      cachedHandle: cachedHandle,
      cachedName: cachedName,
      postTypes: postTypes ?? this.postTypes,
      wordAllowList: wordAllowList ?? this.wordAllowList,
      wordBlockList: wordBlockList ?? this.wordBlockList,
    );
  }

  /// Whether the saved names match those in [profile].
  bool hasNamesOf(Profile profile) =>
      cachedHandle == profile.handle && cachedName == profile.displayName;

  /// Returns a copy with the names from the user's current [profile].
  NotificationSetting withNamesOf(Profile profile) => NotificationSetting(
        followDid: followDid,
        accountDid: accountDid,
        cachedHandle: profile.handle,
        cachedName: profile.displayName,
        postTypes: postTypes,
        wordAllowList: wordAllowList,
        wordBlockList: wordBlockList,
      );

  /// The format used for local storage and backup files.
  Map<String, dynamic> toJson() => {
        'followDid': followDid,
        'accountDid': accountDid,
        'cachedHandle': cachedHandle,
        'cachedName': cachedName,
        'postTypes': [for (final type in postTypes) type.name],
        'wordBlockList': _nullIfEmpty(wordBlockList),
        'wordAllowList': _nullIfEmpty(wordAllowList),
      };

  /// The format expected by the BlueNotify backend.
  Map<String, dynamic> toApiJson() => {
        'user_account_did': accountDid,
        'following_did': followDid,
        'post_type': [for (final type in postTypes) type.apiName],
        'word_block_list': _nullIfEmpty(wordBlockList),
        'word_allow_list': _nullIfEmpty(wordAllowList),
      };

  /// Unknown names are skipped, so a backup from a newer version still loads.
  static Set<PostType> _postTypesFromJson(Object? json) {
    if (json is! List) return defaultPostTypes;
    final byName = PostType.values.asNameMap();
    return {
      for (final name in json)
        if (byName[name] case final type?) type,
    };
  }

  static List<String> _wordsFromJson(Object? json) =>
      (json as List<dynamic>?)?.cast<String>() ?? const [];

  /// "No filter" is stored as null rather than an empty list.
  static List<String>? _nullIfEmpty(List<String> words) =>
      words.isEmpty ? null : words;
}
