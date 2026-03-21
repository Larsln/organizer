import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';

class BoxRemovalService {
  final SupabaseClient _client = Supabase.instance.client;

  String get _userId => _client.auth.currentUser!.id;

  Future<BoxRemoval> removeBox(
    String boxId,
    String householdId, {
    String? fromCabinetId,
    String? fromParentBoxId,
    String? reason,
  }) async {
    final data = await _client
        .from('box_removals')
        .insert({
          'box_id': boxId,
          'household_id': householdId,
          'from_cabinet_id': fromCabinetId,
          'from_parent_box_id': fromParentBoxId,
          'reason': reason,
          'removed_by': _userId,
        })
        .select()
        .single();
    return BoxRemoval.fromJson(data);
  }

  Future<BoxRemoval> returnBox(String removalId) async {
    final data = await _client
        .from('box_removals')
        .update({
          'returned_at': DateTime.now().toUtc().toIso8601String(),
          'returned_by': _userId,
        })
        .eq('id', removalId)
        .select()
        .single();
    return BoxRemoval.fromJson(data);
  }

  Future<List<BoxRemoval>> getActiveBoxRemovals(String householdId) async {
    final data = await _client
        .from('active_box_removals')
        .select()
        .eq('household_id', householdId)
        .order('removed_at', ascending: false);
    return (data as List).map((e) => BoxRemoval.fromJson(e)).toList();
  }

  Future<BoxRemoval?> getActiveRemovalForBox(String boxId) async {
    final data = await _client
        .from('active_box_removals')
        .select()
        .eq('box_id', boxId)
        .maybeSingle();
    if (data == null) return null;
    return BoxRemoval.fromJson(data);
  }

  Future<bool> isBoxRemoved(String boxId) async {
    final removal = await getActiveRemovalForBox(boxId);
    return removal != null;
  }
}
