import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';

enum RemovalType {
  temporary,
  permanent;
}

class RemovalService {
  final SupabaseClient _client = Supabase.instance.client;

  String get _userId => _client.auth.currentUser!.id;

  Future<ItemRemoval> temporaryRemove(
    String itemId,
    String householdId,
    int quantity, {
    String? fromBoxId,
    String? fromCabinetId,
    String? reason,
  }) async {
    return _createRemoval(
      itemId: itemId,
      householdId: householdId,
      quantity: quantity,
      type: RemovalType.temporary,
      fromBoxId: fromBoxId,
      fromCabinetId: fromCabinetId,
      reason: reason,
    );
  }

  Future<ItemRemoval> permanentRemove(
    String itemId,
    String householdId,
    int quantity, {
    String? fromBoxId,
    String? fromCabinetId,
    String? reason,
  }) async {
    return _createRemoval(
      itemId: itemId,
      householdId: householdId,
      quantity: quantity,
      type: RemovalType.permanent,
      fromBoxId: fromBoxId,
      fromCabinetId: fromCabinetId,
      reason: reason,
    );
  }

  Future<ItemRemoval> _createRemoval({
    required String itemId,
    required String householdId,
    required int quantity,
    required RemovalType type,
    String? fromBoxId,
    String? fromCabinetId,
    String? reason,
  }) async {
    final data = await _client
        .from('item_removals')
        .insert({
          'item_id': itemId,
          'household_id': householdId,
          'quantity_removed': quantity,
          'removal_type': type.name,
          'from_box_id': fromBoxId,
          'from_cabinet_id': fromCabinetId,
          'reason': reason,
          'removed_by': _userId,
        })
        .select()
        .single();
    return ItemRemoval.fromJson(data);
  }

  /// Records a partial or full return against an existing removal.
  /// [quantityRemoved] is the original removal quantity — only sets
  /// [returned_at] when the return is complete, so partial returns remain
  /// visible in the active_removals view.
  Future<ItemRemoval> returnItem(
    String removalId,
    int quantityReturned,
    int quantityRemoved,
  ) async {
    final isFullyReturned = quantityReturned >= quantityRemoved;
    final updates = <String, dynamic>{
      'quantity_returned': quantityReturned,
      'returned_by': _userId,
      if (isFullyReturned)
        'returned_at': DateTime.now().toUtc().toIso8601String(),
    };
    final data = await _client
        .from('item_removals')
        .update(updates)
        .eq('id', removalId)
        .select()
        .single();
    return ItemRemoval.fromJson(data);
  }

  /// Returns active (not yet returned) removals from the active_removals view.
  Future<List<ItemRemoval>> getActiveRemovals(String householdId) async {
    final data = await _client
        .from('active_removals')
        .select()
        .eq('household_id', householdId)
        .order('removed_at', ascending: false);
    return (data as List).map((e) => ItemRemoval.fromJson(e)).toList();
  }

  Future<List<ItemRemoval>> getRemovalHistory(String householdId) async {
    final data = await _client
        .from('item_removals')
        .select()
        .eq('household_id', householdId)
        .order('removed_at', ascending: false);
    return (data as List).map((e) => ItemRemoval.fromJson(e)).toList();
  }

  /// Returns the total quantity currently out (not returned) for a given item.
  Future<int> getQuantityOut(String itemId) async {
    final data = await _client
        .from('active_removals')
        .select('quantity_out')
        .eq('item_id', itemId);
    return (data as List).fold<int>(0, (sum, e) => sum + (e['quantity_out'] as int));
  }

  Future<List<ItemRemoval>> getRemovalsByItem(String itemId) async {
    final data = await _client
        .from('item_removals')
        .select()
        .eq('item_id', itemId)
        .order('removed_at', ascending: false);
    return (data as List).map((e) => ItemRemoval.fromJson(e)).toList();
  }

  /// Marks all active (unreturned) removals for a given item as fully returned.
  Future<void> returnAllActiveForItem(String itemId) async {
    final data = await _client
        .from('active_removals')
        .select('id, quantity_removed, quantity_out')
        .eq('item_id', itemId);
    for (final row in (data as List)) {
      final qRemoved = row['quantity_removed'] as int;
      // returning all remaining → fully returned
      await returnItem(row['id'] as String, qRemoved, qRemoved);
    }
  }
}
