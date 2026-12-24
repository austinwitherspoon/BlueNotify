import 'package:bluesky/bluesky.dart' as bsky;

/// The public profile of a Bluesky user.
class Profile {
  Profile({required this.did, required this.handle, String? displayName})
      : displayName =
            (displayName == null || displayName.isEmpty) ? null : displayName;

  factory Profile.fromActorProfile(bsky.ActorProfile actor) => Profile(
        did: actor.did,
        handle: actor.handle,
        displayName: actor.displayName,
      );

  factory Profile.fromActor(bsky.Actor actor) => Profile(
        did: actor.did,
        handle: actor.handle,
        displayName: actor.displayName,
      );

  factory Profile.fromActorBasic(bsky.ActorBasic actor) => Profile(
        did: actor.did,
        handle: actor.handle,
        displayName: actor.displayName,
      );

  /// Permanent decentralized identifier; unlike [handle], it never changes.
  final String did;

  /// The user's current handle, e.g. `alice.bsky.social`.
  final String handle;

  /// The name the user chose to show, or null if they have not set one.
  final String? displayName;

  // Cached because the follow picker sorts and filters thousands of profiles.
  late final String _lowerCaseHandle = handle.toLowerCase();
  late final String? _lowerCaseDisplayName = displayName?.toLowerCase();

  /// Key for sorting profiles alphabetically by the name shown to the user.
  String get sortKey => _lowerCaseDisplayName ?? _lowerCaseHandle;

  /// Whether the handle or display name contains [lowerCaseQuery].
  bool matches(String lowerCaseQuery) =>
      _lowerCaseHandle.contains(lowerCaseQuery) ||
      (_lowerCaseDisplayName?.contains(lowerCaseQuery) ?? false);

  @override
  String toString() =>
      'Profile(did: $did, handle: $handle, displayName: $displayName)';
}
