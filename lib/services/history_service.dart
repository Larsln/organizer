import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/item_history.dart';

/// Reads what happened to an item: taken out, put back, gone for good.
class HistoryService {
  final SupabaseClient _client = Supabase.instance.client;

  Future<List<ItemHistoryEntry>> getHistory(String itemId) async {
    final data = await _client
        .from('item_removals')
        .select(
            'removal_type, quantity_removed, reason, removed_at, item_returns(quantity_returned, returned_at)')
        .eq('item_id', itemId);
    return ItemHistoryEntry.fromRows(
        (data as List).cast<Map<String, dynamic>>());
  }
}
