import 'package:supabase_flutter/supabase_flutter.dart';

/// A named label entry (category or tag) belonging to a household.
class LabelEntry {
  final String id;
  final String householdId;
  final String name;

  const LabelEntry({
    required this.id,
    required this.householdId,
    required this.name,
  });

  factory LabelEntry.fromMap(Map<String, dynamic> map) => LabelEntry(
        id: map['id'] as String,
        householdId: map['household_id'] as String,
        name: map['name'] as String,
      );
}

class CategoryTagService {
  final _client = Supabase.instance.client;

  // ── Categories ────────────────────────────────────────────────────────────

  Future<List<LabelEntry>> getCategories(
      String householdId, String entityType) async {
    final data = await _client
        .from('categories')
        .select()
        .eq('household_id', householdId)
        .eq('entity_type', entityType)
        .order('name');
    return (data as List).map((e) => LabelEntry.fromMap(e)).toList();
  }

  Future<LabelEntry> createCategory(
      String householdId, String name, String entityType) async {
    final data = await _client
        .from('categories')
        .insert({
          'household_id': householdId,
          'name': name.trim(),
          'entity_type': entityType,
        })
        .select()
        .single();
    return LabelEntry.fromMap(data);
  }

  Future<void> deleteCategory(String id) async {
    await _client.from('categories').delete().eq('id', id);
  }

  // ── Tags ──────────────────────────────────────────────────────────────────

  Future<List<LabelEntry>> getTags(String householdId) async {
    final data = await _client
        .from('tags')
        .select()
        .eq('household_id', householdId)
        .order('name');
    return (data as List).map((e) => LabelEntry.fromMap(e)).toList();
  }

  Future<LabelEntry> createTag(String householdId, String name) async {
    final data = await _client
        .from('tags')
        .insert({
          'household_id': householdId,
          'name': name.trim(),
        })
        .select()
        .single();
    return LabelEntry.fromMap(data);
  }

  Future<void> deleteTag(String id) async {
    await _client.from('tags').delete().eq('id', id);
  }
}
