import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
import 'out_status.dart';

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
    OutStatus.instance.invalidate();
    // 1. Insert removal record
    final data = await _client
        .from('item_removals')
        .insert({
          'item_id': itemId,
          'household_id': householdId,
          'quantity_removed': quantity,
          'removal_type': type.name,
          'reason': reason ?? '',
          'removed_by': _userId,
        })
        .select()
        .single();
    final removalId = data['id'] as String;

    // 2. Insert source location
    if (fromCabinetId != null) {
      await _client.from('removal_source_cabinet').insert({
        'removal_id': removalId,
        'cabinet_id': fromCabinetId,
      });
    } else if (fromBoxId != null) {
      await _client.from('removal_source_box').insert({
        'removal_id': removalId,
        'box_id': fromBoxId,
      });
    }

    return ItemRemoval.fromJson(data);
  }

  /// Records a return of [quantity] items against a removal.
  /// Creates a new row in item_returns.
  Future<void> returnItem(String removalId, int quantity) async {
    OutStatus.instance.invalidate();
    await _client.from('item_returns').insert({
      'removal_id': removalId,
      'quantity_returned': quantity,
      'returned_by': _userId,
    });
  }

  /// Returns active (not yet fully returned) removals from the view.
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

  /// Returns the total quantity currently out for a given item.
  Future<int> getQuantityOut(String itemId) async {
    final data = await _client
        .from('active_removals')
        .select('quantity_out')
        .eq('item_id', itemId);
    return (data as List)
        .fold<int>(0, (sum, e) => sum + ((e['quantity_out'] as num).toInt()));
  }

  /// Returns the total quantity currently out from a specific location.
  Future<int> getQuantityOutAtLocation(
    String itemId, {
    String? cabinetId,
    String? boxId,
  }) async {
    var query = _client
        .from('active_removals')
        .select('quantity_out')
        .eq('item_id', itemId);
    if (boxId != null) {
      query = query.eq('from_box_id', boxId);
    } else if (cabinetId != null) {
      query =
          query.eq('from_cabinet_id', cabinetId).isFilter('from_box_id', null);
    }
    final data = await query;
    return (data as List)
        .fold<int>(0, (sum, e) => sum + ((e['quantity_out'] as num).toInt()));
  }

  /// What is out of [itemId] right now and can be put back. Things that
  /// left for good (given away, used up) are not part of this.
  Future<List<ItemRemoval>> getActiveRemovalsForItem(String itemId) async {
    final data = await _client
        .from('active_removals')
        .select()
        .eq('item_id', itemId)
        .order('removed_at', ascending: false);
    return (data as List).map((e) => ItemRemoval.fromJson(e)).toList();
  }

  Future<List<ItemRemoval>> getRemovalsByItem(String itemId) async {
    final data = await _client
        .from('item_removals')
        .select()
        .eq('item_id', itemId)
        .order('removed_at', ascending: false);
    return (data as List).map((e) => ItemRemoval.fromJson(e)).toList();
  }

  /// Returns all active (unreturned) removals for a given item.
  Future<void> returnAllActiveForItem(String itemId) async {
    final data = await _client
        .from('active_removals')
        .select('id, quantity_out')
        .eq('item_id', itemId);
    for (final row in (data as List)) {
      final qOut = (row['quantity_out'] as num).toInt();
      if (qOut > 0) {
        await returnItem(row['id'] as String, qOut);
      }
    }
  }
}
