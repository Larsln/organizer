import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/item.dart';
import '../models/item_location.dart';

class ItemLocationService {
  final SupabaseClient _client = Supabase.instance.client;

  static const _locationSelect = '''
    *,
    item_location_cabinet(cabinet_id, cabinets(title, container_number)),
    item_location_box(box_id, boxes(title, container_number))
  ''';

  Future<List<ItemLocation>> getLocations(String itemId) async {
    final data = await _client
        .from('item_locations')
        .select(_locationSelect)
        .eq('item_id', itemId)
        .order('created_at');
    return (data as List).map((e) => ItemLocation.fromJson(e)).toList();
  }

  Future<ItemLocation> addLocation({
    required String itemId,
    String? cabinetId,
    String? boxId,
    required int quantity,
  }) async {
    // 1. Insert location
    final data = await _client
        .from('item_locations')
        .insert({
          'item_id': itemId,
          'quantity': quantity,
        })
        .select()
        .single();
    final locationId = data['id'] as String;

    // 2. Insert placement
    if (cabinetId != null) {
      await _client.from('item_location_cabinet').insert({
        'location_id': locationId,
        'cabinet_id': cabinetId,
      });
    } else if (boxId != null) {
      await _client.from('item_location_box').insert({
        'location_id': locationId,
        'box_id': boxId,
      });
    }

    // 3. Re-fetch with joins
    final result = await _client
        .from('item_locations')
        .select(_locationSelect)
        .eq('id', locationId)
        .single();
    return ItemLocation.fromJson(result);
  }

  Future<void> updateQuantity(String locationId, int quantity) async {
    await _client
        .from('item_locations')
        .update({'quantity': quantity})
        .eq('id', locationId);
  }

  Future<void> deleteLocation(String locationId) async {
    await _client.from('item_locations').delete().eq('id', locationId);
  }

  Future<void> deleteAllForItem(String itemId) async {
    await _client.from('item_locations').delete().eq('item_id', itemId);
  }

  /// Returns items distributed to a cabinet via item_locations,
  /// with [Item.locationQuantity] set to the per-location quantity.
  Future<List<Item>> getDistributedItemsAtCabinet(String cabinetId) async {
    final data = await _client
        .from('item_location_cabinet')
        .select('item_locations!inner(quantity, items!inner(*))')
        .eq('cabinet_id', cabinetId);
    return (data as List).map((e) {
      final loc = e['item_locations'] as Map<String, dynamic>;
      final item = Item.fromJson(loc['items'] as Map<String, dynamic>);
      return item.copyWith(locationQuantity: (loc['quantity'] as num).toInt());
    }).toList();
  }

  /// Returns items distributed to a box via item_locations,
  /// with [Item.locationQuantity] set to the per-location quantity.
  Future<List<Item>> getDistributedItemsAtBox(String boxId) async {
    final data = await _client
        .from('item_location_box')
        .select('item_locations!inner(quantity, items!inner(*))')
        .eq('box_id', boxId);
    return (data as List).map((e) {
      final loc = e['item_locations'] as Map<String, dynamic>;
      final item = Item.fromJson(loc['items'] as Map<String, dynamic>);
      return item.copyWith(locationQuantity: (loc['quantity'] as num).toInt());
    }).toList();
  }

  /// Returns items distributed to "loose" (no container) via item_locations,
  /// with [Item.locationQuantity] set to the per-location quantity.
  Future<List<Item>> getDistributedLooseItems() async {
    final data = await _client
        .from('item_locations')
        .select(
            '*, item_location_cabinet(location_id), item_location_box(location_id), items!inner(*)');
    return (data as List)
        .where((loc) {
          final ilcRaw = loc['item_location_cabinet'];
          final ilbRaw = loc['item_location_box'];
          // PostgREST returns Map for 1:1 (PK on location_id) or List for 1:N
          final hasIlc = ilcRaw is Map
              ? ilcRaw.isNotEmpty
              : (ilcRaw is List && ilcRaw.isNotEmpty);
          final hasIlb = ilbRaw is Map
              ? ilbRaw.isNotEmpty
              : (ilbRaw is List && ilbRaw.isNotEmpty);
          return !hasIlc && !hasIlb;
        })
        .map((e) {
          final item = Item.fromJson(e['items'] as Map<String, dynamic>);
          return item.copyWith(
              locationQuantity: (e['quantity'] as num).toInt());
        })
        .toList();
  }

  /// Reduces quantity at a specific location by [amount].
  /// Deletes the location entry if quantity reaches 0.
  /// Returns true if any locations remain for the item.
  Future<bool> reduceAtLocation(String locationId, int amount) async {
    final data = await _client
        .from('item_locations')
        .select('item_id, quantity')
        .eq('id', locationId)
        .single();
    final itemId = data['item_id'] as String;
    final current = (data['quantity'] as num).toInt();
    final newQty = current - amount;
    if (newQty <= 0) {
      await deleteLocation(locationId);
    } else {
      await updateQuantity(locationId, newQty);
    }
    final remaining = await _client
        .from('item_locations')
        .select('id')
        .eq('item_id', itemId)
        .limit(1);
    return (remaining as List).isNotEmpty;
  }

  /// Like [reduceAtLocation], but an emptied place is kept with a stock of
  /// zero, so the item stays where it belongs. Databases that do not allow
  /// a stock of zero yet (before migration 023) get the old behaviour.
  Future<bool> reduceKeepingPlace(String locationId, int amount) async {
    final data = await _client
        .from('item_locations')
        .select('item_id, quantity')
        .eq('id', locationId)
        .single();
    final itemId = data['item_id'] as String;
    final newQty = (data['quantity'] as num).toInt() - amount;
    if (newQty > 0) {
      await updateQuantity(locationId, newQty);
      return true;
    }
    try {
      await updateQuantity(locationId, 0);
      return true;
    } on PostgrestException {
      await deleteLocation(locationId);
    }
    final remaining = await _client
        .from('item_locations')
        .select('id')
        .eq('item_id', itemId)
        .limit(1);
    return (remaining as List).isNotEmpty;
  }

  /// Adds [delta] to the primary (first) location of an item.
  Future<void> adjustPrimaryQuantity(String itemId, int delta) async {
    final locations = await getLocations(itemId);
    if (locations.isEmpty) return;
    final primary = locations.first;
    final newQty = primary.quantity + delta;
    if (newQty <= 0) {
      await deleteLocation(primary.id);
    } else {
      await updateQuantity(primary.id, newQty);
    }
  }

  /// Moves [quantity] of [item] to a new location.
  Future<void> movePartial(
    Item item,
    int quantity, {
    String? toCabinetId,
    String? toBoxId,

    /// The place the pieces are taken from; the item's main place if null.
    ({String? cabinetId, String? boxId})? from,
  }) async {
    final fromCabinetId = from != null ? from.cabinetId : item.cabinetId;
    final fromBoxId = from != null ? from.boxId : item.boxId;
    final locations = await getLocations(item.id);

    if (locations.isEmpty) {
      // First split: create entries for old + new location
      final remainder = item.quantity - quantity;
      if (remainder > 0) {
        await addLocation(
          itemId: item.id,
          cabinetId: fromCabinetId,
          boxId: fromBoxId,
          quantity: remainder,
        );
      }
      await addLocation(
        itemId: item.id,
        cabinetId: toCabinetId,
        boxId: toBoxId,
        quantity: quantity,
      );
    } else {
      // Already split: find source and adjust
      final source = locations
          .where((l) => l.matchesLocation(
                cabinetId: fromCabinetId,
                boxId: fromBoxId,
              ))
          .firstOrNull;

      if (source != null) {
        final newSourceQty = source.quantity - quantity;
        if (newSourceQty <= 0) {
          await deleteLocation(source.id);
        } else {
          await updateQuantity(source.id, newSourceQty);
        }
      }

      // Find or create destination
      final dest = locations
          .where((l) => l.matchesLocation(
                cabinetId: toCabinetId,
                boxId: toBoxId,
              ))
          .firstOrNull;

      if (dest != null) {
        await updateQuantity(dest.id, dest.quantity + quantity);
      } else {
        await addLocation(
          itemId: item.id,
          cabinetId: toCabinetId,
          boxId: toBoxId,
          quantity: quantity,
        );
      }
    }
  }
}
