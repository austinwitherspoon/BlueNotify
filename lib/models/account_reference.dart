import 'package:flutter/foundation.dart';

/// A Bluesky account the user has connected to the app.
///
/// No credentials are stored: the account is only used to look up public
/// information, such as who it follows.
@immutable
class AccountReference {
  const AccountReference({required this.login, required this.did});

  factory AccountReference.fromJson(Map<String, dynamic> json) {
    return AccountReference(
      login: json['login'] as String,
      did: json['did'] as String? ?? '',
    );
  }

  /// The account's handle, e.g. `alice.bsky.social`.
  final String login;

  /// The account's permanent decentralized identifier, e.g. `did:plc:abc123`.
  final String did;

  Map<String, dynamic> toJson() => {'login': login, 'did': did};
}
