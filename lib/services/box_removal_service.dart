import 'out_status.dart';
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
    OutStatus.instance.invalidate();
    // 1. Insert removal record
    final data = await _client
        .from('box_removals')
        .insert({
          'box_id': boxId,
          'household_id': householdId,
          'reason': reason ?? '',
          'removed_by': _userId,
        })
        .select()
        .single();
    final removalId = data['id'] as String;

    // 2. Insert source
    if (fromCabinetId != null) {
      await _client.from('box_removal_source_cabinet').insert({
        'removal_id': removalId,
        'cabinet_id': fromCabinetId,
      });
    } else if (fromParentBoxId != null) {
      await _client.from('box_removal_source_box').insert({
        'removal_id': removalId,
        'parent_box_id': fromParentBoxId,
      });
    }

    return BoxRemoval.fromJson(data);
  }

  /// Marks a box removal as returned by inserting into box_returns.
  Future<void> returnBox(String removalId) async {
    OutStatus.instance.invalidate();
    await _client.from('box_returns').insert({
      'removal_id': removalId,
      'returned_by': _userId,
    });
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
