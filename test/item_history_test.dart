import 'package:flutter_test/flutter_test.dart';
import 'package:organizer/models/item_history.dart';
import 'package:organizer/models/item_removal.dart';

void main() {
  test('removals and their returns become one history, newest first', () {
    final history = ItemHistoryEntry.fromRows([
      {
        'removal_type': 'temporary',
        'quantity_removed': 2,
        'reason': 'fürs Büro',
        'removed_at': '2026-11-10T09:00:00Z',
        'item_returns': [
          {'quantity_returned': 1, 'returned_at': '2026-11-12T09:00:00Z'},
        ],
      },
      {
        'removal_type': 'permanent',
        'quantity_removed': 2,
        'reason': 'gifted:Anna',
        'removed_at': '2026-11-11T09:00:00Z',
        'item_returns': <dynamic>[],
      },
    ]);

    expect(history.map((e) => e.kind), [
      HistoryKind.returned,
      HistoryKind.gone,
      HistoryKind.takenOut,
    ]);
    expect(history[1].reason, RemovalReason.gifted);
    expect(history[1].note, 'Anna');
    expect(history[2].note, 'fürs Büro');
    expect(history[2].reason, isNull);
    expect(history.first.quantity, 1);
  });

  test('a removal without returns or reason is still listed', () {
    final history = ItemHistoryEntry.fromRows([
      {
        'removal_type': 'permanent',
        'quantity_removed': 1,
        'reason': null,
        'removed_at': '2026-11-11T09:00:00Z',
      },
    ]);
    expect(history.single.kind, HistoryKind.gone);
    expect(history.single.reason, isNull);
  });
}
