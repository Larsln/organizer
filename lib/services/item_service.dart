import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';

class ItemService {
  final SupabaseClient _client = Supabase.instance.client;

  String get _userId => _client.auth.currentUser!.id;

  /// PostgREST select string that includes all related tables.
  static const _richSelect = '''
    *,
    item_locations(id, quantity, item_location_cabinet(cabinet_id), item_location_box(box_id)),
    item_categories(categories(name)),
    item_tags(tags(name)),
    item_purchase_details(purchase_date, purchase_price, purchase_currency),
    item_warranty(warranty_until)
  ''';

  Future<List<Item>> getItems(String householdId) async {
    final data = await _client
        .from('items')
        .select(_richSelect)
        .eq('household_id', householdId)
        .order('title');
    return (data as List).map((e) => Item.fromJson(e)).toList();
  }

  Future<Item> getItem(String id) async {
    final data = await _client
        .from('items')
        .select(_richSelect)
        .eq('id', id)
        .single();
    return Item.fromJson(data);
  }

  Future<Item> createItem(
    String householdId,
    String title, {
    String? boxId,
    String? cabinetId,
    String description = '',
    List<String> categoryNames = const [],
    List<String> tagNames = const [],
    int quantity = 1,
    String color = '',
    DateTime? purchaseDate,
    double? purchasePrice,
    String? purchaseCurrency,
    DateTime? warrantyUntil,
    String notes = '',
    String? externalBarcode,
  }) async {
    // 1. Insert item
    final data = await _client
        .from('items')
        .insert({
          'household_id': householdId,
          'title': title,
          'description': description,
          'color': color,
          'notes': notes,
          'external_barcode': externalBarcode ?? '',
          'created_by': _userId,
        })
        .select()
        .single();
    final itemId = data['id'] as String;

    // 2. Create initial location
    final locData = await _client
        .from('item_locations')
        .insert({
          'item_id': itemId,
          'quantity': quantity,
        })
        .select()
        .single();
    final locationId = locData['id'] as String;

    // 3. Set location placement
    if (cabinetId != null) {
      await _client.from('item_location_cabinet').insert({
        'location_id': locationId,
        'cabinet_id': cabinetId,
      });
    } else if (boxId != null) {
      await _client.from('item_location_box').insert({
        'location_id': locationId,
        'box_id': boxId,
      });
    }

    // 4. Categories (look up IDs by name)
    if (categoryNames.isNotEmpty) {
      final cats = await _client
          .from('categories')
          .select('id, name')
          .eq('household_id', householdId)
          .inFilter('name', categoryNames);
      if ((cats as List).isNotEmpty) {
        await _client.from('item_categories').insert(
          cats.map((c) => {'item_id': itemId, 'category_id': c['id']}).toList(),
        );
      }
    }

    // 5. Tags (look up IDs by name)
    if (tagNames.isNotEmpty) {
      final tags = await _client
          .from('tags')
          .select('id, name')
          .eq('household_id', householdId)
          .inFilter('name', tagNames);
      if ((tags as List).isNotEmpty) {
        await _client.from('item_tags').insert(
          tags.map((t) => {'item_id': itemId, 'tag_id': t['id']}).toList(),
        );
      }
    }

    // 6. Purchase details
    if (purchaseDate != null || purchasePrice != null) {
      await _client.from('item_purchase_details').insert({
        'item_id': itemId,
        'purchase_date':
            (purchaseDate ?? DateTime.now()).toIso8601String().split('T').first,
        'purchase_price': purchasePrice ?? 0,
        'purchase_currency': purchaseCurrency ?? 'EUR',
      });
    }

    // 7. Warranty
    if (warrantyUntil != null) {
      await _client.from('item_warranty').insert({
        'item_id': itemId,
        'warranty_until': warrantyUntil.toIso8601String().split('T').first,
      });
    }

    return getItem(itemId);
  }

  Future<Item> updateItem(String id, Map<String, dynamic> fields) async {
    // Separate items-table fields from related-table fields
    final itemFields = <String, dynamic>{};
    final categoryNames = fields.remove('categories') as List<String>?;
    final tagNames = fields.remove('tags') as List<String>?;
    final purchaseDate = fields.remove('purchase_date');
    final purchasePrice = fields.remove('purchase_price');
    final purchaseCurrency = fields.remove('purchase_currency');
    final warrantyUntil = fields.remove('warranty_until');

    // Only known items-table columns
    for (final key in [
      'title', 'description', 'color', 'notes', 'external_barcode',
    ]) {
      if (fields.containsKey(key)) itemFields[key] = fields[key];
    }

    if (itemFields.isNotEmpty) {
      await _client.from('items').update(itemFields).eq('id', id);
    }

    // Update categories
    if (categoryNames != null) {
      final item = await _client.from('items').select('household_id').eq('id', id).single();
      final householdId = item['household_id'] as String;

      await _client.from('item_categories').delete().eq('item_id', id);
      if (categoryNames.isNotEmpty) {
        final cats = await _client
            .from('categories')
            .select('id')
            .eq('household_id', householdId)
            .inFilter('name', categoryNames);
        if ((cats as List).isNotEmpty) {
          await _client.from('item_categories').insert(
            cats.map((c) => {'item_id': id, 'category_id': c['id']}).toList(),
          );
        }
      }
    }

    // Update tags
    if (tagNames != null) {
      final item = await _client.from('items').select('household_id').eq('id', id).single();
      final householdId = item['household_id'] as String;

      await _client.from('item_tags').delete().eq('item_id', id);
      if (tagNames.isNotEmpty) {
        final tags = await _client
            .from('tags')
            .select('id')
            .eq('household_id', householdId)
            .inFilter('name', tagNames);
        if ((tags as List).isNotEmpty) {
          await _client.from('item_tags').insert(
            tags.map((t) => {'item_id': id, 'tag_id': t['id']}).toList(),
          );
        }
      }
    }

    // Update purchase details
    if (purchaseDate != null || purchasePrice != null) {
      await _client.from('item_purchase_details').upsert({
        'item_id': id,
        'purchase_date': purchaseDate ?? DateTime.now().toIso8601String().split('T').first,
        'purchase_price': purchasePrice ?? 0,
        'purchase_currency': purchaseCurrency ?? 'EUR',
      });
    }

    // Update warranty
    if (warrantyUntil != null) {
      await _client.from('item_warranty').upsert({
        'item_id': id,
        'warranty_until': warrantyUntil,
      });
    }

    return getItem(id);
  }

  Future<void> deleteItem(String id) async {
    await _client.from('items').delete().eq('id', id);
  }

  Future<void> deleteItemsByBox(String boxId) async {
    final data = await _client
        .from('item_location_box')
        .select('item_locations(item_id)')
        .eq('box_id', boxId);
    final itemIds = (data as List)
        .map((e) => (e['item_locations'] as Map)['item_id'] as String)
        .toSet()
        .toList();
    if (itemIds.isNotEmpty) {
      await _client.from('items').delete().inFilter('id', itemIds);
    }
  }

  Future<void> deleteItemsByCabinet(String cabinetId) async {
    final data = await _client
        .from('item_location_cabinet')
        .select('item_locations(item_id)')
        .eq('cabinet_id', cabinetId);
    final itemIds = (data as List)
        .map((e) => (e['item_locations'] as Map)['item_id'] as String)
        .toSet()
        .toList();
    if (itemIds.isNotEmpty) {
      await _client.from('items').delete().inFilter('id', itemIds);
    }
  }

  Future<void> unassignItemsFromBox(String boxId) async {
    await _client.from('item_location_box').delete().eq('box_id', boxId);
  }

  Future<void> unassignItemsFromCabinet(String cabinetId) async {
    await _client.from('item_location_cabinet').delete().eq('cabinet_id', cabinetId);
  }

  Future<Item?> findByExternalBarcode(
    String householdId,
    String barcode,
  ) async {
    final data = await _client
        .from('items')
        .select(_richSelect)
        .eq('household_id', householdId)
        .eq('external_barcode', barcode)
        .limit(1);
    final list = data as List;
    if (list.isEmpty) return null;
    return Item.fromJson(list.first);
  }

  Future<List<Item>> findAllByExternalBarcode(
    String householdId,
    String barcode,
  ) async {
    final data = await _client
        .from('items')
        .select(_richSelect)
        .eq('household_id', householdId)
        .eq('external_barcode', barcode)
        .order('title');
    return (data as List).map((e) => Item.fromJson(e)).toList();
  }

  Future<List<Item>> searchItems(String householdId, String query) async {
    // The value is double-quoted so that commas, dots or parentheses typed by
    // the user stay part of the search text instead of being read as filter
    // syntax by PostgREST.
    final escaped = query.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
    final pattern = '"%$escaped%"';
    final data = await _client
        .from('items')
        .select(_richSelect)
        .eq('household_id', householdId)
        .or('title.ilike.$pattern,description.ilike.$pattern');
    return (data as List).map((e) => Item.fromJson(e)).toList();
  }

  // ── Item Photos ──────────────────────────────────────────────────────

  Future<List<ItemPhoto>> getItemPhotos(String itemId) async {
    final data = await _client
        .from('item_photos')
        .select()
        .eq('item_id', itemId)
        .order('sort_order');
    return (data as List).map((e) => ItemPhoto.fromJson(e)).toList();
  }

  Future<ItemPhoto> addItemPhoto(
    String itemId,
    String storagePath,
    String fileName,
  ) async {
    final data = await _client
        .from('item_photos')
        .insert({
          'item_id': itemId,
          'storage_path': storagePath,
          'file_name': fileName,
        })
        .select()
        .single();
    return ItemPhoto.fromJson(data);
  }

  Future<void> deleteItemPhoto(String photoId) async {
    await _client.from('item_photos').delete().eq('id', photoId);
  }

  Future<String> uploadPhoto({
    required String householdId,
    required String itemId,
    required String fileName,
    required Uint8List fileBytes,
  }) async {
    final path = '$householdId/$itemId/$fileName';
    await _client.storage.from('item-photos').uploadBinary(path, fileBytes);
    return path;
  }

  String getPhotoUrl(String storagePath) {
    return _client.storage.from('item-photos').getPublicUrl(storagePath);
  }

  /// The total stock of each of [itemIds], in one request.
  Future<Map<String, int>> getQuantities(List<String> itemIds) async {
    if (itemIds.isEmpty) return const {};
    // An item's stock is the sum of what lies at each of its places.
    final data = await _client
        .from('item_locations')
        .select('item_id, quantity')
        .inFilter('item_id', itemIds);
    final totals = <String, int>{};
    for (final row in data as List) {
      final id = row['item_id'] as String;
      totals[id] = (totals[id] ?? 0) + (row['quantity'] as num).toInt();
    }
    return totals;
  }
}
