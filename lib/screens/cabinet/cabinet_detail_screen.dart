import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/cabinet.dart';
import '../../models/box.dart';
import '../../utils/id_format.dart';
import '../../models/item.dart';
import '../../providers/household_provider.dart';
import '../../services/cabinet_service.dart';
import '../../services/box_service.dart';
import '../../services/item_location_service.dart';
import '../../services/item_service.dart';
import '../../widgets/entity_card.dart';
import '../../widgets/expandable_fab.dart';
import '../../widgets/qr_code_widget.dart';
import '../../widgets/qr_print_page.dart';
import '../../widgets/entity_actions.dart';
import '../../widgets/brother_print_sheet.dart';
import '../../services/brother_print_service.dart';
import 'package:organizer/l10n/app_localizations.dart';
import '../../theme/app_theme.dart';

class CabinetDetailScreen extends StatefulWidget {
  final String cabinetId;

  const CabinetDetailScreen({super.key, required this.cabinetId});

  @override
  State<CabinetDetailScreen> createState() => _CabinetDetailScreenState();
}

class _CabinetDetailScreenState extends State<CabinetDetailScreen> {
  final _cabinetService = CabinetService();
  final _boxService = BoxService();
  final _itemService = ItemService();
  final _locationService = ItemLocationService();

  Cabinet? _cabinet;
  List<ItemBox> _boxes = [];
  List<Item> _items = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final household =
          Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
      if (household == null) return;

      final results = await Future.wait([
        _cabinetService.getCabinet(widget.cabinetId),
        _boxService.getBoxes(household.id, cabinetId: widget.cabinetId),
        _locationService.getDistributedItemsAtCabinet(widget.cabinetId),
      ]);

      final items = (results[2] as List<Item>)
        ..sort((a, b) => a.title.compareTo(b.title));

      if (mounted) {
        setState(() {
          _cabinet = results[0] as Cabinet;
          _boxes = results[1] as List<ItemBox>;
          _items = items;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = AppLocalizations.of(context)!.failedToLoadCabinetDetails;
          _isLoading = false;
        });
      }
    }
  }

  void _showCodeDialog() {
    if (_cabinet == null) return;
    final data = 'ORG:C:${_cabinet!.containerNumber}';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context)!.dataMatrixCode),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_cabinet!.title,
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            QrCodeWidget(data: data),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(AppLocalizations.of(context)!.close),
          ),
          if (BrotherPrintService.isSupported) ...[
            TextButton(
              onPressed: () =>
                  QrPrintPage.printSingle(data: data, title: _cabinet!.title),
              child: Text(AppLocalizations.of(context)!.brotherPdf),
            ),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(ctx).pop();
                BrotherPrintSheet.show(
                  context,
                  data: data,
                  code: containerAlphaCode(_cabinet!.containerNumber),
                  title: _cabinet!.title,
                );
              },
              icon: const Icon(Icons.print, size: 18),
              label: Text(AppLocalizations.of(context)!.brotherPrintLabel),
            ),
          ] else
            FilledButton.icon(
              onPressed: () =>
                  QrPrintPage.printSingle(data: data, title: _cabinet!.title),
              icon: const Icon(Icons.print, size: 18),
              label: Text(AppLocalizations.of(context)!.print),
            ),
        ],
      ),
    );
  }

  void _showBoxCardMenu(ItemBox box) => showBoxActions(
        context,
        box,
        onChanged: _loadData,
        onDelete: () => _deleteBox(box),
      );

  void _printLabel() {
    if (_cabinet == null) return;
    printEntityLabel(
      context,
      data: 'ORG:C:${_cabinet!.containerNumber}',
      code: containerAlphaCode(_cabinet!.containerNumber),
      title: _cabinet!.title,
    );
  }

  Future<void> _deleteBox(ItemBox box) async {
    final l = AppLocalizations.of(context)!;
    final childBoxes = await _boxService.getChildBoxes(box.id);
    final items = await _locationService.getDistributedItemsAtBox(box.id);
    if (!mounted) return;

    final hasContent = childBoxes.isNotEmpty || items.isNotEmpty;
    final deleteContents = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.deleteBox),
        content: Text(hasContent
            ? l.deleteBoxConfirm(childBoxes.length, items.length)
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
      if (deleteContents) {
        await _itemService.deleteItemsByBox(box.id);
        for (final child in childBoxes) {
          await _itemService.deleteItemsByBox(child.id);
        }
        await _boxService.deleteChildBoxes(box.id);
      } else {
        await _boxService.unassignChildBoxes(box.id);
        await _itemService.unassignItemsFromBox(box.id);
      }
      await _boxService.deleteBox(box.id);
      if (mounted) {
        _loadData();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.failedToDeleteBox)),
        );
      }
    }
  }

  // Returns: null = cancel, true = delete contents, false = keep contents
  Future<bool?> _showDeleteCabinetDialog() {
    final l = AppLocalizations.of(context)!;
    final hasContent = _boxes.isNotEmpty || _items.isNotEmpty;
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.deleteCabinet),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(hasContent
                ? l.deleteCabinetConfirm(_boxes.length, _items.length)
                : l.deleteCabinetEmpty),
          ],
        ),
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
  }

  Future<void> _deleteCabinet() async {
    final deleteContents = await _showDeleteCabinetDialog();
    if (deleteContents == null || !mounted) return;

    try {
      if (deleteContents) {
        // Delete all items directly in cabinet, then items in each box, then boxes
        await _itemService.deleteItemsByCabinet(widget.cabinetId);
        for (final box in _boxes) {
          await _itemService.deleteItemsByBox(box.id);
        }
        await _boxService.deleteBoxesByCabinet(widget.cabinetId);
      } else {
        // Unassign: detach boxes and direct items, keep them in the household
        await _boxService.unassignBoxesFromCabinet(widget.cabinetId);
        await _itemService.unassignItemsFromCabinet(widget.cabinetId);
      }
      await _cabinetService.deleteCabinet(widget.cabinetId);
      if (mounted) {
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.failedToDeleteCabinet)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(_cabinet?.title ?? l.cabinetFallbackTitle),
        actions: [
          if (_cabinet != null)
            IconButton(
              icon: const Icon(Icons.print_outlined),
              tooltip: l.brotherPrintLabel,
              onPressed: _printLabel,
            ),
          if (_cabinet != null)
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'edit') {
                  context
                      .push('/cabinets/${widget.cabinetId}/edit')
                      .then((_) => _loadData());
                }
                if (value == 'code') _showCodeDialog();
                if (value == 'delete') _deleteCabinet();
              },
              itemBuilder: (ctx) => [
                PopupMenuItem(
                  value: 'edit',
                  child: ListTile(
                    leading: const Icon(Icons.edit_outlined),
                    title: Text(l.edit),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                PopupMenuItem(
                  value: 'code',
                  child: ListTile(
                    leading: const Icon(Icons.qr_code_2),
                    title: Text(l.showPrintCode),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    leading: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
                    title: Text(l.delete, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
        ],
      ),
      body: _buildBody(),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: _cabinet != null
          ? ExpandableFab(
              actions: [
                ExpandableFabAction(
                  icon: Icons.inventory_2,
                  label: l.addBox,
                  color: OrganizerColors.of(context).box,
                  onPressed: () => context.push('/boxes/create?cabinetId=${widget.cabinetId}').then((_) => _loadData()),
                ),
                ExpandableFabAction(
                  icon: Icons.label_outline,
                  label: l.addItem,
                  color: OrganizerColors.of(context).item,
                  onPressed: () => context.push('/items/create?cabinetId=${widget.cabinetId}').then((_) => _loadData()),
                ),
              ],
            )
          : null,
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
            FilledButton(onPressed: _loadData, child: Text(l.retry)),
          ],
        ),
      );
    }

    final cabinet = _cabinet!;
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Cabinet info card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: OrganizerColors.of(context)
                              .cabinet
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(Icons.kitchen_outlined,
                            color: OrganizerColors.of(context).cabinet,
                            size: 28),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              cabinet.title,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              l.cabinetNumber(containerAlphaCode(cabinet.containerNumber)),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (cabinet.location.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(Icons.location_on_outlined,
                            size: 16, color: theme.colorScheme.onSurfaceVariant),
                        const SizedBox(width: 4),
                        Text(cabinet.location,
                            style: theme.textTheme.bodyMedium),
                      ],
                    ),
                  ],
                  if (cabinet.description.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(cabinet.description, style: theme.textTheme.bodyMedium),
                  ],
                ],
              ),
            ),
          ),

          // Boxes section
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l.boxesCount(_boxes.length),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextButton.icon(
                onPressed: () {
                  context.push('/boxes/create?cabinetId=${widget.cabinetId}').then((_) => _loadData());
                },
                icon: const Icon(Icons.add, size: 18),
                label: Text(l.add),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_boxes.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                l.noBoxesInCabinet,
                textAlign: TextAlign.center,
              ),
            )
          else
            ...List.generate(_boxes.length, (index) {
              final box = _boxes[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: BoxCard(
                  box: box,
                  onTap: () async {
                    await context.push('/boxes/${box.id}');
                    _loadData();
                  },
                  onLongPress: () => _showBoxCardMenu(box),
                ),
              );
            }),

          // Items section
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l.itemsCount(_items.length),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextButton.icon(
                onPressed: () {
                  context.push('/items/create?cabinetId=${widget.cabinetId}').then((_) => _loadData());
                },
                icon: const Icon(Icons.add, size: 18),
                label: Text(l.add),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                l.noLooseItemsInCabinet,
                textAlign: TextAlign.center,
              ),
            )
          else
            ...List.generate(_items.length, (index) {
              final item = _items[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ItemCard(
                  item: item,
                  sourceCabinetId: widget.cabinetId,
                  onTap: () async {
                    await context.push('/items/${item.id}');
                    _loadData();
                  },
                  onLongPress: () =>
                      showItemActions(context, item, onChanged: _loadData),
                  onRemoved: _loadData,
                ),
              );
            }),
        ],
      ),
    );
  }
}
