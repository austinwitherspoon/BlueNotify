import 'dart:async';

import 'package:blue_notify/models/profile.dart';
import 'package:blue_notify/services/bluesky_service.dart';
import 'package:blue_notify/services/logs.dart';
import 'package:flutter/foundation.dart';

/// Loads, searches and selects the users to be notified about.
///
/// Searches the people [accountDid] follows. When nobody there matches, or
/// they can't be loaded, all of Bluesky is searched instead.
class FollowPickerController extends ChangeNotifier {
  FollowPickerController({
    required BlueskyService bluesky,
    required this.accountDid,
    required bool Function(Profile profile) isAlreadyAdded,
    required void Function(List<Profile> following) onLoaded,
  })  : _bluesky = bluesky,
        _isAlreadyAdded = isAlreadyAdded,
        _onLoaded = onLoaded;

  /// Accounts following more users than this are not loaded, as Bluesky only
  /// returns 100 at a time.
  static const maxFollowing = 10000;

  /// How long typing must pause before searching all of Bluesky.
  @visibleForTesting
  static const searchDelay = Duration(milliseconds: 250);

  /// The connected account whose follows are listed.
  final String accountDid;

  final BlueskyService _bluesky;
  final bool Function(Profile profile) _isAlreadyAdded;

  /// Called with everyone the account follows, including those already added.
  final void Function(List<Profile> following) _onLoaded;

  final _selected = <String, Profile>{};
  List<Profile> _following = const [];
  List<Profile> _matches = const [];
  List<Profile> _searchResults = const [];
  String _query = '';
  bool _isLoading = false;
  bool _isSearching = false;
  bool _tooManyFollowing = false;
  bool _failedToLoad = false;
  bool _isDisposed = false;
  Timer? _searchTimer;

  /// Changes with every search, so that late responses can be recognized.
  int _latestSearch = 0;

  bool get isLoading => _isLoading;

  /// Whether the account follows more than [maxFollowing] users.
  bool get tooManyFollowing => _tooManyFollowing;

  /// The users to list, given the current search.
  List<Profile> get results => _matches.isEmpty ? _searchResults : _matches;

  /// The users the user has ticked, in the order they were ticked.
  List<Profile> get selected => _selected.values.toList();

  bool isSelected(Profile profile) => _selected.containsKey(profile.did);

  /// Explains what is being listed, or null if that is already clear.
  String? get message {
    if (_tooManyFollowing) {
      return 'You are following too many people to display them all. Searching all of bluesky..';
    }
    if (_failedToLoad) {
      return 'Could not load the people you follow. Searching all of bluesky..';
    }
    if (_query.isEmpty || _matches.isNotEmpty) return null;
    return _isSearching || _searchResults.isNotEmpty
        ? 'No users found, searching all of bluesky.'
        : 'No users found.';
  }

  /// Whether [message] describes a problem rather than a search result.
  bool get isMessageWarning => _tooManyFollowing || _failedToLoad;

  /// Loads the users the account follows, leaving out those already added.
  Future<void> loadFollowing() async {
    _isLoading = true;
    notifyListeners();
    try {
      if (await _bluesky.getFollowingCount(accountDid) > maxFollowing) {
        _tooManyFollowing = true;
      } else {
        final following = await _bluesky.getFollowing(accountDid);
        _onLoaded(following);
        _following = [
          for (final profile in following)
            if (!_isAlreadyAdded(profile)) profile,
        ]..sort((a, b) => a.sortKey.compareTo(b.sortKey));
      }
    } catch (e, stackTrace) {
      _failedToLoad = true;
      Logs.report('Could not load follows', e, stackTrace);
    }
    if (_isDisposed) return;
    _isLoading = false;
    _updateResults();
  }

  /// Lists only users matching [query].
  void search(String query) {
    _query = query.toLowerCase();
    _updateResults();
  }

  /// Ticks or unticks [profile].
  void setSelected(Profile profile, {required bool selected}) {
    if (selected) {
      _selected[profile.did] = profile;
    } else {
      _selected.remove(profile.did);
    }
    notifyListeners();
  }

  void _updateResults() {
    _matches = _query.isEmpty
        ? _following
        : _following.where((profile) => profile.matches(_query)).toList();
    _searchTimer?.cancel();
    _latestSearch++;
    // Results for the previous search don't apply to this one.
    _searchResults = const [];
    _isSearching = _query.isNotEmpty && _matches.isEmpty;
    if (_isSearching) _searchTimer = Timer(searchDelay, _searchBluesky);
    notifyListeners();
  }

  Future<void> _searchBluesky() async {
    final thisSearch = _latestSearch;
    var results = const <Profile>[];
    try {
      results = await _bluesky.searchUsers(_query);
    } catch (e, stackTrace) {
      Logs.error('Error searching for users: $e', stackTrace: stackTrace);
    }
    // Ignore a slow response to an earlier search.
    if (_isDisposed || thisSearch != _latestSearch) return;
    _searchResults = results;
    _isSearching = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _searchTimer?.cancel();
    super.dispose();
  }
}
