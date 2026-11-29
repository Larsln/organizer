import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/box.dart';
import '../models/cabinet.dart';
import '../models/item.dart';
import '../utils/id_format.dart';

/// Result types for the unified entity search.
sealed class SearchResult {
  String get entityId;
  String get title;
  String get alphaCode;
  String get route;
  IconData get icon;
}

class CabinetResult extends SearchResult {
  final Cabinet cabinet;
  CabinetResult(this.cabinet);

  @override
  String get entityId => cabinet.id;
  @override
  String get title => cabinet.title;
  @override
  String get alphaCode => containerAlphaCode(cabinet.containerNumber);
  @override
  String get route => '/cabinets/${cabinet.id}';
  @override
  IconData get icon => Icons.kitchen;
}

class BoxResult extends SearchResult {
  final ItemBox box;
  BoxResult(this.box);

  @override
  String get entityId => box.id;
  @override
  String get title => box.title;
  @override
  String get alphaCode => containerAlphaCode(box.containerNumber);
  @override
  String get route => '/boxes/${box.id}';
  @override
  IconData get icon => Icons.inbox;
}

class ItemResult extends SearchResult {
  final Item item;
  ItemResult(this.item);

  @override
  String get entityId => item.id;
  @override
  String get title => item.title;
  @override
  String get alphaCode => toAlphaCode(item.itemNumber);
  @override
  String get route => '/items/${item.id}';
  @override
  IconData get icon => Icons.label_outline;
}

/// What a search found. [codeMatches] are the hits on the code itself;
/// only those may jump straight to the entity.
class SearchOutcome {
  final List<SearchResult> results;
  final List<SearchResult> codeMatches;

  const SearchOutcome(this.results, this.codeMatches);

  static const empty = SearchOutcome([], []);

  /// The one entity a typed code stands for, if the search is unambiguous.
  SearchResult? get directHit =>
      codeMatches.length == 1 && results.length == 1 ? codeMatches.first : null;
}

/// Searches cabinets, boxes and items of a household by code and by title.
class SearchService {
  Future<SearchOutcome> search(String householdId, String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return SearchOutcome.empty;
    final supabase = Supabase.instance.client;
    final results = <SearchResult>[];
    final upper = trimmed.toUpperCase();

    // Try to parse as alphanumeric code → numeric entity number
    final entityNumber = fromAlphaCode(upper);

    if (entityNumber != null) {
      final numberStr = entityNumber.toString();

      // Search cabinets by container_number
      final cabinets = await supabase
          .from('cabinets')
          .select()
          .eq('household_id', householdId)
          .eq('container_number', numberStr)
          .limit(5);
      for (final row in cabinets as List) {
        results.add(CabinetResult(Cabinet.fromJson(row)));
      }

      // Search boxes by container_number
      final boxes = await supabase
          .from('boxes')
          .select()
          .eq('household_id', householdId)
          .eq('container_number', numberStr)
          .limit(5);
      for (final row in boxes as List) {
        results.add(BoxResult(ItemBox.fromJson(row)));
      }

      // Search items by item_number
      final items = await supabase
          .from('items')
          .select()
          .eq('household_id', householdId)
          .eq('item_number', entityNumber)
          .limit(5);
      for (final row in items as List) {
        results.add(ItemResult(Item.fromJson(row)));
      }
    }

    // Only a hit on the code itself may jump straight to the entity;
    // a word like "Akku" is also valid base-36 and must stay a title search.
    final codeMatches = List<SearchResult>.of(results);

    // Also search by title (ilike) across all three tables
    final titleQuery = '%$trimmed%';

    final cabinetsByTitle = await supabase
        .from('cabinets')
        .select()
        .eq('household_id', householdId)
        .ilike('title', titleQuery)
        .limit(5);
    for (final row in cabinetsByTitle as List) {
      final c = CabinetResult(Cabinet.fromJson(row));
      if (!results.any((r) => r.entityId == c.entityId)) {
        results.add(c);
      }
    }

    final boxesByTitle = await supabase
        .from('boxes')
        .select()
        .eq('household_id', householdId)
        .ilike('title', titleQuery)
        .limit(5);
    for (final row in boxesByTitle as List) {
      final b = BoxResult(ItemBox.fromJson(row));
      if (!results.any((r) => r.entityId == b.entityId)) {
        results.add(b);
      }
    }

    final itemsByTitle = await supabase
        .from('items')
        .select()
        .eq('household_id', householdId)
        .ilike('title', titleQuery)
        .limit(5);
    for (final row in itemsByTitle as List) {
      final i = ItemResult(Item.fromJson(row));
      if (!results.any((r) => r.entityId == i.entityId)) {
        results.add(i);
      }
    }

    return SearchOutcome(results, codeMatches);
  }
}
