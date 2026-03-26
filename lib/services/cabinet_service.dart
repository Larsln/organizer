import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';

class CabinetService {
  final SupabaseClient _client = Supabase.instance.client;

  String get _userId => _client.auth.currentUser!.id;

  static const _cabinetSelect = '*, cabinet_categories(categories(name))';

  Future<List<Cabinet>> getCabinets(String householdId) async {
    final data = await _client
        .from('cabinets')
        .select(_cabinetSelect)
        .eq('household_id', householdId)
        .order('container_number');
    return (data as List).map((e) => Cabinet.fromJson(e)).toList();
  }

  Future<Cabinet> getCabinet(String id) async {
    final data = await _client
        .from('cabinets')
        .select(_cabinetSelect)
        .eq('id', id)
        .single();
    return Cabinet.fromJson(data);
  }

  Future<Cabinet> createCabinet(
    String householdId,
    String title, {
    List<String> categoryNames = const [],
    String description = '',
    String location = '',
  }) async {
    // 1. Insert cabinet
    final data = await _client
        .from('cabinets')
        .insert({
          'household_id': householdId,
          'title': title,
          'description': description,
          'location': location,
          'created_by': _userId,
        })
        .select()
        .single();
    final cabinetId = data['id'] as String;

    // 2. Categories
    if (categoryNames.isNotEmpty) {
      final cats = await _client
          .from('categories')
          .select('id')
          .eq('household_id', householdId)
          .inFilter('name', categoryNames);
      if ((cats as List).isNotEmpty) {
        await _client.from('cabinet_categories').insert(
          cats
              .map((c) =>
                  {'cabinet_id': cabinetId, 'category_id': c['id']})
              .toList(),
        );
      }
    }

    return getCabinet(cabinetId);
  }

  Future<Cabinet> updateCabinet(
    String id, {
    String? title,
    List<String>? categoryNames,
    String? description,
    String? location,
  }) async {
    // 1. Update cabinet table fields
    final updates = <String, dynamic>{};
    if (title != null) updates['title'] = title;
    if (description != null) updates['description'] = description;
    if (location != null) updates['location'] = location;
    if (updates.isNotEmpty) {
      await _client.from('cabinets').update(updates).eq('id', id);
    }

    // 2. Update categories
    if (categoryNames != null) {
      final cab = await _client
          .from('cabinets')
          .select('household_id')
          .eq('id', id)
          .single();
      final householdId = cab['household_id'] as String;

      await _client.from('cabinet_categories').delete().eq('cabinet_id', id);
      if (categoryNames.isNotEmpty) {
        final cats = await _client
            .from('categories')
            .select('id')
            .eq('household_id', householdId)
            .inFilter('name', categoryNames);
        if ((cats as List).isNotEmpty) {
          await _client.from('cabinet_categories').insert(
            cats
                .map((c) =>
                    {'cabinet_id': id, 'category_id': c['id']})
                .toList(),
          );
        }
      }
    }

    return getCabinet(id);
  }

  Future<void> deleteCabinet(String id) async {
    await _client.from('cabinets').delete().eq('id', id);
  }
}
