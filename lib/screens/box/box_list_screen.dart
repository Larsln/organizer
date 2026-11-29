import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/box.dart';
import '../../providers/household_provider.dart';
import '../../services/box_service.dart';
import '../../services/item_location_service.dart';
import '../../services/item_service.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/entity_card.dart';
import 'package:organizer/l10n/app_localizations.dart';

class BoxListScreen extends StatefulWidget {
  const BoxListScreen({super.key});

  @override
  State<BoxListScreen> createState() => _BoxListScreenState();
}

class _BoxListScreenState extends State<BoxListScreen> {
  final _boxService = BoxService();
  final _locationService = ItemLocationService();
  final _itemService = ItemService();
  List<ItemBox> _boxes = [];
  bool _isLoading = true;
  String? _error;

  // Selection state
  final Set<String> _selected = {};

  bool get _isSelecting => _selected.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _loadBoxes();
  }

  Future<void> _loadBoxes() async {
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final boxes = await _boxService.getBoxes(household.id);
      if (mounted) {
        setState(() {
          _boxes = boxes;
          _isLoading = false;
          _selected.removeWhere(
              (id) => !boxes.any((b) => b.id == id));
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = AppLocalizations.of(context)!.failedToLoadBoxes;
          _isLoading = false;
        });
      }
    }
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

  void _onCardTap(ItemBox box) {
    if (_isSelecting) {
      _toggleSelection(box.id);
    } else {
      context.push('/boxes/${box.id}').then((_) => _loadBoxes());
    }
  }

  void _onCardLongPress(ItemBox box) {
    if (!_isSelecting) {
      setState(() => _selected.add(box.id));
    }
  }

  void _editSelected() {
    if (_selected.length != 1) return;
    final id = _selected.first;
    _clearSelection();
    context.push('/boxes/$id/edit').then((_) => _loadBoxes());
  }

  Future<void> _deleteSelected() async {
    final l = AppLocalizations.of(context)!;
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;

    // Check if any selected box has content
    var totalSubBoxes = 0;
    var totalItems = 0;
    final contentMap = <String, ({List<String> childBoxIds, int itemCount})>{};

    for (final id in _selected) {
      final childBoxes = await _boxService.getChildBoxes(id);
      final items = await _locationService.getDistributedItemsAtBox(id);
      totalSubBoxes += childBoxes.length;
      totalItems += items.length;
      contentMap[id] = (childBoxIds: childBoxes.map((b) => b.id).toList(), itemCount: items.length);
    }
    if (!mounted) return;

    final hasContent = totalSubBoxes > 0 || totalItems > 0;

    final deleteContents = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.deleteSelectedConfirm(_selected.length)),
        content: Text(hasContent
            ? l.deleteBoxConfirm(totalSubBoxes, totalItems)
            : l.deleteBoxEmpty),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l.cancel),
          ),
          if (hasContent) ...[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l.deleteKeepContents),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
              child: Text(l.deleteAlsoContents),
            ),
          ] else
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
              child: Text(l.delete),
            ),
        ],
      ),
    );

    if (deleteContents == null || !mounted) return;

    try {
      for (final id in _selected.toList()) {
        if (deleteContents) {
          await _itemService.deleteItemsByBox(id);
          final childBoxIds = contentMap[id]?.childBoxIds ?? [];
          for (final childId in childBoxIds) {
            await _itemService.deleteItemsByBox(childId);
          }
          await _boxService.deleteChildBoxes(id);
        } else {
          await _boxService.unassignChildBoxes(id);
          await _itemService.unassignItemsFromBox(id);
        }
        await _boxService.deleteBox(id);
      }
      _clearSelection();
      _loadBoxes();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.failedToDeleteBox)),
        );
      }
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
                title: Text(l.boxesTitle),
              ),
        body: _buildBody(),
        floatingActionButton: _isSelecting
            ? null
            : FloatingActionButton(
                onPressed: () async {
                  await context.push('/boxes/create');
                  _loadBoxes();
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
            FilledButton(onPressed: _loadBoxes, child: Text(l.retry)),
          ],
        ),
      );
    }

    if (_boxes.isEmpty) {
      return EmptyState(
        icon: Icons.inventory_2,
        title: l.noBoxesYet,
        subtitle: l.noBoxesSubtitle,
        actionLabel: l.createBox,
        onAction: () async {
          await context.push('/boxes/create');
          _loadBoxes();
        },
      );
    }

    return RefreshIndicator(
      onRefresh: _loadBoxes,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _boxes.length,
        itemBuilder: (context, index) {
          final box = _boxes[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: BoxCard(
              box: box,
              selected: _selected.contains(box.id),
              onTap: () => _onCardTap(box),
              onLongPress: () => _onCardLongPress(box),
              onChanged: _loadBoxes,
            ),
          );
        },
      ),
    );
  }
}
