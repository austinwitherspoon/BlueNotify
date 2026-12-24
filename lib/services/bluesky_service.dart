import 'package:blue_notify/models/profile.dart';
import 'package:bluesky/bluesky.dart' as bsky;

/// Reads public information from Bluesky. No login is needed.
class BlueskyService {
  BlueskyService({bsky.Bluesky? client})
      : _client =
            client ?? bsky.Bluesky.anonymous(service: 'public.api.bsky.app');

  /// The most results the API returns in one page.
  static const _pageSize = 100;

  final bsky.Bluesky _client;

  /// Looks up a profile by handle or DID. Throws if there is no such user.
  Future<Profile> getProfile(String actor) async {
    final response = await _client.actor.getProfile(actor: actor);
    return Profile.fromActorProfile(response.data);
  }

  /// Returns how many users [actor] follows.
  Future<int> getFollowingCount(String actor) async {
    final response = await _client.actor.getProfile(actor: actor);
    return response.data.followsCount;
  }

  /// Returns everyone [actor] follows, fetching as many pages as needed.
  Future<List<Profile>> getFollowing(String actor) async {
    final following = <Profile>[];
    String? cursor;
    do {
      final response = await _client.graph
          .getFollows(actor: actor, cursor: cursor, limit: _pageSize);
      if (response.data.follows.isEmpty) break;
      following.addAll(response.data.follows.map(Profile.fromActor));
      cursor = response.data.cursor;
    } while (cursor != null);
    return following;
  }

  /// Searches all of Bluesky for up to 10 users matching a partial [query].
  Future<List<Profile>> searchUsers(String query) async {
    if (query.isEmpty) return const [];
    final response =
        await _client.actor.searchActorsTypeahead(term: query, limit: 10);
    return response.data.actors.map(Profile.fromActorBasic).toList();
  }
}
