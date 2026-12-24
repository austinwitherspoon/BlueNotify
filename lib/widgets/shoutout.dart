import 'dart:async';

import 'package:blue_notify/services/url_opener.dart';
import 'package:flutter/material.dart';

/// A banner that links to good.store and thanks the app's supporter.
class ShoutOut extends StatelessWidget {
  /// The full message, for screens with enough room.
  const ShoutOut({super.key})
      : _text = "Special thanks to Hank Green for supporting this app's development. \n"
            'Support ethical businesses by shopping at good.store for coffee, tea, socks, soap, and more! '
            'All profits go to charity. \n'
            'Tap to check it out!';

  /// A one-sentence version.
  const ShoutOut.small({super.key})
      : _text =
            'Support ethical businesses by shopping at good.store. All profits go to charity.';

  final String _text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: () => unawaited(openUrl('https://good.store')),
      child: MediaQuery.withNoTextScaling(
        child: Container(
          color: colors.secondary,
          padding: const EdgeInsets.all(16),
          child: Text(
            _text,
            style: TextStyle(color: colors.onSecondary, fontSize: 11),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
