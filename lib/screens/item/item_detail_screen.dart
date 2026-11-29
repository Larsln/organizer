import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/item.dart';
import '../../models/item_location.dart';
import '../../utils/id_format.dart';
import '../../providers/household_provider.dart';
import '../../services/item_location_service.dart';
import '../../services/item_service.dart';
import '../../services/removal_service.dart';
import '../../widgets/qr_code_widget.dart';
import '../../widgets/qr_print_page.dart';
import '../../widgets/entity_actions.dart';
import '../../widgets/move_sheet.dart';
import '../../widgets/brother_print_sheet.dart';
import '../../services/brother_print_service.dart';
import '../removal/removal_dialog.dart';
import '../removal/return_dialog.dart';
import 'correct_quantity_dialog.dart';
import 'package:organizer/l10n/app_localizations.dart';
import '../../theme/app_theme.dart';
import '../../widgets/code_badge.dart';

class ItemDetailScreen extends StatefulWidget {
  final String itemId;

  const ItemDetailScreen({super.key, required this.itemId});

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  final _itemService = ItemService();
  final _removalService = RemovalService();
  final _locationService = ItemLocationService();
  Item? _item;
  int _quantityOut = 0;
  List<ItemLocation> _locations = [];
  Map<String, int> _locationOut = {}; // locationId → quantity out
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
        _locationService.getLocations(widget.itemId),
      ]);
      final locations = results[2] as List<ItemLocation>;
      // Load per-location quantity out in parallel
      final outFutures = locations.map((loc) =>
          _removalService.getQuantityOutAtLocation(
            widget.itemId,
            cabinetId: loc.cabinetId,
            boxId: loc.boxId,
          ));
      final outValues = await Future.wait(outFutures);
      final locOut = <String, int>{};
      for (var i = 0; i < locations.length; i++) {
        locOut[locations[i].id] = outValues[i];
      }
      if (mounted) {
        setState(() {
          _item = results[0] as Item;
          _quantityOut = results[1] as int;
          _locations = locations;
          _locationOut = locOut;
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
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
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
        title: Text(AppLocalizations.of(context)!.dataMatrixCode),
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
          if (BrotherPrintService.isSupported) ...[
            TextButton(
              onPressed: () =>
                  QrPrintPage.printSingle(data: data, title: _item!.title),
              child: Text(AppLocalizations.of(context)!.brotherPdf),
            ),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(ctx).pop();
                BrotherPrintSheet.show(
                  context,
                  data: data,
                  code: toAlphaCode(_item!.itemNumber),
                  title: _item!.title,
                  isItem: true,
                );
              },
              icon: const Icon(Icons.print, size: 18),
              label: Text(AppLocalizations.of(context)!.brotherPrintLabel),
            ),
          ] else
            FilledButton.icon(
              onPressed: () =>
                  QrPrintPage.printSingle(data: data, title: _item!.title),
              icon: const Icon(Icons.print, size: 18),
              label: Text(AppLocalizations.of(context)!.print),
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
        final active =
            await _removalService.getActiveRemovalsForItem(_item!.id);
        if (!mounted || active.isEmpty) return;
        showDialog(
          context: context,
          builder: (_) => ReturnDialog(
            item: _item!,
            removals: active,
            onCompleted: _loadItem,
          ),
        );
      } catch (_) {}
      return;
    }

    final removed = await RemovalSheet.show(context, item: _item!);
    if (removed && mounted) _loadItem();
  }

  Future<void> _showMoveDialog({int? quantity}) async {
    if (_item == null) return;
    final available = _item!.quantity - _quantityOut;
    final moved = await moveItemWithSheet(
      context,
      _item!,
      initialQuantity: quantity,
      maxQuantity: available > 0 ? available : null,
    );
    if (moved && mounted) _loadItem();
  }

  void _printLabel() {
    if (_item == null) return;
    printEntityLabel(
      context,
      data: 'ORG:I:${_item!.itemNumber}',
      code: toAlphaCode(_item!.itemNumber),
      title: _item!.title,
      isItem: true,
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
                await _locationService.adjustPrimaryQuantity(
                  widget.itemId,
                  count,
                );
                if (mounted) {
                  _loadItem();
                }
              } catch (_) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(l.moveFailedGeneric)),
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
    if (_quantityOut > 0) return OrganizerColors.of(context).warning;
    return OrganizerColors.of(context).inPlace;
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
              icon: const Icon(Icons.print_outlined),
              tooltip: l.brotherPrintLabel,
              onPressed: _printLabel,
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
                    leading:
                        Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
                    title: Text(l.deleteItem,
                        style: TextStyle(color: Theme.of(context).colorScheme.error)),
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
          : DetailActionBar(
              secondary: FilledButton.tonalIcon(
                onPressed: _showMoveDialog,
                icon: const Icon(Icons.drive_file_move_outline),
                label: Text(l.moveItem, maxLines: 1, softWrap: false),
              ),
              primary: _quantityOut >= item.quantity
                  ? FilledButton.icon(
                      onPressed: _showRemovalDialog,
                      icon: const Icon(Icons.input),
                      label: Text(l.actionPutBack),
                    )
                  : FilledButton.icon(
                      onPressed: _showRemovalDialog,
                      icon: const Icon(Icons.output),
                      label: Text(l.actionTakeOut),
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
                            CodeBadge(
                              code: toAlphaCode(item.itemNumber),
                              color: OrganizerColors.of(context).item,
                              large: true,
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
                        if (item.description.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(item.description,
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
                            const SizedBox(width: 4),
                            IconButton(
                              onPressed: _showAddQuantityDialog,
                              icon: const Icon(Icons.add_circle_outline),
                              tooltip: l.addQuantityTitle,
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              // Locations card (only when item is distributed)
              if (_locations.isNotEmpty) ...[
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.place_outlined,
                                size: 18, color: accentColor),
                            const SizedBox(width: 8),
                            Text(
                              l.itemLocationsTitle,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ..._locations.map((loc) {
                          final String locationName;
                          final String? code;
                          final IconData icon;
                          String? route;
                          if (loc.cabinetId != null &&
                              loc.cabinetTitle != null) {
                            code = loc.cabinetContainerNumber != null
                                ? containerAlphaCode(
                                    loc.cabinetContainerNumber!)
                                : null;
                            locationName = loc.cabinetTitle!;
                            icon = Icons.kitchen;
                            route = '/cabinets/${loc.cabinetId}';
                          } else if (loc.boxId != null &&
                              loc.boxTitle != null) {
                            code = loc.boxContainerNumber != null
                                ? containerAlphaCode(
                                    loc.boxContainerNumber!)
                                : null;
                            locationName = loc.boxTitle!;
                            icon = Icons.inventory_2;
                            route = '/boxes/${loc.boxId}';
                          } else {
                            code = null;
                            locationName = l.locationLoose;
                            icon = Icons.help_outline;
                          }

                          final out = _locationOut[loc.id] ?? 0;
                          final locAvailable =
                              (loc.quantity - out).clamp(0, loc.quantity);
                          final Color locColor;
                          if (locAvailable == 0) {
                            locColor = OrganizerColors.of(context).out;
                          } else if (locAvailable >= loc.quantity) {
                            locColor = OrganizerColors.of(context).inPlace;
                          } else {
                            locColor = OrganizerColors.of(context).warning;
                          }

                          return InkWell(
                            onTap: route != null
                                ? () async {
                                    await context.push(route!);
                                    _loadItem();
                                  }
                                : null,
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  vertical: 6, horizontal: 4),
                              child: Row(
                                children: [
                                  Icon(icon,
                                      size: 16,
                                      color: locColor),
                                  const SizedBox(width: 8),
                                  if (code != null) ...[
                                    Container(
                                      padding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2),
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme
                                            .secondaryContainer,
                                        borderRadius:
                                            BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        code,
                                        style: theme
                                            .textTheme.labelSmall
                                            ?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: theme.colorScheme
                                              .onSecondaryContainer,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Expanded(
                                    child: Text(locationName,
                                        style: theme
                                            .textTheme.bodyMedium),
                                  ),
                                  Text(
                                    '$locAvailable/${loc.quantity}',
                                    style: theme.textTheme.titleSmall
                                        ?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: locColor,
                                    ),
                                  ),
                                  if (route != null) ...[
                                    const SizedBox(width: 4),
                                    Icon(Icons.chevron_right,
                                        size: 16,
                                        color: theme.colorScheme
                                            .onSurfaceVariant),
                                  ],
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
              ],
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
