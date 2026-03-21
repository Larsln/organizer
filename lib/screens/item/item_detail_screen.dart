import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/item.dart';
import '../../utils/id_format.dart';
import '../../providers/household_provider.dart';
import '../../services/item_service.dart';
import '../../services/removal_service.dart';
import '../../widgets/qr_code_widget.dart';
import '../../widgets/qr_print_page.dart';
import '../removal/removal_dialog.dart';
import '../removal/return_dialog.dart';
import 'correct_quantity_dialog.dart';
import 'move_item_dialog.dart';
import 'package:organizer/l10n/app_localizations.dart';

class ItemDetailScreen extends StatefulWidget {
  final String itemId;

  const ItemDetailScreen({super.key, required this.itemId});

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  final _itemService = ItemService();
  final _removalService = RemovalService();
  Item? _item;
  int _quantityOut = 0;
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
      final results = await Future.wait([
        _itemService.getItem(widget.itemId),
        _removalService.getQuantityOut(widget.itemId),
      ]);
      if (mounted) {
        setState(() {
          _item = results[0] as Item;
          _quantityOut = results[1] as int;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = AppLocalizations.of(context)!.failedToLoadItemDetails;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _deleteItem() async {
    final l = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.deleteItem),
        content: Text(l.deleteItemConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(l.delete),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await _itemService.deleteItem(widget.itemId);
      if (mounted) {
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content:
                  Text(AppLocalizations.of(context)!.failedToDeleteItem)),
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
            child: Text(AppLocalizations.of(context)!.close),
          ),
          FilledButton.icon(
            onPressed: () =>
                QrPrintPage.printSingle(data: data, title: _item!.title),
            icon: const Icon(Icons.print, size: 18),
            label: const Text('Print'),
          ),
        ],
      ),
    );
  }

  void _showRemovalDialog() async {
    if (_item == null) return;
    final available = _item!.quantity - _quantityOut;

    if (available <= 0) {
      // All out — show return dialog
      try {
        final removals =
            await _removalService.getRemovalsByItem(_item!.id);
        final active = removals.where((r) => !r.isFullyReturned).toList();
        if (!mounted || active.isEmpty) return;
        showDialog(
          context: context,
          builder: (_) => ReturnDialog(
            itemTitle: _item!.title,
            removals: active,
            onCompleted: _loadItem,
          ),
        );
      } catch (_) {}
      return;
    }

    showDialog(
      context: context,
      builder: (_) => RemovalDialog(
        item: _item!,
        onCompleted: _loadItem,
      ),
    );
  }

  void _showMoveDialog() {
    if (_item == null) return;
    showDialog(
      context: context,
      builder: (_) => MoveItemDialog(
        item: _item!,
        onMoved: _loadItem,
      ),
    );
  }

  void _showCorrectQuantityDialog() {
    if (_item == null) return;
    showDialog(
      context: context,
      builder: (_) => CorrectQuantityDialog(
        item: _item!,
        onSaved: _loadItem,
      ),
    );
  }

  void _showAddQuantityDialog() {
    if (_item == null) return;
    final l = AppLocalizations.of(context)!;
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.addQuantityTitle),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          autofocus: true,
          decoration: InputDecoration(
            hintText: l.addQuantityHint,
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () async {
              final count = int.tryParse(controller.text);
              if (count == null || count <= 0) return;
              Navigator.of(ctx).pop();
              try {
                await _itemService.updateItem(
                  widget.itemId,
                  {'quantity': _item!.quantity + count},
                );
                if (mounted) {
                  _loadItem();
                }
              } catch (_) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Fehler beim Hinzufügen.')),
                  );
                }
              }
            },
            child: Text(l.add),
          ),
        ],
      ),
    );
  }

  Color _availabilityColor(ThemeData theme) {
    final item = _item;
    if (item == null || item.quantity == 0) return theme.colorScheme.primary;
    if (_quantityOut >= item.quantity) return theme.colorScheme.error;
    if (_quantityOut > 0) return Colors.orange.shade700;
    return Colors.green.shade700;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final item = _item;
    final theme = Theme.of(context);
    final accentColor = _availabilityColor(theme);

    return Scaffold(
      appBar: AppBar(
        title: Text(item?.title ?? l.itemFallbackTitle),
        backgroundColor: item != null ? accentColor.withAlpha(30) : null,
        actions: [
          if (item != null) ...[
            IconButton(
              icon: const Icon(Icons.drive_file_move_outline),
              tooltip: l.moveItem,
              onPressed: _showMoveDialog,
            ),
            PopupMenuButton<String>(
              onSelected: (value) async {
                if (value == 'edit') {
                  await context.push('/items/${widget.itemId}/edit');
                  _loadItem();
                }
                if (value == 'correct') _showCorrectQuantityDialog();
                if (value == 'code') _showCodeDialog();
                if (value == 'delete') _deleteItem();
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
                  value: 'correct',
                  child: ListTile(
                    leading: const Icon(Icons.tune),
                    title: Text(l.correctQuantity),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuItem(
                  value: 'code',
                  child: ListTile(
                    leading: Icon(Icons.qr_code_2),
                    title: Text('Code anzeigen / drucken'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    leading:
                        const Icon(Icons.delete_outline, color: Colors.red),
                    title: Text(l.deleteItem,
                        style: const TextStyle(color: Colors.red)),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
      bottomNavigationBar: item == null
          ? null
          : SafeArea(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: _showAddQuantityDialog,
                        icon: const Icon(Icons.add),
                        label: Text(l.add),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: _quantityOut >= item.quantity
                          ? FilledButton.icon(
                              onPressed: _showRemovalDialog,
                              icon: const Icon(Icons.input),
                              label: Text(l.returnButton),
                            )
                          : FilledButton.icon(
                              onPressed: _showRemovalDialog,
                              icon: const Icon(Icons.output),
                              label: Text(l.removeItem),
                            ),
                    ),
                  ],
                ),
              ),
            ),
      body: _buildBody(accentColor),
    );
  }

  Widget _buildBody(Color accentColor) {
    final l = AppLocalizations.of(context)!;

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_error!,
                style: TextStyle(
                    color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: 16),
            FilledButton(onPressed: _loadItem, child: Text(l.retry)),
          ],
        ),
      );
    }

    final item = _item!;
    final theme = Theme.of(context);
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    final available = item.quantity - _quantityOut;

    return RefreshIndicator(
      onRefresh: _loadItem,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          // Photo header
          _PhotoHeader(
            itemId: item.id,
            householdId: household?.id,
            accentColor: accentColor,
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Info card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Title + item number
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                item.title,
                                style: theme.textTheme.headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.secondaryContainer,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                toAlphaCode(item.itemNumber),
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color:
                                      theme.colorScheme.onSecondaryContainer,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),

                        // Categories
                        if (item.tags.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: item.tags
                                .map((cat) => Chip(
                                      label: Text(cat),
                                      materialTapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      visualDensity: VisualDensity.compact,
                                    ))
                                .toList(),
                          ),
                        ],

                        // Description
                        if (item.description != null &&
                            item.description!.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(item.description!,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              )),
                        ],

                        const Divider(height: 24),

                        // Quantity row — available / total
                        Row(
                          children: [
                            Icon(Icons.inventory_2_outlined,
                                size: 18, color: accentColor),
                            const SizedBox(width: 8),
                            Text(
                              l.quantityDetailLabel,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              l.quantityAvailableOf(available, item.quantity),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: accentColor,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-width swipeable photo header. Shows first photo large; falls back to
/// a colored placeholder icon when the item has no photos.
class _PhotoHeader extends StatefulWidget {
  final String itemId;
  final String? householdId;
  final Color accentColor;

  const _PhotoHeader({
    required this.itemId,
    required this.householdId,
    required this.accentColor,
  });

  @override
  State<_PhotoHeader> createState() => _PhotoHeaderState();
}

class _PhotoHeaderState extends State<_PhotoHeader> {
  final _supabase = Supabase.instance.client;
  List<String> _urls = [];
  bool _loaded = false;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await _supabase
          .from('item_photos')
          .select('storage_path')
          .eq('item_id', widget.itemId)
          .order('created_at');
      final urls = (rows as List)
          .map((r) => _supabase.storage
              .from('item-photos')
              .getPublicUrl(r['storage_path'] as String))
          .toList();
      if (mounted) setState(() { _urls = urls; _loaded = true; });
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    const height = 240.0;

    if (!_loaded) {
      return SizedBox(
        height: height,
        child: ColoredBox(
          color: widget.accentColor.withAlpha(25),
          child: const Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (_urls.isEmpty) {
      return Container(
        height: height,
        color: widget.accentColor.withAlpha(25),
        child: Center(
          child: Icon(
            Icons.inventory_2_outlined,
            size: 72,
            color: widget.accentColor.withAlpha(100),
          ),
        ),
      );
    }

    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            itemCount: _urls.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, i) => Image.network(
              _urls[i],
              fit: BoxFit.cover,
              errorBuilder: (_, __, e) => Container(
                color: widget.accentColor.withAlpha(25),
                child: const Icon(Icons.broken_image, size: 48),
              ),
            ),
          ),
          // Bottom gradient for dot indicators
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              height: 60,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withAlpha(90),
                  ],
                ),
              ),
            ),
          ),
          // Page dots
          if (_urls.length > 1)
            Positioned(
              bottom: 10,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  _urls.length,
                  (i) => AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: _page == i ? 16 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: _page == i
                          ? Colors.white
                          : Colors.white.withAlpha(120),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
