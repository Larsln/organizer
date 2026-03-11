import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/cabinet.dart';
import '../../models/box.dart';
import '../../models/item.dart';
import '../../providers/household_provider.dart';
import '../../services/cabinet_service.dart';
import '../../services/box_service.dart';
import '../../services/item_service.dart';
import '../../widgets/entity_card.dart';
import '../../widgets/qr_code_widget.dart';
import '../../widgets/qr_print_page.dart';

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

      final cabinet = await _cabinetService.getCabinet(widget.cabinetId);
      final boxes = await _boxService.getBoxes(household.id, cabinetId: widget.cabinetId);
      final items = await _itemService.getItems(household.id, cabinetId: widget.cabinetId);

      if (mounted) {
        setState(() {
          _cabinet = cabinet;
          _boxes = boxes;
          _items = items;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Failed to load cabinet details.';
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
        title: const Text('Data Matrix Code'),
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
            child: const Text('Close'),
          ),
          FilledButton.icon(
            onPressed: () =>
                QrPrintPage.printSingle(data: data, title: _cabinet!.title),
            icon: const Icon(Icons.print, size: 18),
            label: const Text('Print'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteCabinet() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Cabinet'),
        content: const Text(
          'Are you sure you want to delete this cabinet? '
          'All boxes and items inside will be unassigned.',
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
      await _cabinetService.deleteCabinet(widget.cabinetId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cabinet deleted.')),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to delete cabinet.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_cabinet?.title ?? 'Cabinet'),
        actions: [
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
      floatingActionButton: _cabinet != null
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
              title: const Text('Add Box'),
              onTap: () {
                Navigator.of(ctx).pop();
                context.push('/boxes/create?cabinetId=${widget.cabinetId}').then((_) => _loadData());
              },
            ),
            ListTile(
              leading: const Icon(Icons.label_outline),
              title: const Text('Add Item'),
              onTap: () {
                Navigator.of(ctx).pop();
                context.push('/items/create?cabinetId=${widget.cabinetId}').then((_) => _loadData());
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
                      Icon(Icons.kitchen, color: theme.colorScheme.tertiary, size: 32),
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
                              'Cabinet #${cabinet.containerNumber}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (cabinet.location != null) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(Icons.location_on_outlined,
                            size: 16, color: theme.colorScheme.onSurfaceVariant),
                        const SizedBox(width: 4),
                        Text(cabinet.location!,
                            style: theme.textTheme.bodyMedium),
                      ],
                    ),
                  ],
                  if (cabinet.description != null) ...[
                    const SizedBox(height: 8),
                    Text(cabinet.description!, style: theme.textTheme.bodyMedium),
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
                'Boxes (${_boxes.length})',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextButton.icon(
                onPressed: () {
                  context.push('/boxes/create?cabinetId=${widget.cabinetId}').then((_) => _loadData());
                },
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_boxes.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'No boxes in this cabinet.',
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
                  context.push('/items/create?cabinetId=${widget.cabinetId}').then((_) => _loadData());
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
              child: Text(
                'No loose items in this cabinet.',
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
