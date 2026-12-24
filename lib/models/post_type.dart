/// The kinds of post a user can be notified about.
///
/// Each value's [name] is saved on the device and in backup files, so renaming
/// one would lose existing users' settings.
enum PostType {
  post(label: 'Post', apiName: 'Post'),
  repost(label: 'Repost', apiName: 'Repost'),
  replyToFriend(
    label: 'Reply to somebody you follow',
    apiName: 'ReplyToFriend',
  ),
  reply(label: 'Reply to anybody', apiName: 'Reply');

  const PostType({required this.label, required this.apiName});

  /// The name shown to the user.
  final String label;

  /// The name the BlueNotify backend uses.
  final String apiName;
}
