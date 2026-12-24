import 'package:flutter/material.dart';

/// Shows a user's display name with their handle underneath.
class UsernameDisplay extends StatelessWidget {
  const UsernameDisplay({
    super.key,
    required this.displayName,
    required this.handle,
    this.owner,
  });

  final String displayName;
  final String handle;

  /// The connected account this belongs to, or null to leave that out.
  final String? owner;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(displayName, textAlign: TextAlign.center),
        Text(
          handle,
          style: const TextStyle(fontSize: 12),
          textAlign: TextAlign.center,
        ),
        if (owner != null)
          Text(
            'Account: $owner',
            style: const TextStyle(
              fontSize: 12,
              color: Color.fromRGBO(127, 127, 127, 0.6),
            ),
            textAlign: TextAlign.center,
          ),
      ],
    );
  }
}
