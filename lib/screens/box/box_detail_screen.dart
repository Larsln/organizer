import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/box.dart';
import '../../models/item.dart';
import '../../providers/household_provider.dart';
import '../../services/box_service.dart';
import '../../services/item_service.dart';
import '../../widgets/entity_card.dart';
import '../../widgets/location_breadcrumb.dart';
import '../../widgets/qr_code_widget.dart';
import '../../widgets/qr_print_page.dart';

class BoxDetailScreen extends StatefulWidget {
  final String boxId;

  const BoxDetailScreen({super.key, required this.boxId});

  @override
  State<BoxDetailScreen> createState() => _BoxDetailScreenState();
}

class _BoxDetailScreenState extends State<BoxDetailScreen> {
  final _boxService = BoxService();
  final _itemService = ItemService();

  ItemBox? _box;
  List<ItemBox> _childBoxes = [];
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

      final box = await _boxService.getBox(widget.boxId);
      final childBoxes = await _boxService.getChildBoxes(widget.boxId);
      final items = await _itemService.getItems(household.id, boxId: widget.boxId);

      if (mounted) {
        setState(() {
          _box = box;
          _childBoxes = childBoxes;
          _items = items;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Failed to load box details.';
          _isLoading = false;
        });
      }
    }
  }

  void _showCodeDialog() {
    if (_box == null) return;
    final data = 'ORG:B:${_box!.containerNumber}';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Data Matrix Code'),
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
            child: const Text('Close'),
          ),
          FilledButton.icon(
            onPressed: () =>
                QrPrintPage.printSingle(data: data, title: _box!.title),
            icon: const Icon(Icons.print, size: 18),
            label: const Text('Print'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteBox() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Box'),
        content: const Text(
          'Are you sure you want to delete this box? '
          'Items inside will be unassigned.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await _boxService.deleteBox(widget.boxId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Box deleted.')),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to delete box.')),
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
    return Scaffold(
      appBar: AppBar(
        title: Text(_box?.title ?? 'Box'),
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
                if (value == 'delete') _deleteBox();
              },
              itemBuilder: (ctx) => [
                const PopupMenuItem(
                  value: 'edit',
                  child: ListTile(
                    leading: Icon(Icons.edit_outlined),
                    title: Text('Edit'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuItem(
                  value: 'code',
                  child: ListTile(
                    leading: Icon(Icons.qr_code_2),
                    title: Text('Show / Print Code'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    leading: Icon(Icons.delete_outline, color: Colors.red),
                    title: Text('Delete', style: TextStyle(color: Colors.red)),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
        ],
      ),
      body: _buildBody(),
      floatingActionButton: _box != null
          ? FloatingActionButton(
              onPressed: () => _showAddMenu(),
              child: const Icon(Icons.add),
            )
          : null,
    );
  }

  void _showAddMenu() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.inventory_2),
              title: const Text('Add Sub-Box'),
              onTap: () {
                Navigator.of(ctx).pop();
                context.push('/boxes/create?parentBoxId=${widget.boxId}').then((_) => _loadData());
              },
            ),
            ListTile(
              leading: const Icon(Icons.label_outline),
              title: const Text('Add Item'),
              onTap: () {
                Navigator.of(ctx).pop();
                context.push('/items/create?boxId=${widget.boxId}').then((_) => _loadData());
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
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
            FilledButton(onPressed: _loadData, child: const Text('Retry')),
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
          // Location breadcrumb
          LocationBreadcrumb(
            box: box,
            onCabinetTap: (cabinetId) => context.push('/cabinets/$cabinetId'),
            onBoxTap: (boxId) => context.push('/boxes/$boxId'),
            onHouseholdTap: () => context.go('/home'),
          ),
          const SizedBox(height: 16),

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
                              'Box #${box.containerNumber}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (box.category != null) ...[
                    const SizedBox(height: 12),
                    Chip(label: Text(box.category!)),
                  ],
                  if (box.description != null) ...[
                    const SizedBox(height: 8),
                    Text(box.description!, style: theme.textTheme.bodyMedium),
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
                'Sub-Boxes (${_childBoxes.length})',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextButton.icon(
                onPressed: () {
                  context.push('/boxes/create?parentBoxId=${widget.boxId}').then((_) => _loadData());
                },
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_childBoxes.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('No sub-boxes.', textAlign: TextAlign.center),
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
                ),
              );
            }),

          // Items section
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Items (${_items.length})',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextButton.icon(
                onPressed: () {
                  context.push('/items/create?boxId=${widget.boxId}').then((_) => _loadData());
                },
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('No items in this box.', textAlign: TextAlign.center),
            )
          else
            ...List.generate(_items.length, (index) {
              final item = _items[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ItemCard(
                  item: item,
                  onTap: () async {
                    await context.push('/items/${item.id}');
                    _loadData();
                  },
                ),
              );
            }),
        ],
      ),
    );
  }
}
