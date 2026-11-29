import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/item_field.dart';

/// Free properties of items: the fields a household defined and the values
/// items carry for them.
class FieldService {
  final SupabaseClient _client = Supabase.instance.client;

  Future<List<FieldDefinition>> getDefinitions(String householdId) async {
    final data = await _client
        .from('field_definitions')
        .select()
        .eq('household_id', householdId)
        .order('name');
    return (data as List).map((e) => FieldDefinition.fromJson(e)).toList();
  }

  Future<FieldDefinition> createDefinition({
    required String householdId,
    required String name,
    required FieldKind kind,
    String unit = '',
    String? role,
  }) async {
    final data = await _client
        .from('field_definitions')
        .insert({
          'household_id': householdId,
          'name': name.trim(),
          'kind': kind.name,
          'unit': unit.trim(),
          'role': role,
        })
        .select()
        .single();
    return FieldDefinition.fromJson(data);
  }

  Future<List<ItemFieldValue>> getValues(String itemId) async {
    final data = await _client
        .from('item_field_values')
        .select('*, field_definitions(*)')
        .eq('item_id', itemId);
    final values = (data as List).map((e) => ItemFieldValue.fromJson(e)).toList()
      ..sort((a, b) => a.field.name.compareTo(b.field.name));
    return values;
  }

  /// Stores [columns] (from [ItemFieldValue.columnsFor]) as the item's value.
  Future<void> setValue(
    String itemId,
    String fieldId,
    Map<String, dynamic> columns,
  ) async {
    await _client.from('item_field_values').upsert({
      'item_id': itemId,
      'field_id': fieldId,
      ...columns,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<void> deleteValue(String itemId, String fieldId) async {
    await _client
        .from('item_field_values')
        .delete()
        .eq('item_id', itemId)
        .eq('field_id', fieldId);
  }

  /// Asks for [fieldId] on every item of the named categories.
  Future<void> linkToCategories(
    String householdId,
    String fieldId,
    List<String> categoryNames,
  ) async {
    if (categoryNames.isEmpty) return;
    final categories = await _client
        .from('categories')
        .select('id')
        .eq('household_id', householdId)
        .inFilter('name', categoryNames);
    if ((categories as List).isEmpty) return;
    await _client.from('category_fields').upsert([
      for (final c in categories)
        {'category_id': c['id'], 'field_id': fieldId},
    ]);
  }

  /// Fields the item's categories ask for.
  Future<List<FieldDefinition>> getCategoryFields(String itemId) async {
    final links = await _client
        .from('item_categories')
        .select('category_id')
        .eq('item_id', itemId);
    final categoryIds =
        (links as List).map((e) => e['category_id'] as String).toList();
    if (categoryIds.isEmpty) return const [];
    final data = await _client
        .from('category_fields')
        .select('field_definitions(*)')
        .inFilter('category_id', categoryIds);
    final byId = <String, FieldDefinition>{};
    for (final row in data as List) {
      final field = FieldDefinition.fromJson(
          row['field_definitions'] as Map<String, dynamic>);
      byId[field.id] = field;
    }
    return byId.values.toList()..sort((a, b) => a.name.compareTo(b.name));
  }

  /// Items whose expiry date lies before today + [withinDays], soonest first.
  Future<List<ExpiringItem>> getExpiring(
    String householdId, {
    int withinDays = 30,
  }) async {
    final limit = DateTime.now().add(Duration(days: withinDays));
    final day = '${limit.year.toString().padLeft(4, '0')}-'
        '${limit.month.toString().padLeft(2, '0')}-'
        '${limit.day.toString().padLeft(2, '0')}';
    final data = await _client
        .from('item_field_values')
        .select(
            'value_date, items!inner(id, title), field_definitions!inner(role, household_id)')
        .eq('field_definitions.role', FieldDefinition.roleExpiry)
        .eq('field_definitions.household_id', householdId)
        .lte('value_date', day)
        .order('value_date');
    return [
      for (final row in data as List)
        ExpiringItem(
          itemId: row['items']['id'] as String,
          title: row['items']['title'] as String,
          date: DateTime.parse(row['value_date'] as String),
        ),
    ];
  }
}
