import 'package:flutter/foundation.dart';

import '../models/models.dart';
import '../services/box_service.dart';
import '../services/cabinet_service.dart';
import '../services/item_service.dart';

/// Result of resolving a scanned code.
class ScanResult {
  /// One of 'cabinet', 'box', or 'item'.
  final String type;

  /// The resolved entity: [Cabinet], [ItemBox], or [Item].
  final dynamic entity;

  const ScanResult({required this.type, required this.entity});
}

class ScanProvider extends ChangeNotifier {
  final CabinetService _cabinetService = CabinetService();
  final BoxService _boxService = BoxService();
  final ItemService _itemService = ItemService();

  ScanResult? _lastResult;
  bool _isLoading = false;
  String? _error;

  ScanResult? get lastResult => _lastResult;
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// Parses a scanned QR / DataMatrix code and fetches the corresponding
  /// entity from Supabase.
  ///
  /// Expected formats:
  /// - `ORG:C:{id}` -- cabinet
  /// - `ORG:B:{id}` -- box
  /// - `ORG:I:{id}` -- item
  Future<ScanResult?> resolve(String code) async {
    _isLoading = true;
    _error = null;
    _lastResult = null;
    notifyListeners();

    try {
      final match = RegExp(r'^ORG:([CBI]):(.+)$').firstMatch(code);
      if (match == null) {
        _error = 'Unrecognised code format';
        return null;
      }

      final prefix = match.group(1)!;
      final id = match.group(2)!;

      switch (prefix) {
        case 'C':
          final cabinet = await _cabinetService.getCabinet(id);
          _lastResult = ScanResult(type: 'cabinet', entity: cabinet);
        case 'B':
          final box = await _boxService.getBox(id);
          _lastResult = ScanResult(type: 'box', entity: box);
        case 'I':
          final item = await _itemService.getItem(id);
          _lastResult = ScanResult(type: 'item', entity: item);
      }

      return _lastResult;
    } catch (e) {
      _error = e.toString();
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void clear() {
    _lastResult = null;
    _error = null;
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
