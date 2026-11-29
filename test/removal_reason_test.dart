import 'package:flutter_test/flutter_test.dart';
import 'package:organizer/models/item_removal.dart';

void main() {
  test('a reason is stored as its key, with the note after a colon', () {
    expect(RemovalReason.consumed.encode(), 'consumed');
    expect(RemovalReason.gifted.encode('  Anna '), 'gifted:Anna');
  });

  test('a stored reason is read back with its note', () {
    final parsed = RemovalReason.parse('gifted:Anna: zum Geburtstag');
    expect(parsed.reason, RemovalReason.gifted);
    expect(parsed.note, 'Anna: zum Geburtstag');

    expect(RemovalReason.parse('lost').reason, RemovalReason.lost);
    expect(RemovalReason.parse('lost').note, '');
  });

  test('older free-text reasons stay readable as a note', () {
    final parsed = RemovalReason.parse('kaputt gegangen');
    expect(parsed.reason, isNull);
    expect(parsed.note, 'kaputt gegangen');
    expect(RemovalReason.parse('').note, '');
  });
}
