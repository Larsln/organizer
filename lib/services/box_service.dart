import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';

class BoxService {
  final SupabaseClient _client = Supabase.instance.client;

  String get _userId => _client.auth.currentUser!.id;

  static const _boxSelect =
      '*, box_in_cabinet(cabinet_id), box_in_box!box_in_box_box_id_fkey(parent_box_id), box_categories(categories(name))';

  Future<List<ItemBox>> getBoxes(
    String householdId, {
    String? cabinetId,
    String? parentBoxId,
    bool looseOnly = false,
  }) async {
    if (cabinetId != null) {
      return _getBoxesByCabinet(householdId, cabinetId);
    }
    if (parentBoxId != null) {
      return _getChildBoxes(householdId, parentBoxId);
    }
    if (looseOnly) {
      return _getLooseBoxes(householdId);
    }

    final data = await _client
        .from('boxes')
        .select(_boxSelect)
        .eq('household_id', householdId)
        .order('title');
    return (data as List).map((e) => ItemBox.fromJson(e)).toList();
  }

  Future<List<ItemBox>> _getBoxesByCabinet(
      String householdId, String cabinetId) async {
    final bicData = await _client
        .from('box_in_cabinet')
        .select('box_id')
        .eq('cabinet_id', cabinetId);
    final boxIds =
        (bicData as List).map((e) => e['box_id'] as String).toList();
    if (boxIds.isEmpty) return [];
    final data = await _client
        .from('boxes')
        .select(_boxSelect)
        .eq('household_id', householdId)
        .inFilter('id', boxIds)
        .order('title');
    return (data as List).map((e) => ItemBox.fromJson(e)).toList();
  }

  Future<List<ItemBox>> _getChildBoxes(
      String householdId, String parentBoxId) async {
    final bibData = await _client
        .from('box_in_box')
        .select('box_id')
        .eq('parent_box_id', parentBoxId);
    final boxIds =
        (bibData as List).map((e) => e['box_id'] as String).toList();
    if (boxIds.isEmpty) return [];
    final data = await _client
        .from('boxes')
        .select(_boxSelect)
        .eq('household_id', householdId)
        .inFilter('id', boxIds)
        .order('title');
    return (data as List).map((e) => ItemBox.fromJson(e)).toList();
  }

  Future<List<ItemBox>> _getLooseBoxes(String householdId) async {
    // Loose = no row in box_in_cabinet AND no row in box_in_box
    final allBoxes = await _client
        .from('boxes')
        .select(_boxSelect)
        .eq('household_id', householdId)
        .order('title');
    return (allBoxes as List)
        .map((e) => ItemBox.fromJson(e))
        .where((b) => b.cabinetId == null && b.parentBoxId == null)
        .toList();
  }

  Future<ItemBox> getBox(String id) async {
    final data =
        await _client.from('boxes').select(_boxSelect).eq('id', id).single();
    return ItemBox.fromJson(data);
  }

  Future<List<ItemBox>> getChildBoxes(String boxId) async {
    final bibData = await _client
        .from('box_in_box')
        .select('box_id')
        .eq('parent_box_id', boxId);
    final childIds =
        (bibData as List).map((e) => e['box_id'] as String).toList();
    if (childIds.isEmpty) return [];
    final data = await _client
        .from('boxes')
        .select(_boxSelect)
        .inFilter('id', childIds)
        .order('title');
    return (data as List).map((e) => ItemBox.fromJson(e)).toList();
  }

  Future<ItemBox> createBox(
    String householdId,
    String title, {
    String? cabinetId,
    String? parentBoxId,
    List<String> categoryNames = const [],
    String description = '',
    String color = '',
  }) async {
    // 1. Insert box
    final data = await _client
        .from('boxes')
        .insert({
          'household_id': householdId,
          'title': title,
          'description': description,
          'color': color,
          'created_by': _userId,
        })
        .select()
        .single();
    final boxId = data['id'] as String;

    // 2. Set placement
    if (cabinetId != null) {
      await _client.from('box_in_cabinet').insert({
        'box_id': boxId,
        'cabinet_id': cabinetId,
      });
    } else if (parentBoxId != null) {
      await _client.from('box_in_box').insert({
        'box_id': boxId,
        'parent_box_id': parentBoxId,
      });
    }

    // 3. Categories
    if (categoryNames.isNotEmpty) {
      final cats = await _client
          .from('categories')
          .select('id')
          .eq('household_id', householdId)
          .inFilter('name', categoryNames);
      if ((cats as List).isNotEmpty) {
        await _client.from('box_categories').insert(
          cats.map((c) => {'box_id': boxId, 'category_id': c['id']}).toList(),
        );
      }
    }

    return getBox(boxId);
  }

  Future<ItemBox> updateBox(
    String id, {
    String? title,
    String? cabinetId,
    String? parentBoxId,
    bool clearPlacement = false,
    List<String>? categoryNames,
    String? description,
    String? color,
  }) async {
    // 1. Update box table fields
    final updates = <String, dynamic>{};
    if (title != null) updates['title'] = title;
    if (description != null) updates['description'] = description;
    if (color != null) updates['color'] = color;
    if (updates.isNotEmpty) {
      await _client.from('boxes').update(updates).eq('id', id);
    }

    // 2. Update placement
    if (cabinetId != null || parentBoxId != null || clearPlacement) {
      // Remove old placement
      await _client.from('box_in_cabinet').delete().eq('box_id', id);
      await _client.from('box_in_box').delete().eq('box_id', id);
      // Set new placement
      if (cabinetId != null) {
        await _client.from('box_in_cabinet').insert({
          'box_id': id,
          'cabinet_id': cabinetId,
        });
      } else if (parentBoxId != null) {
        await _client.from('box_in_box').insert({
          'box_id': id,
          'parent_box_id': parentBoxId,
        });
      }
    }

    // 3. Update categories
    if (categoryNames != null) {
      final box = await _client
          .from('boxes')
          .select('household_id')
          .eq('id', id)
          .single();
      final householdId = box['household_id'] as String;

      await _client.from('box_categories').delete().eq('box_id', id);
      if (categoryNames.isNotEmpty) {
        final cats = await _client
            .from('categories')
            .select('id')
            .eq('household_id', householdId)
            .inFilter('name', categoryNames);
        if ((cats as List).isNotEmpty) {
          await _client.from('box_categories').insert(
            cats
                .map((c) => {'box_id': id, 'category_id': c['id']})
                .toList(),
          );
        }
      }
    }

    return getBox(id);
  }

  Future<void> deleteBox(String id) async {
    await _client.from('boxes').delete().eq('id', id);
  }

  Future<void> deleteBoxesByCabinet(String cabinetId) async {
    final data = await _client
        .from('box_in_cabinet')
        .select('box_id')
        .eq('cabinet_id', cabinetId);
    final boxIds =
        (data as List).map((e) => e['box_id'] as String).toList();
    if (boxIds.isNotEmpty) {
      await _client.from('boxes').delete().inFilter('id', boxIds);
    }
  }

  Future<void> deleteChildBoxes(String parentBoxId) async {
    final data = await _client
        .from('box_in_box')
        .select('box_id')
        .eq('parent_box_id', parentBoxId);
    final boxIds =
        (data as List).map((e) => e['box_id'] as String).toList();
    if (boxIds.isNotEmpty) {
      await _client.from('boxes').delete().inFilter('id', boxIds);
    }
  }

  Future<void> unassignBoxesFromCabinet(String cabinetId) async {
    await _client.from('box_in_cabinet').delete().eq('cabinet_id', cabinetId);
  }

  Future<void> unassignChildBoxes(String parentBoxId) async {
    await _client.from('box_in_box').delete().eq('parent_box_id', parentBoxId);
  }
}
