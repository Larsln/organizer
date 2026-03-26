import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/box.dart';
import '../../models/box_removal.dart';
import '../../models/item.dart';
import '../../utils/id_format.dart';
import '../../providers/household_provider.dart';
import '../../screens/removal/box_removal_dialog.dart';
import '../../screens/removal/box_return_dialog.dart';
import '../../services/box_removal_service.dart';
import '../../services/box_service.dart';
import '../../services/item_location_service.dart';
import '../../services/item_service.dart';
import '../../widgets/entity_card.dart';
import '../../widgets/expandable_fab.dart';
import '../../widgets/qr_code_widget.dart';
import '../../widgets/qr_print_page.dart';
import 'package:organizer/l10n/app_localizations.dart';

class BoxDetailScreen extends StatefulWidget {
  final String boxId;

  const BoxDetailScreen({super.key, required this.boxId});

  @override
  State<BoxDetailScreen> createState() => _BoxDetailScreenState();
}

class _BoxDetailScreenState extends State<BoxDetailScreen> {
  final _boxService = BoxService();
  final _itemService = ItemService();
  final _locationService = ItemLocationService();
  final _boxRemovalService = BoxRemovalService();

  ItemBox? _box;
  List<ItemBox> _childBoxes = [];
  List<Item> _items = [];
  BoxRemoval? _activeRemoval;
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
        _boxService.getBox(widget.boxId),
        _boxService.getChildBoxes(widget.boxId),
        _locationService.getDistributedItemsAtBox(widget.boxId),
        _boxRemovalService.getActiveRemovalForBox(widget.boxId),
      ]);

      final items = (results[2] as List<Item>)
        ..sort((a, b) => a.title.compareTo(b.title));

      if (mounted) {
        setState(() {
          _box = results[0] as ItemBox;
          _childBoxes = results[1] as List<ItemBox>;
          _items = items;
          _activeRemoval = results[3] as BoxRemoval?;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = AppLocalizations.of(context)!.failedToLoadBoxDetails;
          _isLoading = false;
        });
      }
    }
  }

  void _showBoxRemovalDialog() {
    if (_box == null) return;
    showDialog(
      context: context,
      builder: (_) => BoxRemovalDialog(
        box: _box!,
        onCompleted: _loadData,
      ),
    );
  }

  void _showBoxReturnDialog() {
    if (_activeRemoval == null) return;
    showDialog(
      context: context,
      builder: (_) => BoxReturnDialog(
        removal: _activeRemoval!,
        onCompleted: _loadData,
      ),
    );
  }

  void _showCodeDialog() {
    if (_box == null) return;
    final data = 'ORG:B:${_box!.containerNumber}';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context)!.dataMatrixCode),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_box!.title,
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
          FilledButton.icon(
            onPressed: () =>
                QrPrintPage.printSingle(data: data, title: _box!.title),
            icon: const Icon(Icons.print, size: 18),
            label: Text(AppLocalizations.of(context)!.print),
          ),
        ],
      ),
    );
  }

  void _showBoxCardMenu(ItemBox childBox) {
    final l = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(l.edit),
              onTap: () async {
                Navigator.of(ctx).pop();
                await context.push('/boxes/${childBox.id}/edit');
                _loadData();
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: Text(l.delete, style: const TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.of(ctx).pop();
                _deleteChildBox(childBox);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteChildBox(ItemBox childBox) async {
    final l = AppLocalizations.of(context)!;
    final grandchildren = await _boxService.getChildBoxes(childBox.id);
    final items = await _locationService.getDistributedItemsAtBox(childBox.id);
    if (!mounted) return;

    final hasContent = grandchildren.isNotEmpty || items.isNotEmpty;
    final deleteContents = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.deleteBox),
        content: Text(hasContent
            ? l.deleteBoxConfirm(grandchildren.length, items.length)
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
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              child: Text(l.deleteAlsoContents),
            ),
          ] else
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              child: Text(l.delete),
            ),
        ],
      ),
    );

    if (deleteContents == null || !mounted) return;

    try {
      if (deleteContents) {
        await _itemService.deleteItemsByBox(childBox.id);
        for (final g in grandchildren) {
          await _itemService.deleteItemsByBox(g.id);
        }
        await _boxService.deleteChildBoxes(childBox.id);
      } else {
        await _boxService.unassignChildBoxes(childBox.id);
        await _itemService.unassignItemsFromBox(childBox.id);
      }
      await _boxService.deleteBox(childBox.id);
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
  Future<bool?> _showDeleteBoxDialog() {
    final l = AppLocalizations.of(context)!;
    final hasContent = _childBoxes.isNotEmpty || _items.isNotEmpty;
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.deleteBox),
        content: Text(hasContent
            ? l.deleteBoxConfirm(_childBoxes.length, _items.length)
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
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              child: Text(l.deleteAlsoContents),
            ),
          ] else
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              child: Text(l.delete),
            ),
        ],
      ),
    );
  }

  Future<void> _deleteBox() async {
    final deleteContents = await _showDeleteBoxDialog();
    if (deleteContents == null || !mounted) return;

    try {
      if (deleteContents) {
        // Delete items in this box and in each child box, then child boxes
        await _itemService.deleteItemsByBox(widget.boxId);
        for (final child in _childBoxes) {
          await _itemService.deleteItemsByBox(child.id);
        }
        await _boxService.deleteChildBoxes(widget.boxId);
      } else {
        // Unassign: detach child boxes and items, keep them in the household
        await _boxService.unassignChildBoxes(widget.boxId);
        await _itemService.unassignItemsFromBox(widget.boxId);
      }
      await _boxService.deleteBox(widget.boxId);
      if (mounted) {
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.failedToDeleteBox)),
        );
      }
    }
  }

  Color? _parseColor(String? colorString) {
    if (colorString == null || colorString.isEmpty) return null;
    try {
      final hex = colorString.replaceFirst('#', '');
      if (hex.length == 6) return Color(int.parse('FF$hex', radix: 16));
      if (hex.length == 8) return Color(int.parse(hex, radix: 16));
    } catch (_) {}
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(_box?.title ?? l.boxFallbackTitle),
        actions: [
          if (_box != null)
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'edit') {
                  context
                      .push('/boxes/${widget.boxId}/edit')
                      .then((_) => _loadData());
                }
                if (value == 'code') _showCodeDialog();
                if (value == 'remove') _showBoxRemovalDialog();
                if (value == 'return') _showBoxReturnDialog();
                if (value == 'delete') _deleteBox();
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
                if (_activeRemoval == null)
                  PopupMenuItem(
                    value: 'remove',
                    child: ListTile(
                      leading: const Icon(Icons.output),
                      title: Text(l.removeBoxTitle),
                      contentPadding: EdgeInsets.zero,
                    ),
                  )
                else
                  PopupMenuItem(
                    value: 'return',
                    child: ListTile(
                      leading: const Icon(Icons.input),
                      title: Text(l.returnBoxTitle),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    leading: const Icon(Icons.delete_outline, color: Colors.red),
                    title: Text(l.delete, style: const TextStyle(color: Colors.red)),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
        ],
      ),
      body: _buildBody(),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: _box != null
          ? ExpandableFab(
              actions: [
                ExpandableFabAction(
                  icon: Icons.inventory_2,
                  label: l.addSubBox,
                  color: const Color(0xFF5C6BC0),
                  onPressed: () => context.push('/boxes/create?parentBoxId=${widget.boxId}').then((_) => _loadData()),
                ),
                ExpandableFabAction(
                  icon: Icons.label_outline,
                  label: l.addItem,
                  color: const Color(0xFFEF6C00),
                  onPressed: () => context.push('/items/create?boxId=${widget.boxId}').then((_) => _loadData()),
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

    final box = _box!;
    final theme = Theme.of(context);
    final accentColor = _parseColor(box.color) ?? theme.colorScheme.secondary;

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Box info card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 40,
                        decoration: BoxDecoration(
                          color: accentColor,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Icon(Icons.inventory_2, color: accentColor, size: 32),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              box.title,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              l.boxNumber(containerAlphaCode(box.containerNumber)),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_activeRemoval != null) ...[
                    const SizedBox(height: 12),
                    Chip(
                      avatar: const Icon(Icons.output, size: 16),
                      label: Text(l.boxIsOut),
                      backgroundColor: Colors.red.shade100,
                      side: BorderSide(color: Colors.red.shade300),
                    ),
                  ],
                  if (box.categories.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: box.categories
                          .map((c) => Chip(label: Text(c)))
                          .toList(),
                    ),
                  ],
                  if (box.description.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(box.description, style: theme.textTheme.bodyMedium),
                  ],
                ],
              ),
            ),
          ),

          // Child boxes section
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l.subBoxesCount(_childBoxes.length),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextButton.icon(
                onPressed: () {
                  context.push('/boxes/create?parentBoxId=${widget.boxId}').then((_) => _loadData());
                },
                icon: const Icon(Icons.add, size: 18),
                label: Text(l.add),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_childBoxes.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(l.noSubBoxes, textAlign: TextAlign.center),
            )
          else
            ...List.generate(_childBoxes.length, (index) {
              final childBox = _childBoxes[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: BoxCard(
                  box: childBox,
                  onTap: () async {
                    await context.push('/boxes/${childBox.id}');
                    _loadData();
                  },
                  onLongPress: () => _showBoxCardMenu(childBox),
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
                  context.push('/items/create?boxId=${widget.boxId}').then((_) => _loadData());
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
              child: Text(l.noItemsInBox, textAlign: TextAlign.center),
            )
          else
            ...List.generate(_items.length, (index) {
              final item = _items[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ItemCard(
                  item: item,
                  sourceBoxId: widget.boxId,
                  onTap: () async {
                    await context.push('/items/${item.id}');
                    _loadData();
                  },
                  onRemoved: _loadData,
                ),
              );
            }),
        ],
      ),
    );
  }
}
