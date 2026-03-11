import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/item.dart';
import '../../providers/household_provider.dart';
import '../../services/item_service.dart';
import '../../widgets/location_breadcrumb.dart';
import '../../widgets/photo_gallery.dart';
import '../../widgets/qr_code_widget.dart';
import '../../widgets/qr_print_page.dart';
import '../removal/removal_dialog.dart';

class ItemDetailScreen extends StatefulWidget {
  final String itemId;

  const ItemDetailScreen({super.key, required this.itemId});

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  final _itemService = ItemService();
  Item? _item;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadItem();
  }

  Future<void> _loadItem() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final item = await _itemService.getItem(widget.itemId);
      if (mounted) {
        setState(() {
          _item = item;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Failed to load item details.';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _deleteItem() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Item'),
        content: const Text('Are you sure you want to delete this item?'),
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
      await _itemService.deleteItem(widget.itemId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Item deleted.')),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to delete item.')),
        );
      }
    }
  }

  void _showCodeDialog() {
    if (_item == null) return;
    final data = 'ORG:I:${_item!.itemNumber}';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Data Matrix Code'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_item!.title,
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
            onPressed: () => QrPrintPage.printSingle(
                data: data, title: _item!.title),
            icon: const Icon(Icons.print, size: 18),
            label: const Text('Print'),
          ),
        ],
      ),
    );
  }

  void _showRemovalDialog() {
    if (_item == null) return;
    showDialog(
      context: context,
      builder: (ctx) => RemovalDialog(
        item: _item!,
        onCompleted: () => _loadItem(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_item?.title ?? 'Item'),
        actions: [
          if (_item != null) ...[
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit',
              onPressed: () async {
                await context.push('/items/${widget.itemId}/edit');
                _loadItem();
              },
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'remove') _showRemovalDialog();
                if (value == 'code') _showCodeDialog();
                if (value == 'delete') _deleteItem();
              },
              itemBuilder: (ctx) => [
                const PopupMenuItem(
                  value: 'remove',
                  child: ListTile(
                    leading: Icon(Icons.output),
                    title: Text('Remove Item'),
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
        ],
      ),
      body: _buildBody(),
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
            FilledButton(onPressed: _loadItem, child: const Text('Retry')),
          ],
        ),
      );
    }

    final item = _item!;
    final theme = Theme.of(context);
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;

    return RefreshIndicator(
      onRefresh: _loadItem,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Location breadcrumb
          LocationBreadcrumb(
            item: item,
            onCabinetTap: (cabinetId) => context.push('/cabinets/$cabinetId'),
            onBoxTap: (boxId) => context.push('/boxes/$boxId'),
            onHouseholdTap: () => context.go('/home'),
          ),
          const SizedBox(height: 16),

          // Photos
          if (household != null) ...[
            PhotoGallery(
              itemId: item.id,
              householdId: household.id,
            ),
            const SizedBox(height: 16),
          ],

          // Info card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Item #${item.itemNumber}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),

                  if (item.category != null) ...[
                    const SizedBox(height: 12),
                    Chip(label: Text(item.category!)),
                  ],

                  if (item.description != null) ...[
                    const SizedBox(height: 12),
                    Text(item.description!, style: theme.textTheme.bodyMedium),
                  ],

                  const SizedBox(height: 12),
                  _DetailRow(label: 'Quantity', value: item.quantity.toString()),

                  if (item.color != null)
                    _DetailRow(label: 'Color', value: item.color!),

                  if (item.purchaseDate != null)
                    _DetailRow(
                      label: 'Purchase Date',
                      value: _formatDate(item.purchaseDate!),
                    ),

                  if (item.purchasePrice != null) ...[
                    _DetailRow(
                      label: 'Purchase Price',
                      value:
                          '${item.purchasePrice!.toStringAsFixed(2)} ${item.purchaseCurrency ?? ''}',
                    ),
                  ],

                  if (item.warrantyUntil != null)
                    _DetailRow(
                      label: 'Warranty Until',
                      value: _formatDate(item.warrantyUntil!),
                    ),

                  if (item.notes != null && item.notes!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text('Notes', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 4),
                    Text(item.notes!, style: theme.textTheme.bodyMedium),
                  ],
                ],
              ),
            ),
          ),

          // Tags
          if (item.tags.isNotEmpty) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Tags', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: item.tags.map((tag) {
                        return Chip(
                          label: Text(tag),
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
          ],

          // Quick actions
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _showRemovalDialog,
                  icon: const Icon(Icons.output),
                  label: const Text('Remove'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await context.push('/items/${widget.itemId}/edit');
                    _loadItem();
                  },
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(value, style: theme.textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
