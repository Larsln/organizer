import 'package:supabase_flutter/supabase_flutter.dart';

/// The default categories seeded for every entity type when a household
/// has no categories yet. Exposed so providers and widgets can reference them.
const kDefaultCategories = [
  'Auto', 'Bad', 'Bücher', 'Büro', 'Dekoration', 'Dokumente',
  'Elektronik', 'Garten', 'Haushalt', 'Kleidung', 'Küche',
  'Medizin', 'Sport', 'Spielzeug', 'Werkzeug',
];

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

  Future<List<LabelEntry>> getCategories(String householdId) async {
    final data = await _client
        .from('categories')
        .select()
        .eq('household_id', householdId)
        .order('name');
    return (data as List).map((e) => LabelEntry.fromMap(e)).toList();
  }

  Future<LabelEntry> createCategory(String householdId, String name) async {
    final data = await _client
        .from('categories')
        .insert({
          'household_id': householdId,
          'name': name.trim(),
          'entity_type': 'shared',
        })
        .select()
        .single();
    return LabelEntry.fromMap(data);
  }

  Future<void> deleteCategory(String id) async {
    await _client.rpc('delete_category_cascade_by_id', params: {'p_id': id});
  }

  Future<void> deleteCategoryByName(String householdId, String name) async {
    await _client.rpc('delete_category_cascade_by_name', params: {
      'p_household_id': householdId,
      'p_name': name,
    });
  }

  /// Seeds [defaults] into the categories table for [householdId]
  /// if no categories exist yet. Safe to call repeatedly – does nothing
  /// when entries already exist.
  Future<void> seedDefaultsIfEmpty(
      String householdId, List<String> defaults) async {
    final existing = await getCategories(householdId);
    if (existing.isNotEmpty) return;
    await _client.from('categories').upsert(
      defaults
          .map((name) => {
                'household_id': householdId,
                'name': name,
                'entity_type': 'shared',
              })
          .toList(),
      onConflict: 'household_id,name',
    );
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
