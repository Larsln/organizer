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
import '../../widgets/qr_code_widget.dart';
import '../../widgets/qr_print_page.dart';
import '../../widgets/entity_actions.dart';
import '../../widgets/item_sections.dart';
import '../../widgets/quick_add_sheet.dart';
import '../../widgets/move_sheet.dart';
import '../../services/cabinet_service.dart';
import '../../widgets/brother_print_sheet.dart';
import '../../services/brother_print_service.dart';
import 'package:organizer/l10n/app_localizations.dart';
import '../../theme/app_theme.dart';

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
  ({String label, String route})? _place;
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
      final place = await _loadPlace(results[0] as ItemBox);

      if (mounted) {
        setState(() {
          _box = results[0] as ItemBox;
          _childBoxes = results[1] as List<ItemBox>;
          _items = items;
          _activeRemoval = results[3] as BoxRemoval?;
          _place = place;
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

  /// Where this box stands: its cabinet or the box it sits in.
  Future<({String label, String route})?> _loadPlace(ItemBox box) async {
    try {
      if (box.cabinetId != null) {
        final c = await CabinetService().getCabinet(box.cabinetId!);
        return (
          label: '${containerAlphaCode(c.containerNumber)} · ${c.title}',
          route: '/cabinets/${c.id}',
        );
      }
      if (box.parentBoxId != null) {
        final b = await _boxService.getBox(box.parentBoxId!);
        return (
          label: '${containerAlphaCode(b.containerNumber)} · ${b.title}',
          route: '/boxes/${b.id}',
        );
      }
    } catch (_) {
      // The place is extra information; the box itself still loads.
    }
    return null;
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
          if (BrotherPrintService.isSupported) ...[
            TextButton(
              onPressed: () =>
                  QrPrintPage.printSingle(data: data, title: _box!.title),
              child: Text(AppLocalizations.of(context)!.brotherPdf),
            ),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(ctx).pop();
                BrotherPrintSheet.show(
                  context,
                  data: data,
                  code: containerAlphaCode(_box!.containerNumber),
                  title: _box!.title,
                );
              },
              icon: const Icon(Icons.print, size: 18),
              label: Text(AppLocalizations.of(context)!.brotherPrintLabel),
            ),
          ] else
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

  void _showBoxCardMenu(ItemBox childBox) => showBoxActions(
        context,
        childBox,
        onChanged: _loadData,
        onDelete: () => _deleteChildBox(childBox),
      );

  Future<void> _move() async {
    if (_box == null) return;
    if (await moveBoxWithSheet(context, _box!) && mounted) _loadData();
  }

  void _printLabel() {
    if (_box == null) return;
    printEntityLabel(
      context,
      data: 'ORG:B:${_box!.containerNumber}',
      code: containerAlphaCode(_box!.containerNumber),
      title: _box!.title,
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

  /// Items are added in a row with the quick dialog; boxes and items that
  /// need more than a name go through their form.
  void _showAddMenu() {
    final l = AppLocalizations.of(context)!;
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;

    Future<void> openForm(String route) async {
      await context.push(route);
      if (mounted) _loadData();
    }

    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.sell_outlined),
              title: Text(l.quickAddItems),
              onTap: () async {
                Navigator.of(ctx).pop();
                final added = await QuickAddSheet.show(
                  context,
                  householdId: household.id,
                  placeName: _box?.title ?? '',
                  boxId: widget.boxId,
                  onMoreDetails: () => openForm('/items/create?boxId=${widget.boxId}'),
                );
                if (added && mounted) _loadData();
              },
            ),
            ListTile(
              leading: const Icon(Icons.inventory_2_outlined),
              title: Text(l.createBox),
              onTap: () {
                Navigator.of(ctx).pop();
                openForm('/boxes/create?parentBoxId=${widget.boxId}');
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(_box?.title ?? l.boxFallbackTitle),
        actions: [
          if (_box != null)
            IconButton(
              icon: const Icon(Icons.print_outlined),
              tooltip: l.brotherPrintLabel,
              onPressed: _printLabel,
            ),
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
      bottomNavigationBar: _box == null
          ? null
          : DetailActionBar(
              secondary: FilledButton.tonalIcon(
                onPressed: _move,
                icon: const Icon(Icons.drive_file_move_outline),
                label: Text(l.moveItem, maxLines: 1, softWrap: false),
              ),
              primary: _activeRemoval == null
                  ? FilledButton.icon(
                      onPressed: _showBoxRemovalDialog,
                      icon: const Icon(Icons.output),
                      label: Text(l.actionTakeOut),
                    )
                  : FilledButton.icon(
                      onPressed: _showBoxReturnDialog,
                      icon: const Icon(Icons.input),
                      label: Text(l.actionPutBack),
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
            FilledButton(onPressed: _loadData, child: Text(l.retry)),
          ],
        ),
      );
    }

    final box = _box!;
    final theme = Theme.of(context);
    final accentColor = _parseColor(box.color) ?? OrganizerColors.of(context).box;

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
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(Icons.inventory_2_outlined,
                            color: accentColor, size: 28),
                      ),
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
                  const SizedBox(height: 12),
                  _PlaceRow(
                    label: _place?.label ?? l.locationLoose,
                    onOpen: _place == null
                        ? null
                        : () async {
                            await context.push(_place!.route);
                            _loadData();
                          },
                    onMove: _move,
                  ),
                  if (_activeRemoval != null) ...[
                    const SizedBox(height: 12),
                    Chip(
                      avatar: const Icon(Icons.output, size: 16),
                      label: Text(l.boxIsOut),
                      backgroundColor: Theme.of(context).colorScheme.errorContainer,
                      side: BorderSide(color: Theme.of(context).colorScheme.error),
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

          const SizedBox(height: 24),
          SectionHeader(
            title: l.contentsTitle,
            action: l.contentsAdd,
            onAction: _showAddMenu,
          ),
          if (_childBoxes.isEmpty && _items.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
              child: Text(
                l.contentsEmpty,
                style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Text(
                l.contentsSummary(_childBoxes.length, _items.length),
                style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
          // Boxes first, then items: one list for everything that is inside.
          for (final box in _childBoxes)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: BoxCard(
                box: box,
                onTap: () async {
                  await context.push('/boxes/${box.id}');
                  _loadData();
                },
                onLongPress: () => _showBoxCardMenu(box),
                onChanged: _loadData,
              ),
            ),
          for (final item in _items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ItemCard(
                item: item,
                sourceBoxId: widget.boxId,
                onTap: () async {
                  await context.push('/items/${item.id}');
                  _loadData();
                },
                onLongPress: () =>
                    showItemActions(context, item, onChanged: _loadData),
                onRemoved: _loadData,
              ),
            ),
        ],
      ),
    );
  }
}

/// Shows where a box stands; tap to go there, or move it somewhere else.
class _PlaceRow extends StatelessWidget {
  final String label;
  final VoidCallback? onOpen;
  final VoidCallback onMove;

  const _PlaceRow({required this.label, this.onOpen, required this.onMove});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen ?? onMove,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(Icons.place_outlined,
                  size: 20, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 10),
              Expanded(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium),
              ),
              if (onOpen != null)
                Icon(Icons.chevron_right,
                    size: 20, color: theme.colorScheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
