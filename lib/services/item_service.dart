import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';

class ItemService {
  final SupabaseClient _client = Supabase.instance.client;

  String get _userId => _client.auth.currentUser!.id;

  Future<List<Item>> getItems(
    String householdId, {
    String? boxId,
    String? cabinetId,
    bool looseOnly = false,
  }) async {
    var query = _client
        .from('items')
        .select()
        .eq('household_id', householdId);

    if (boxId != null) {
      query = query.eq('box_id', boxId);
    }
    if (cabinetId != null) {
      query = query.eq('cabinet_id', cabinetId);
    }
    if (looseOnly) {
      query = query.isFilter('box_id', null).isFilter('cabinet_id', null);
    }

    final data = await query.order('title');
    return (data as List).map((e) => Item.fromJson(e)).toList();
  }

  Future<Item> getItem(String id) async {
    final data =
        await _client.from('items').select().eq('id', id).single();
    return Item.fromJson(data);
  }

  Future<Item> createItem(
    String householdId,
    String title, {
    String? boxId,
    String? cabinetId,
    String? description,
    String? category,
    List<String>? tags,
    int? quantity,
    String? color,
    DateTime? purchaseDate,
    double? purchasePrice,
    String? purchaseCurrency,
    DateTime? warrantyUntil,
    String? notes,
    String? externalBarcode,
  }) async {
    final insert = <String, dynamic>{
      'household_id': householdId,
      'title': title,
      'created_by': _userId,
    };
    if (boxId != null) insert['box_id'] = boxId;
    if (cabinetId != null) insert['cabinet_id'] = cabinetId;
    if (description != null) insert['description'] = description;
    if (category != null) insert['category'] = category;
    if (tags != null) insert['tags'] = tags;
    if (quantity != null) insert['quantity'] = quantity;
    if (color != null) insert['color'] = color;
    if (purchaseDate != null) {
      insert['purchase_date'] = purchaseDate.toIso8601String();
    }
    if (purchasePrice != null) insert['purchase_price'] = purchasePrice;
    if (purchaseCurrency != null) {
      insert['purchase_currency'] = purchaseCurrency;
    }
    if (warrantyUntil != null) {
      insert['warranty_until'] = warrantyUntil.toIso8601String();
    }
    if (notes != null) insert['notes'] = notes;
    if (externalBarcode != null) insert['external_barcode'] = externalBarcode;

    final data = await _client
        .from('items')
        .insert(insert)
        .select()
        .single();
    return Item.fromJson(data);
  }

  Future<Item> updateItem(String id, Map<String, dynamic> fields) async {
    final data = await _client
        .from('items')
        .update(fields)
        .eq('id', id)
        .select()
        .single();
    return Item.fromJson(data);
  }

  Future<void> deleteItem(String id) async {
    await _client.from('items').delete().eq('id', id);
  }

  Future<void> deleteItemsByBox(String boxId) async {
    await _client.from('items').delete().eq('box_id', boxId);
  }

  Future<void> deleteItemsByCabinet(String cabinetId) async {
    await _client.from('items').delete().eq('cabinet_id', cabinetId);
  }

  Future<void> unassignItemsFromBox(String boxId) async {
    await _client.from('items').update({'box_id': null}).eq('box_id', boxId);
  }

  Future<void> unassignItemsFromCabinet(String cabinetId) async {
    await _client.from('items').update({'cabinet_id': null}).eq('cabinet_id', cabinetId);
  }

  /// Finds an item by its external barcode within a household.
  Future<Item?> findByExternalBarcode(
    String householdId,
    String barcode,
  ) async {
    final data = await _client
        .from('items')
        .select()
        .eq('household_id', householdId)
        .eq('external_barcode', barcode)
        .limit(1);
    final list = data as List;
    if (list.isEmpty) return null;
    return Item.fromJson(list.first);
  }

  /// Finds all items sharing the same external barcode within a household.
  Future<List<Item>> findAllByExternalBarcode(
    String householdId,
    String barcode,
  ) async {
    final data = await _client
        .from('items')
        .select()
        .eq('household_id', householdId)
        .eq('external_barcode', barcode)
        .order('title');
    return (data as List).map((e) => Item.fromJson(e)).toList();
  }

  /// Searches items by title, description, and tags using ilike matching.
  Future<List<Item>> searchItems(String householdId, String query) async {
    final pattern = '%$query%';
    final data = await _client
        .from('items')
        .select()
        .eq('household_id', householdId)
        .or('title.ilike.$pattern,description.ilike.$pattern,tags.cs.{$query}');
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

  /// Uploads photo bytes to Supabase Storage and returns the storage path.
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

  /// Returns a public URL for a photo stored in Supabase Storage.
  String getPhotoUrl(String storagePath) {
    return _client.storage.from('item-photos').getPublicUrl(storagePath);
  }
}
