import 'package:blue_notify/models/profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final carol = Profile(did: '1', handle: 'Carol.example', displayName: 'Caz');

  test('matches on handle or display name, ignoring case', () {
    expect(carol.matches('carol'), isTrue);
    expect(carol.matches('caz'), isTrue);
    expect(carol.matches('dave'), isFalse);
  });

  test('treats an empty display name as not set', () {
    final unnamed = Profile(did: '1', handle: 'Dave.example', displayName: '');
    expect(unnamed.displayName, isNull);
    expect(unnamed.sortKey, 'dave.example');
    expect(carol.sortKey, 'caz');
  });
}
