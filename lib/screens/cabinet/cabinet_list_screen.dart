import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/cabinet.dart';
import '../../providers/household_provider.dart';
import '../../services/box_service.dart';
import '../../services/cabinet_service.dart';
import '../../services/item_location_service.dart';
import '../../services/item_service.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/entity_card.dart';
import 'package:organizer/l10n/app_localizations.dart';

class CabinetListScreen extends StatefulWidget {
  const CabinetListScreen({super.key});

  @override
  State<CabinetListScreen> createState() => _CabinetListScreenState();
}

class _CabinetListScreenState extends State<CabinetListScreen> {
  final _cabinetService = CabinetService();
  final _boxService = BoxService();
  final _itemService = ItemService();
  final _locationService = ItemLocationService();
  List<Cabinet> _cabinets = [];
  bool _isLoading = true;
  String? _error;

  // Selection state
  final Set<String> _selected = {};

  bool get _isSelecting => _selected.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _loadCabinets();
  }

  Future<void> _loadCabinets() async {
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final cabinets = await _cabinetService.getCabinets(household.id);
      if (mounted) {
        setState(() {
          _cabinets = cabinets;
          _isLoading = false;
          _selected.removeWhere(
              (id) => !cabinets.any((c) => c.id == id));
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = AppLocalizations.of(context)!.failedToLoadCabinets;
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

  void _onCardTap(Cabinet cabinet) {
    if (_isSelecting) {
      _toggleSelection(cabinet.id);
    } else {
      context.push('/cabinets/${cabinet.id}').then((_) => _loadCabinets());
    }
  }

  void _onCardLongPress(Cabinet cabinet) {
    if (!_isSelecting) {
      setState(() => _selected.add(cabinet.id));
    }
  }

  void _editSelected() {
    if (_selected.length != 1) return;
    final id = _selected.first;
    _clearSelection();
    context.push('/cabinets/$id/edit').then((_) => _loadCabinets());
  }

  Future<void> _deleteSelected() async {
    final l = AppLocalizations.of(context)!;
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;

    // Check if any selected cabinet has content
    var totalBoxes = 0;
    var totalItems = 0;
    final contentMap = <String, ({List<String> boxIds, int itemCount})>{};

    for (final id in _selected) {
      final boxes = await _boxService.getBoxes(household.id, cabinetId: id);
      final items = await _locationService.getDistributedItemsAtCabinet(id);
      totalBoxes += boxes.length;
      totalItems += items.length;
      contentMap[id] = (boxIds: boxes.map((b) => b.id).toList(), itemCount: items.length);
    }
    if (!mounted) return;

    final hasContent = totalBoxes > 0 || totalItems > 0;

    // null = cancelled, true = delete contents, false = keep contents
    final deleteContents = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.deleteSelectedConfirm(_selected.length)),
        content: Text(hasContent
            ? l.deleteCabinetConfirm(totalBoxes, totalItems)
            : l.deleteCabinetEmpty),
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
          await _itemService.deleteItemsByCabinet(id);
          final boxIds = contentMap[id]?.boxIds ?? [];
          for (final boxId in boxIds) {
            await _itemService.deleteItemsByBox(boxId);
          }
          await _boxService.deleteBoxesByCabinet(id);
        } else {
          await _boxService.unassignBoxesFromCabinet(id);
          await _itemService.unassignItemsFromCabinet(id);
        }
        await _cabinetService.deleteCabinet(id);
      }
      _clearSelection();
      _loadCabinets();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.failedToDeleteCabinet)),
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
                title: Text(l.cabinetsTitle),
              ),
        body: _buildBody(),
        floatingActionButton: _isSelecting
            ? null
            : FloatingActionButton(
                onPressed: () async {
                  await context.push('/cabinets/create');
                  _loadCabinets();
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
            FilledButton(
              onPressed: _loadCabinets,
              child: Text(l.retry),
            ),
          ],
        ),
      );
    }

    if (_cabinets.isEmpty) {
      return EmptyState(
        icon: Icons.kitchen,
        title: l.noCabinetsYet,
        subtitle: l.noCabinetsSubtitle,
        actionLabel: l.createCabinet,
        onAction: () async {
          await context.push('/cabinets/create');
          _loadCabinets();
        },
      );
    }

    return RefreshIndicator(
      onRefresh: _loadCabinets,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _cabinets.length,
        itemBuilder: (context, index) {
          final cabinet = _cabinets[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CabinetCard(
              cabinet: cabinet,
              selected: _selected.contains(cabinet.id),
              onTap: () => _onCardTap(cabinet),
              onLongPress: () => _onCardLongPress(cabinet),
            ),
          );
        },
      ),
    );
  }
}
