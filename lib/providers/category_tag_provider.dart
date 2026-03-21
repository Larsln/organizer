import 'package:flutter/foundation.dart';

import '../services/category_tag_service.dart';

/// Caches categories and tags for the current household.
///
/// Call [load] once after the household is known (or after edits on the
/// management screen). All form screens read from [categories] and [tags]
/// synchronously after that.
class CategoryTagProvider extends ChangeNotifier {
  final _service = CategoryTagService();

  List<LabelEntry> _categories = [];
  List<LabelEntry> _tags = [];
  bool _loaded = false;

  List<LabelEntry> get categories => _categories;
  List<LabelEntry> get tags => _tags;
  bool get loaded => _loaded;

  Future<void> load(String householdId) async {
    // Seed default categories on first use.
    await _service.seedDefaultsIfEmpty(householdId, kDefaultCategories);

    final results = await Future.wait([
      _service.getCategories(householdId),
      _service.getTags(householdId),
    ]);
    _categories = results[0];
    _tags = results[1];
    _loaded = true;
    notifyListeners();
  }

  void clear() {
    _categories = [];
    _tags = [];
    _loaded = false;
    notifyListeners();
  }
}
