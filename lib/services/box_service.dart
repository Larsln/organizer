import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';

class BoxService {
  final SupabaseClient _client = Supabase.instance.client;

  String get _userId => _client.auth.currentUser!.id;

  Future<List<ItemBox>> getBoxes(
    String householdId, {
    String? cabinetId,
    String? parentBoxId,
  }) async {
    var query = _client
        .from('boxes')
        .select()
        .eq('household_id', householdId);

    if (cabinetId != null) {
      query = query.eq('cabinet_id', cabinetId);
    }
    if (parentBoxId != null) {
      query = query.eq('parent_box_id', parentBoxId);
    }

    final data = await query.order('title');
    return (data as List).map((e) => ItemBox.fromJson(e)).toList();
  }

  Future<ItemBox> getBox(String id) async {
    final data =
        await _client.from('boxes').select().eq('id', id).single();
    return ItemBox.fromJson(data);
  }

  Future<ItemBox> createBox(
    String householdId,
    String title, {
    String? cabinetId,
    String? parentBoxId,
    List<String>? categories,
    String? description,
    String? color,
  }) async {
    final data = await _client
        .from('boxes')
        .insert({
          'household_id': householdId,
          'title': title,
          'cabinet_id': cabinetId,
          'parent_box_id': parentBoxId,
          'categories': categories ?? [],
          'description': description,
          'color': color,
          'created_by': _userId,
        })
        .select()
        .single();
    return ItemBox.fromJson(data);
  }

  Future<ItemBox> updateBox(
    String id, {
    String? title,
    String? cabinetId,
    String? parentBoxId,
    List<String>? categories,
    String? description,
    String? color,
  }) async {
    final updates = <String, dynamic>{};
    if (title != null) updates['title'] = title;
    if (cabinetId != null) updates['cabinet_id'] = cabinetId;
    if (parentBoxId != null) updates['parent_box_id'] = parentBoxId;
    if (categories != null) updates['categories'] = categories;
    if (description != null) updates['description'] = description;
    if (color != null) updates['color'] = color;

    final data = await _client
        .from('boxes')
        .update(updates)
        .eq('id', id)
        .select()
        .single();
    return ItemBox.fromJson(data);
  }

  Future<void> deleteBox(String id) async {
    await _client.from('boxes').delete().eq('id', id);
  }

  Future<void> deleteBoxesByCabinet(String cabinetId) async {
    await _client.from('boxes').delete().eq('cabinet_id', cabinetId);
  }

  Future<void> deleteChildBoxes(String parentBoxId) async {
    await _client.from('boxes').delete().eq('parent_box_id', parentBoxId);
  }

  Future<void> unassignBoxesFromCabinet(String cabinetId) async {
    await _client.from('boxes').update({'cabinet_id': null}).eq('cabinet_id', cabinetId);
  }

  Future<void> unassignChildBoxes(String parentBoxId) async {
    await _client.from('boxes').update({'parent_box_id': null}).eq('parent_box_id', parentBoxId);
  }

  Future<List<ItemBox>> getChildBoxes(String boxId) async {
    final data = await _client
        .from('boxes')
        .select()
        .eq('parent_box_id', boxId)
        .order('title');
    return (data as List).map((e) => ItemBox.fromJson(e)).toList();
  }
}
