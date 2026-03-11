import 'package:flutter/material.dart';

import '../services/category_tag_service.dart';

/// Caches categories and tags for the current household.
///
/// Call [load] once after the household is known (or after edits on the
/// management screen). All form screens read from [itemCategories],
/// [boxCategories], and [tags] synchronously after that.
class CategoryTagProvider extends ChangeNotifier {
  final _service = CategoryTagService();

  List<LabelEntry> _itemCategories = [];
  List<LabelEntry> _boxCategories = [];
  List<LabelEntry> _tags = [];
  bool _loaded = false;

  List<LabelEntry> get itemCategories => _itemCategories;
  List<LabelEntry> get boxCategories => _boxCategories;
  List<LabelEntry> get tags => _tags;
  bool get loaded => _loaded;

  Future<void> load(String householdId) async {
    final results = await Future.wait([
      _service.getCategories(householdId, 'item'),
      _service.getCategories(householdId, 'box'),
      _service.getTags(householdId),
    ]);
    _itemCategories = results[0];
    _boxCategories = results[1];
    _tags = results[2];
    _loaded = true;
    notifyListeners();
  }

  void clear() {
    _itemCategories = [];
    _boxCategories = [];
    _tags = [];
    _loaded = false;
    notifyListeners();
  }
}
