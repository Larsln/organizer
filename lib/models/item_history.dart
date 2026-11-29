import 'item_removal.dart';

/// What happened to an item at one point in time.
enum HistoryKind {
  /// Pieces were taken out and are expected back.
  takenOut,

  /// Pieces came back.
  returned,

  /// Pieces left for good.
  gone,
}

class ItemHistoryEntry {
  final HistoryKind kind;
  final DateTime at;
  final int quantity;

  /// Why the pieces left, for [HistoryKind.gone].
  final RemovalReason? reason;
  final String note;

  const ItemHistoryEntry({
    required this.kind,
    required this.at,
    required this.quantity,
    this.reason,
    this.note = '',
  });

  /// Builds the history from `item_removals` rows with their `item_returns`
  /// embedded, newest first.
  static List<ItemHistoryEntry> fromRows(List<Map<String, dynamic>> rows) {
    final entries = <ItemHistoryEntry>[];
    for (final row in rows) {
      final permanent = row['removal_type'] == RemovalType.permanent.name;
      final parsed = RemovalReason.parse((row['reason'] as String?) ?? '');
      entries.add(ItemHistoryEntry(
        kind: permanent ? HistoryKind.gone : HistoryKind.takenOut,
        at: DateTime.parse(row['removed_at'] as String),
        quantity: (row['quantity_removed'] as num).toInt(),
        reason: permanent ? parsed.reason : null,
        note: parsed.note,
      ));
      final returns = row['item_returns'];
      if (returns is List) {
        for (final r in returns) {
          entries.add(ItemHistoryEntry(
            kind: HistoryKind.returned,
            at: DateTime.parse(r['returned_at'] as String),
            quantity: (r['quantity_returned'] as num).toInt(),
          ));
        }
      }
    }
    entries.sort((a, b) => b.at.compareTo(a.at));
    return entries;
  }
}
