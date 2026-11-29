import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/box.dart';
import '../../models/cabinet.dart';
import '../../models/item.dart';
import '../../providers/household_provider.dart';
import '../../utils/id_format.dart';
import 'package:organizer/l10n/app_localizations.dart';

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

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _searchController = TextEditingController();
  final _focusNode = FocusNode();
  List<SearchResult> _results = [];
  bool _isSearching = false;
  bool _hasSearched = false;

  @override
  void initState() {
    super.initState();
    _focusNode.requestFocus();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _search(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _results = [];
        _hasSearched = false;
      });
      return;
    }

    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;

    setState(() => _isSearching = true);

    try {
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
            .eq('household_id', household.id)
            .eq('container_number', numberStr)
            .limit(5);
        for (final row in cabinets as List) {
          results.add(CabinetResult(Cabinet.fromJson(row)));
        }

        // Search boxes by container_number
        final boxes = await supabase
            .from('boxes')
            .select()
            .eq('household_id', household.id)
            .eq('container_number', numberStr)
            .limit(5);
        for (final row in boxes as List) {
          results.add(BoxResult(ItemBox.fromJson(row)));
        }

        // Search items by item_number
        final items = await supabase
            .from('items')
            .select()
            .eq('household_id', household.id)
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
          .eq('household_id', household.id)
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
          .eq('household_id', household.id)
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
          .eq('household_id', household.id)
          .ilike('title', titleQuery)
          .limit(5);
      for (final row in itemsByTitle as List) {
        final i = ItemResult(Item.fromJson(row));
        if (!results.any((r) => r.entityId == i.entityId)) {
          results.add(i);
        }
      }

      if (mounted) {
        setState(() {
          _results = results;
          _isSearching = false;
          _hasSearched = true;
        });

        // If exactly one code match, navigate directly
        if (codeMatches.length == 1 && results.length == 1) {
          context.push(codeMatches.first.route);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSearching = false;
          _hasSearched = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _searchController,
          focusNode: _focusNode,
          decoration: InputDecoration(
            hintText: l.searchCodeOrTitle,
            border: InputBorder.none,
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _searchController.clear();
                      setState(() {
                        _results = [];
                        _hasSearched = false;
                      });
                    },
                  )
                : null,
          ),
          onSubmitted: _search,
          textInputAction: TextInputAction.search,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => _search(_searchController.text),
          ),
        ],
      ),
      body: _buildBody(l, colorScheme),
    );
  }

  Widget _buildBody(AppLocalizations l, ColorScheme colorScheme) {
    if (_isSearching) {
      return const Center(child: CircularProgressIndicator());
    }

    if (!_hasSearched) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search, size: 64, color: colorScheme.onSurfaceVariant),
            const SizedBox(height: 16),
            Text(
              l.searchHint,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    if (_results.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off,
                size: 64, color: colorScheme.onSurfaceVariant),
            const SizedBox(height: 16),
            Text(l.noMatches,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(color: colorScheme.onSurfaceVariant)),
            const SizedBox(height: 8),
            Text(l.noMatchesSubtitle,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: colorScheme.onSurfaceVariant)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _results.length,
      itemBuilder: (context, index) {
        final result = _results[index];
        return Card(
          clipBehavior: Clip.antiAlias,
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            onTap: () => context.push(result.route),
            leading: CircleAvatar(
              backgroundColor: colorScheme.primaryContainer,
              child: Icon(result.icon,
                  size: 20, color: colorScheme.onPrimaryContainer),
            ),
            title: Text(result.title,
                style: const TextStyle(fontWeight: FontWeight.w500)),
            subtitle: Text(_resultSubtitle(l, result)),
            trailing: Text(
              result.alphaCode,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
            ),
          ),
        );
      },
    );
  }

  String _resultSubtitle(AppLocalizations l, SearchResult result) {
    return switch (result) {
      CabinetResult(cabinet: final c) =>
        c.location.isNotEmpty ? '${l.cabinetFallbackTitle} · ${c.location}' : l.cabinetFallbackTitle,
      BoxResult() => l.boxFallbackTitle,
      ItemResult(item: final i) =>
        i.categories.isNotEmpty ? '${l.itemFallbackTitle} · ${i.categories.first}' : l.itemFallbackTitle,
    };
  }
}
