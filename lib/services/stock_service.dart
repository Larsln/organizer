import '../models/item.dart';
import '../models/item_location.dart';
import '../models/item_removal.dart';
import 'item_location_service.dart';
import 'item_service.dart';
import 'removal_service.dart';

/// Changes to an item's stock that involve more than one table.
class StockService {
  final _removals = RemovalService();
  final _locations = ItemLocationService();
  final _items = ItemService();

  /// Books [quantity] pieces of [item] as gone for good: records why, then
  /// lowers the stock at [location] (or at the item's main place).
  Future<void> takeForGood({
    required Item item,
    required String householdId,
    required int quantity,
    required RemovalReason reason,
    String note = '',
    ItemLocation? location,
  }) async {
    await _removals.permanentRemove(
      item.id,
      householdId,
      quantity,
      fromBoxId: location != null ? location.boxId : item.boxId,
      fromCabinetId: location != null ? location.cabinetId : item.cabinetId,
      reason: reason.encode(note),
    );
    if (location != null) {
      final stillThere =
          await _locations.reduceKeepingPlace(location.id, quantity);
      if (!stillThere) await _items.deleteItem(item.id);
    } else if (item.quantity - quantity <= 0) {
      await _items.deleteItem(item.id);
    } else {
      await _locations.adjustPrimaryQuantity(item.id, -quantity);
    }
  }

  /// Pieces that were taken out and will not come back: closes the open
  /// removals for [quantity] pieces and books them as gone.
  Future<void> writeOff({
    required Item item,
    required String householdId,
    required List<ItemRemoval> removals,
    required int quantity,
    required RemovalReason reason,
    String note = '',
  }) async {
    final locations = await _locations.getLocations(item.id);
    var remaining = quantity;
    final oldestFirst = [...removals]
      ..sort((a, b) => a.removedAt.compareTo(b.removedAt));
    for (final removal in oldestFirst) {
      if (remaining <= 0) break;
      final amount =
          remaining < removal.quantityOut ? remaining : removal.quantityOut;
      if (amount <= 0) continue;
      await _removals.returnItem(removal.id, amount);
      await takeForGood(
        item: item,
        householdId: householdId,
        quantity: amount,
        reason: reason,
        note: note,
        location: locations
            .where((l) => l.matchesLocation(
                  cabinetId: removal.fromCabinetId,
                  boxId: removal.fromBoxId,
                ))
            .firstOrNull,
      );
      remaining -= amount;
    }
  }

  /// Puts [quantity] pieces back where they were taken from, oldest first.
  Future<void> putBack(List<ItemRemoval> removals, int quantity) async {
    var remaining = quantity;
    final oldestFirst = [...removals]
      ..sort((a, b) => a.removedAt.compareTo(b.removedAt));
    for (final removal in oldestFirst) {
      if (remaining <= 0) break;
      final amount =
          remaining < removal.quantityOut ? remaining : removal.quantityOut;
      if (amount <= 0) continue;
      await _removals.returnItem(removal.id, amount);
      remaining -= amount;
    }
  }
}
