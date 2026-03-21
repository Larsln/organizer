import 'package:flutter/foundation.dart';
import '../models/models.dart';
import '../services/cabinet_service.dart';
import '../services/box_service.dart';
import '../services/item_service.dart';
import '../services/removal_service.dart' hide RemovalType;

class InventoryProvider extends ChangeNotifier {
  final CabinetService _cabinetService = CabinetService();
  final BoxService _boxService = BoxService();
  final ItemService _itemService = ItemService();
  final RemovalService _removalService = RemovalService();

  String? _currentHouseholdId;

  List<Cabinet> _cabinets = [];
  List<ItemBox> _boxes = [];
  List<Item> _items = [];
  List<ItemRemoval> _activeRemovals = [];
  List<ItemPhoto> _currentItemPhotos = [];

  bool _isLoading = false;
  String? _error;

  // Getters
  List<Cabinet> get cabinets => _cabinets;
  List<ItemBox> get boxes => _boxes;
  List<Item> get items => _items;
  List<ItemRemoval> get activeRemovals => _activeRemovals;
  List<ItemPhoto> get currentItemPhotos => _currentItemPhotos;
  bool get isLoading => _isLoading;
  String? get error => _error;
  String? get currentHouseholdId => _currentHouseholdId;
  int get cabinetCount => _cabinets.length;
  int get boxCount => _boxes.length;
  int get itemCount => _items.length;

  void setHouseholdId(String householdId) {
    _currentHouseholdId = householdId;
    notifyListeners();
  }

  Future<void> loadSummary(String householdId) async {
    _currentHouseholdId = householdId;
    _setLoading(true);
    try {
      _cabinets = await _cabinetService.getCabinets(householdId);
      _boxes = await _boxService.getBoxes(householdId);
      _items = await _itemService.getItems(householdId);
      _error = null;
    } catch (e) {
      _error = 'Failed to load inventory summary.';
    }
    _setLoading(false);
  }

  // ---------- Cabinets ----------

  Future<void> loadCabinets() async {
    if (_currentHouseholdId == null) return;
    _setLoading(true);
    try {
      _cabinets = await _cabinetService.getCabinets(_currentHouseholdId!);
      _error = null;
    } catch (e) {
      _error = 'Failed to load cabinets: $e';
    }
    _setLoading(false);
  }

  Future<Cabinet?> getCabinet(String id) async {
    try {
      return await _cabinetService.getCabinet(id);
    } catch (e) {
      _error = 'Failed to load cabinet: $e';
      notifyListeners();
      return null;
    }
  }

  Future<Cabinet?> createCabinet({
    required String title,
    String? description,
    String? location,
  }) async {
    if (_currentHouseholdId == null) return null;
    _setLoading(true);
    try {
      final cabinet = await _cabinetService.createCabinet(
        _currentHouseholdId!,
        title,
        description: description,
        location: location,
      );
      _cabinets.add(cabinet);
      _error = null;
      _setLoading(false);
      return cabinet;
    } catch (e) {
      _error = 'Failed to create cabinet: $e';
      _setLoading(false);
      return null;
    }
  }

  Future<Cabinet?> updateCabinet({
    required String id,
    String? title,
    String? description,
    String? location,
  }) async {
    _setLoading(true);
    try {
      final cabinet = await _cabinetService.updateCabinet(
        id,
        title: title,
        description: description,
        location: location,
      );
      final index = _cabinets.indexWhere((c) => c.id == id);
      if (index >= 0) _cabinets[index] = cabinet;
      _error = null;
      _setLoading(false);
      return cabinet;
    } catch (e) {
      _error = 'Failed to update cabinet: $e';
      _setLoading(false);
      return null;
    }
  }

  Future<bool> deleteCabinet(String id) async {
    _setLoading(true);
    try {
      await _cabinetService.deleteCabinet(id);
      _cabinets.removeWhere((c) => c.id == id);
      _error = null;
      _setLoading(false);
      return true;
    } catch (e) {
      _error = 'Failed to delete cabinet: $e';
      _setLoading(false);
      return false;
    }
  }

  // ---------- Boxes ----------

  Future<void> loadBoxes() async {
    if (_currentHouseholdId == null) return;
    _setLoading(true);
    try {
      _boxes = await _boxService.getBoxes(_currentHouseholdId!);
      _error = null;
    } catch (e) {
      _error = 'Failed to load boxes: $e';
    }
    _setLoading(false);
  }

  Future<List<ItemBox>> getBoxesByCabinet(String cabinetId) async {
    if (_currentHouseholdId == null) return [];
    try {
      return await _boxService.getBoxes(
        _currentHouseholdId!,
        cabinetId: cabinetId,
      );
    } catch (e) {
      _error = 'Failed to load boxes: $e';
      notifyListeners();
      return [];
    }
  }

  Future<List<ItemBox>> getChildBoxes(String parentBoxId) async {
    try {
      return await _boxService.getChildBoxes(parentBoxId);
    } catch (e) {
      _error = 'Failed to load child boxes: $e';
      notifyListeners();
      return [];
    }
  }

  Future<ItemBox?> getBox(String id) async {
    try {
      return await _boxService.getBox(id);
    } catch (e) {
      _error = 'Failed to load box: $e';
      notifyListeners();
      return null;
    }
  }

  Future<ItemBox?> createBox({
    required String title,
    String? cabinetId,
    String? parentBoxId,
    List<String>? categories,
    String? description,
    String? color,
  }) async {
    if (_currentHouseholdId == null) return null;
    _setLoading(true);
    try {
      final box = await _boxService.createBox(
        _currentHouseholdId!,
        title,
        cabinetId: cabinetId,
        parentBoxId: parentBoxId,
        categories: categories,
        description: description,
        color: color,
      );
      _boxes.add(box);
      _error = null;
      _setLoading(false);
      return box;
    } catch (e) {
      _error = 'Failed to create box: $e';
      _setLoading(false);
      return null;
    }
  }

  Future<ItemBox?> updateBox({
    required String id,
    String? title,
    String? cabinetId,
    String? parentBoxId,
    List<String>? categories,
    String? description,
    String? color,
  }) async {
    _setLoading(true);
    try {
      final box = await _boxService.updateBox(
        id,
        title: title,
        cabinetId: cabinetId,
        parentBoxId: parentBoxId,
        categories: categories,
        description: description,
        color: color,
      );
      final index = _boxes.indexWhere((b) => b.id == id);
      if (index >= 0) _boxes[index] = box;
      _error = null;
      _setLoading(false);
      return box;
    } catch (e) {
      _error = 'Failed to update box: $e';
      _setLoading(false);
      return null;
    }
  }

  Future<bool> deleteBox(String id) async {
    _setLoading(true);
    try {
      await _boxService.deleteBox(id);
      _boxes.removeWhere((b) => b.id == id);
      _error = null;
      _setLoading(false);
      return true;
    } catch (e) {
      _error = 'Failed to delete box: $e';
      _setLoading(false);
      return false;
    }
  }

  // ---------- Items ----------

  Future<void> loadItems() async {
    if (_currentHouseholdId == null) return;
    _setLoading(true);
    try {
      _items = await _itemService.getItems(_currentHouseholdId!);
      _error = null;
    } catch (e) {
      _error = 'Failed to load items: $e';
    }
    _setLoading(false);
  }

  Future<List<Item>> getItemsByCabinet(String cabinetId) async {
    if (_currentHouseholdId == null) return [];
    try {
      return await _itemService.getItems(
        _currentHouseholdId!,
        cabinetId: cabinetId,
      );
    } catch (e) {
      _error = 'Failed to load items: $e';
      notifyListeners();
      return [];
    }
  }

  Future<List<Item>> getItemsByBox(String boxId) async {
    if (_currentHouseholdId == null) return [];
    try {
      return await _itemService.getItems(
        _currentHouseholdId!,
        boxId: boxId,
      );
    } catch (e) {
      _error = 'Failed to load items: $e';
      notifyListeners();
      return [];
    }
  }

  Future<List<Item>> searchItems(String query) async {
    if (_currentHouseholdId == null) return [];
    try {
      return await _itemService.searchItems(_currentHouseholdId!, query);
    } catch (e) {
      _error = 'Failed to search items: $e';
      notifyListeners();
      return [];
    }
  }

  Future<Item?> getItem(String id) async {
    try {
      return await _itemService.getItem(id);
    } catch (e) {
      _error = 'Failed to load item: $e';
      notifyListeners();
      return null;
    }
  }

  Future<Item?> createItem({
    required String title,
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
  }) async {
    if (_currentHouseholdId == null) return null;
    _setLoading(true);
    try {
      final item = await _itemService.createItem(
        _currentHouseholdId!,
        title,
        boxId: boxId,
        cabinetId: cabinetId,
        description: description,
        category: category,
        tags: tags,
        quantity: quantity,
        color: color,
        purchaseDate: purchaseDate,
        purchasePrice: purchasePrice,
        purchaseCurrency: purchaseCurrency,
        warrantyUntil: warrantyUntil,
        notes: notes,
      );
      _items.add(item);
      _error = null;
      _setLoading(false);
      return item;
    } catch (e) {
      _error = 'Failed to create item: $e';
      _setLoading(false);
      return null;
    }
  }

  Future<Item?> updateItem({
    required String id,
    required Map<String, dynamic> fields,
  }) async {
    _setLoading(true);
    try {
      final item = await _itemService.updateItem(id, fields);
      final index = _items.indexWhere((i) => i.id == id);
      if (index >= 0) _items[index] = item;
      _error = null;
      _setLoading(false);
      return item;
    } catch (e) {
      _error = 'Failed to update item: $e';
      _setLoading(false);
      return null;
    }
  }

  Future<bool> deleteItem(String id) async {
    _setLoading(true);
    try {
      await _itemService.deleteItem(id);
      _items.removeWhere((i) => i.id == id);
      _error = null;
      _setLoading(false);
      return true;
    } catch (e) {
      _error = 'Failed to delete item: $e';
      _setLoading(false);
      return false;
    }
  }

  // ---------- Photos ----------

  Future<void> loadPhotos(String itemId) async {
    try {
      _currentItemPhotos = await _itemService.getItemPhotos(itemId);
      _error = null;
      notifyListeners();
    } catch (e) {
      _error = 'Failed to load photos: $e';
      notifyListeners();
    }
  }

  Future<ItemPhoto?> addPhoto({
    required String itemId,
    required String fileName,
    required Uint8List fileBytes,
  }) async {
    if (_currentHouseholdId == null) return null;
    try {
      final storagePath = await _itemService.uploadPhoto(
        householdId: _currentHouseholdId!,
        itemId: itemId,
        fileName: fileName,
        fileBytes: fileBytes,
      );
      final photo = await _itemService.addItemPhoto(
        itemId,
        storagePath,
        fileName,
      );
      _currentItemPhotos.add(photo);
      _error = null;
      notifyListeners();
      return photo;
    } catch (e) {
      _error = 'Failed to add photo: $e';
      notifyListeners();
      return null;
    }
  }

  Future<bool> deletePhoto(String id) async {
    try {
      await _itemService.deleteItemPhoto(id);
      _currentItemPhotos.removeWhere((p) => p.id == id);
      _error = null;
      notifyListeners();
      return true;
    } catch (e) {
      _error = 'Failed to delete photo: $e';
      notifyListeners();
      return false;
    }
  }

  String getPhotoUrl(String storagePath) {
    return _itemService.getPhotoUrl(storagePath);
  }

  // ---------- Removals ----------

  Future<void> loadActiveRemovals() async {
    if (_currentHouseholdId == null) return;
    _setLoading(true);
    try {
      _activeRemovals =
          await _removalService.getActiveRemovals(_currentHouseholdId!);
      _error = null;
    } catch (e) {
      _error = 'Failed to load removals: $e';
    }
    _setLoading(false);
  }

  Future<ItemRemoval?> temporaryRemove({
    required String itemId,
    required int quantity,
    String? fromBoxId,
    String? fromCabinetId,
    String? reason,
  }) async {
    if (_currentHouseholdId == null) return null;
    _setLoading(true);
    try {
      final removal = await _removalService.temporaryRemove(
        itemId,
        _currentHouseholdId!,
        quantity,
        fromBoxId: fromBoxId,
        fromCabinetId: fromCabinetId,
        reason: reason,
      );
      _activeRemovals.insert(0, removal);
      _error = null;
      _setLoading(false);
      return removal;
    } catch (e) {
      _error = 'Failed to remove item: $e';
      _setLoading(false);
      return null;
    }
  }

  Future<ItemRemoval?> permanentRemove({
    required String itemId,
    required int quantity,
    String? fromBoxId,
    String? fromCabinetId,
    String? reason,
  }) async {
    if (_currentHouseholdId == null) return null;
    _setLoading(true);
    try {
      final removal = await _removalService.permanentRemove(
        itemId,
        _currentHouseholdId!,
        quantity,
        fromBoxId: fromBoxId,
        fromCabinetId: fromCabinetId,
        reason: reason,
      );
      _error = null;
      _setLoading(false);
      return removal;
    } catch (e) {
      _error = 'Failed to remove item: $e';
      _setLoading(false);
      return null;
    }
  }

  Future<ItemRemoval?> returnItem({
    required String removalId,
    required int quantityReturned,
  }) async {
    _setLoading(true);
    try {
      final original = _activeRemovals.firstWhere((r) => r.id == removalId);
      final removal = await _removalService.returnItem(
        removalId,
        quantityReturned,
        original.quantityRemoved,
      );
      if (removal.isFullyReturned) {
        _activeRemovals.removeWhere((r) => r.id == removalId);
      } else {
        final index = _activeRemovals.indexWhere((r) => r.id == removalId);
        if (index >= 0) _activeRemovals[index] = removal;
      }
      _error = null;
      _setLoading(false);
      return removal;
    } catch (e) {
      _error = 'Failed to return items: $e';
      _setLoading(false);
      return null;
    }
  }

  // ---------- Helpers ----------

  Cabinet? findCabinetById(String id) {
    try {
      return _cabinets.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  ItemBox? findBoxById(String id) {
    try {
      return _boxes.firstWhere((b) => b.id == id);
    } catch (_) {
      return null;
    }
  }

  Item? findItemById(String id) {
    try {
      return _items.firstWhere((i) => i.id == id);
    } catch (_) {
      return null;
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }
}
