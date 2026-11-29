import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/item.dart';
import '../../providers/household_provider.dart';
import '../../services/item_service.dart';
import '../../utils/id_format.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/entity_card.dart';
import 'package:organizer/l10n/app_localizations.dart';

class ItemListScreen extends StatefulWidget {
  const ItemListScreen({super.key});

  @override
  State<ItemListScreen> createState() => _ItemListScreenState();
}

class _ItemListScreenState extends State<ItemListScreen> {
  final _itemService = ItemService();
  List<Item> _allItems = [];
  List<Item> _filteredItems = [];
  bool _isLoading = true;
  String? _error;

  final _searchController = TextEditingController();
  String? _selectedCategory;
  List<String> _categories = [];

  // Selection state
  final Set<String> _selected = {};

  bool get _isSelecting => _selected.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadItems() async {
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final items = await _itemService.getItems(household.id);
      final categories = <String>{};
      for (final item in items) {
        for (final c in item.categories) {
          if (c.isNotEmpty) categories.add(c);
        }
      }

      if (mounted) {
        setState(() {
          _allItems = items;
          _categories = categories.toList()..sort();
          _isLoading = false;
          _selected.removeWhere(
              (id) => !items.any((i) => i.id == id));
        });
        _applyFilters();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = AppLocalizations.of(context)!.failedToLoadItems;
          _isLoading = false;
        });
      }
    }
  }

  void _applyFilters() {
    var items = _allItems;

    final raw = _searchController.text.trim();
    final query = raw.toLowerCase();

    if (query.isNotEmpty) {
      // Try as alphanumeric code or raw number
      final asNumber = fromAlphaCode(raw) ?? int.tryParse(raw);

      items = items.where((item) {
        if (asNumber != null && item.itemNumber == asNumber) return true;
        return item.title.toLowerCase().contains(query) ||
            item.description.toLowerCase().contains(query) ||
            item.tags.any((tag) => tag.toLowerCase().contains(query));
      }).toList();
    }

    // Filter by category
    if (_selectedCategory != null) {
      items = items.where((item) => item.categories.contains(_selectedCategory)).toList();
    }

    setState(() => _filteredItems = items);
  }

  void _toggleSelection(String id) {
    setState(() {
      if (_selected.contains(id)) {
        _selected.remove(id);
      } else {
        _selected.add(id);
      }
    });
  }

  void _clearSelection() {
    setState(() => _selected.clear());
  }

  void _onCardTap(Item item) {
    if (_isSelecting) {
      _toggleSelection(item.id);
    } else {
      context.push('/items/${item.id}').then((_) => _loadItems());
    }
  }

  void _onCardLongPress(Item item) {
    if (!_isSelecting) {
      setState(() => _selected.add(item.id));
    }
  }

  void _editSelected() {
    if (_selected.length != 1) return;
    final id = _selected.first;
    _clearSelection();
    context.push('/items/$id/edit').then((_) => _loadItems());
  }

  Future<void> _deleteSelected() async {
    final l = AppLocalizations.of(context)!;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.deleteSelectedConfirm(_selected.length)),
        content: Text(l.deleteItemConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
            child: Text(l.delete),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      for (final id in _selected.toList()) {
        await _itemService.deleteItem(id);
      }
      _clearSelection();
      _loadItems();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.failedToDeleteItem)),
        );
      }
    }
  }

  void _showGotoDialog() {
    final l = AppLocalizations.of(context)!;
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.goToItemNumberTitle),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            hintText: l.itemNumberHint,
          ),
          onSubmitted: (_) => _navigateToCode(ctx, controller.text),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => _navigateToCode(ctx, controller.text),
            child: Text(l.go),
          ),
        ],
      ),
    );
  }

  void _navigateToCode(BuildContext dialogContext, String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    // Try as alphanumeric code first, then as raw number
    final number = fromAlphaCode(trimmed) ?? int.tryParse(trimmed);
    if (number == null) return;
    final match = _allItems.where((i) => i.itemNumber == number).firstOrNull;
    Navigator.of(dialogContext).pop();
    if (match != null) {
      context.push('/items/${match.id}');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.itemNotFound(number))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return PopScope(
      canPop: !_isSelecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _clearSelection();
      },
      child: Scaffold(
      appBar: _isSelecting
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.close),
                onPressed: _clearSelection,
              ),
              title: Text(l.selectedCount(_selected.length)),
              actions: [
                if (_selected.length == 1)
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    tooltip: l.edit,
                    onPressed: _editSelected,
                  ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: l.delete,
                  onPressed: _deleteSelected,
                ),
              ],
            )
          : AppBar(
              title: Text(l.itemsTitle),
              actions: [
                IconButton(
                  icon: const Icon(Icons.tag),
                  tooltip: l.goToItemNumberTooltip,
                  onPressed: _showGotoDialog,
                ),
              ],
            ),
      body: Column(
        children: [
          // Search and filter bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => _applyFilters(),
              decoration: InputDecoration(
                hintText: l.searchItemsHint,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _applyFilters();
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Theme.of(context)
                    .colorScheme
                    .surfaceContainerHighest
                    .withValues(alpha: 0.5),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),

          // Category filter chips
          if (_categories.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(l.filterAll),
                        selected: _selectedCategory == null,
                        onSelected: (_) {
                          setState(() => _selectedCategory = null);
                          _applyFilters();
                        },
                      ),
                    ),
                    ..._categories.map((category) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(category),
                          selected: _selectedCategory == category,
                          onSelected: (_) {
                            setState(() {
                              _selectedCategory =
                                  _selectedCategory == category ? null : category;
                            });
                            _applyFilters();
                          },
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),

          const SizedBox(height: 8),

          // Item list
          Expanded(child: _buildBody()),
        ],
      ),
        floatingActionButton: _isSelecting
            ? null
            : FloatingActionButton(
                onPressed: () async {
                  await context.push('/items/create');
                  _loadItems();
                },
                child: const Icon(Icons.add),
              ),
      ),
    );
  }

  Widget _buildBody() {
    final l = AppLocalizations.of(context)!;

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: 16),
            FilledButton(onPressed: _loadItems, child: Text(l.retry)),
          ],
        ),
      );
    }

    if (_allItems.isEmpty) {
      return EmptyState(
        icon: Icons.inventory_2,
        title: l.noItemsYet,
        subtitle: l.noItemsSubtitle,
        actionLabel: l.addItemAction,
        onAction: () async {
          await context.push('/items/create');
          _loadItems();
        },
      );
    }

    if (_filteredItems.isEmpty) {
      return EmptyState(
        icon: Icons.search_off,
        title: l.noMatches,
        subtitle: l.noMatchesSubtitle,
      );
    }

    return RefreshIndicator(
      onRefresh: _loadItems,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _filteredItems.length,
        itemBuilder: (context, index) {
          final item = _filteredItems[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ItemCard(
              item: item,
              selected: _selected.contains(item.id),
              onTap: () => _onCardTap(item),
              onLongPress: () => _onCardLongPress(item),
              onRemoved: _loadItems,
            ),
          );
        },
      ),
    );
  }
}
