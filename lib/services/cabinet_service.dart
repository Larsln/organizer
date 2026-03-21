import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';

class CabinetService {
  final SupabaseClient _client = Supabase.instance.client;

  String get _userId => _client.auth.currentUser!.id;

  Future<List<Cabinet>> getCabinets(String householdId) async {
    final data = await _client
        .from('cabinets')
        .select()
        .eq('household_id', householdId)
        .order('container_number');
    return (data as List).map((e) => Cabinet.fromJson(e)).toList();
  }

  Future<Cabinet> getCabinet(String id) async {
    final data =
        await _client.from('cabinets').select().eq('id', id).single();
    return Cabinet.fromJson(data);
  }

  Future<Cabinet> createCabinet(
    String householdId,
    String title, {
    List<String>? categories,
    String? description,
    String? location,
  }) async {
    final data = await _client
        .from('cabinets')
        .insert({
          'household_id': householdId,
          'title': title,
          'categories': categories ?? [],
          'description': description,
          'location': location,
          'created_by': _userId,
        })
        .select()
        .single();
    return Cabinet.fromJson(data);
  }

  Future<Cabinet> updateCabinet(
    String id, {
    String? title,
    List<String>? categories,
    String? description,
    String? location,
  }) async {
    final updates = <String, dynamic>{};
    if (title != null) updates['title'] = title;
    if (categories != null) updates['categories'] = categories;
    if (description != null) updates['description'] = description;
    if (location != null) updates['location'] = location;

    final data = await _client
        .from('cabinets')
        .update(updates)
        .eq('id', id)
        .select()
        .single();
    return Cabinet.fromJson(data);
  }

  Future<void> deleteCabinet(String id) async {
    await _client.from('cabinets').delete().eq('id', id);
  }
}
