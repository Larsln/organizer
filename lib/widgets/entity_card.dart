import 'package:flutter/material.dart';

import '../models/box.dart';
import '../models/box_removal.dart';
import '../models/cabinet.dart';
import '../utils/id_format.dart';
import '../models/item.dart';
import '../screens/removal/box_removal_dialog.dart';
import '../screens/removal/box_return_dialog.dart';
import '../screens/removal/removal_dialog.dart';
import '../screens/removal/return_dialog.dart';
import '../services/box_removal_service.dart';
import '../services/removal_service.dart';
import '../theme/app_theme.dart';
import 'code_badge.dart';

/// Base card layout shared by CabinetCard and BoxCard.
///
/// Colored accent bar + number pill on the left, title/subtitle in the centre,
/// and either a [trailingButton] or a chevron on the right.
/// The whole card is wrapped in an [InkWell] so [onTap] and [onLongPress]
/// work on the card body; a [trailingButton] (e.g. IconButton) captures its
/// own taps before the InkWell sees them.
class _EntityCardBase extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String number;
  final IconData icon;

  /// Colour of the entity type (cabinet, box, item).
  final Color typeColor;

  /// Storage status colour shown as a dot on the icon tile; null hides it.
  final Color? statusColor;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget? trailingButton;
  final bool selected;

  const _EntityCardBase({
    required this.title,
    this.subtitle,
    required this.number,
    required this.icon,
    required this.typeColor,
    this.statusColor,
    this.onTap,
    this.onLongPress,
    this.trailingButton,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      color: selected ? scheme.primaryContainer : null,
      shape: selected
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTheme.radius),
              side: BorderSide(color: scheme.primary, width: 1.5),
            )
          : null,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 68),
          child: Row(
            children: [
              const SizedBox(width: 12),
              // Type tile with status dot
              SizedBox(
                width: 46,
                height: 46,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: selected
                            ? scheme.primary
                            : typeColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        selected ? Icons.check : icon,
                        color: selected ? scheme.onPrimary : typeColor,
                        size: 22,
                      ),
                    ),
                    if (statusColor != null && !selected)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: statusColor,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: scheme.surfaceContainerLow,
                              width: 2.5,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // Title, code and subtitle
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          CodeBadge(code: number, color: typeColor),
                          if (subtitle != null && subtitle!.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                subtitle!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              // Trailing: action button or chevron
              if (trailingButton != null)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: trailingButton!,
                )
              else ...[
                Icon(Icons.chevron_right,
                    size: 20, color: scheme.onSurfaceVariant),
                const SizedBox(width: 12),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A card for displaying a cabinet. Always green (cabinets can't be removed).
class CabinetCard extends StatelessWidget {
  final Cabinet cabinet;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selected;

  const CabinetCard({
    super.key,
    required this.cabinet,
    this.onTap,
    this.onLongPress,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    return _EntityCardBase(
      title: cabinet.title,
      subtitle: cabinet.location.isNotEmpty ? cabinet.location : (cabinet.description.isNotEmpty ? cabinet.description : null),
      number: containerAlphaCode(cabinet.containerNumber),
      icon: Icons.kitchen_outlined,
      typeColor: OrganizerColors.of(context).cabinet,
      onTap: onTap,
      onLongPress: onLongPress,
      selected: selected,
    );
  }
}

/// A card for displaying a box.
/// Traffic-light accent (green = in place, red = taken out) and an
/// output/input action button on the right.
class BoxCard extends StatefulWidget {
  final ItemBox box;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onChanged;
  final bool selected;

  const BoxCard({
    super.key,
    required this.box,
    this.onTap,
    this.onLongPress,
    this.onChanged,
    this.selected = false,
  });

  @override
  State<BoxCard> createState() => _BoxCardState();
}

class _BoxCardState extends State<BoxCard> {
  final _boxRemovalService = BoxRemovalService();
  BoxRemoval? _activeRemoval;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  Future<void> _loadStatus() async {
    try {
      final removal =
          await _boxRemovalService.getActiveRemovalForBox(widget.box.id);
      if (mounted) {
        setState(() {
          _activeRemoval = removal;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Color? _statusColor(BuildContext context) {
    if (_loading || _isFree) return null;
    final colors = OrganizerColors.of(context);
    return _activeRemoval != null ? colors.out : colors.inPlace;
  }

  void _openAction() {
    if (_activeRemoval != null) {
      showDialog(
        context: context,
        builder: (_) => BoxReturnDialog(
          removal: _activeRemoval!,
          onCompleted: () {
            _loadStatus();
            widget.onChanged?.call();
          },
        ),
      );
    } else {
      showDialog(
        context: context,
        builder: (_) => BoxRemovalDialog(
          box: widget.box,
          onCompleted: () {
            _loadStatus();
            widget.onChanged?.call();
          },
        ),
      );
    }
  }

  bool get _isFree =>
      widget.box.cabinetId == null && widget.box.parentBoxId == null;

  @override
  Widget build(BuildContext context) {
    return _EntityCardBase(
      title: widget.box.title,
      subtitle: widget.box.categories.isNotEmpty ? widget.box.categories.join(', ') : (widget.box.description.isNotEmpty ? widget.box.description : null),
      number: containerAlphaCode(widget.box.containerNumber),
      icon: Icons.inventory_2_outlined,
      typeColor: OrganizerColors.of(context).box,
      statusColor: _statusColor(context),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      selected: widget.selected,
      trailingButton: widget.selected || _isFree
          ? null
          : IconButton(
              icon: Icon(_activeRemoval != null ? Icons.input : Icons.output),
              onPressed: _loading ? null : _openAction,
            ),
    );
  }
}

/// A card for displaying an item.
///
/// Shows the item number on the left, title + available/total quantity in the
/// centre (tappable via [onTap]), and a remove button on the right.
class ItemCard extends StatefulWidget {
  final Item item;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onRemoved;
  final bool selected;
  /// The cabinet/box context this card is displayed in (for distributed items).
  final String? sourceCabinetId;
  final String? sourceBoxId;

  const ItemCard({
    super.key,
    required this.item,
    this.onTap,
    this.onLongPress,
    this.onRemoved,
    this.selected = false,
    this.sourceCabinetId,
    this.sourceBoxId,
  });

  @override
  State<ItemCard> createState() => _ItemCardState();
}

class _ItemCardState extends State<ItemCard> {
  final _removalService = RemovalService();
  int _availableQuantity = 0;
  bool _loadingAvailable = true;

  @override
  void initState() {
    super.initState();
    _loadAvailable();
  }

  Future<void> _loadAvailable() async {
    try {
      final locQty = widget.item.locationQuantity;
      final int out;
      if (locQty != null &&
          (widget.sourceCabinetId != null || widget.sourceBoxId != null)) {
        out = await _removalService.getQuantityOutAtLocation(
          widget.item.id,
          cabinetId: widget.sourceCabinetId,
          boxId: widget.sourceBoxId,
        );
      } else {
        out = await _removalService.getQuantityOut(widget.item.id);
      }
      final baseQty = locQty ?? widget.item.quantity;
      if (mounted) {
        setState(() {
          _availableQuantity = (baseQty - out).clamp(0, baseQty);
          _loadingAvailable = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingAvailable = false);
    }
  }

  Future<void> _openRemovalDialog() async {
    if (_availableQuantity <= 0) {
      // All out — show return dialog
      try {
        final active =
            await _removalService.getActiveRemovalsForItem(widget.item.id);
        if (!mounted || active.isEmpty) return;

        showDialog(
          context: context,
          builder: (_) => ReturnDialog(
            item: widget.item,
            removals: active,
            onCompleted: () {
              _loadAvailable();
              widget.onRemoved?.call();
            },
          ),
        );
      } catch (_) {}
      return;
    }

    final removed = await RemovalSheet.show(
      context,
      item: widget.item,
      sourceCabinetId: widget.sourceCabinetId,
      sourceBoxId: widget.sourceBoxId,
    );
    if (removed && mounted) {
      _loadAvailable();
      widget.onRemoved?.call();
    }
  }

  bool get _isFree =>
      widget.item.cabinetId == null &&
      widget.item.boxId == null &&
      widget.sourceCabinetId == null &&
      widget.sourceBoxId == null;

  Color? _statusColor(BuildContext context) {
    if (_isFree || _loadingAvailable) return null;
    final colors = OrganizerColors.of(context);
    final baseQty = widget.item.locationQuantity ?? widget.item.quantity;
    if (_availableQuantity == 0) return colors.out;
    if (_availableQuantity >= baseQty) return colors.inPlace;
    return colors.warning;
  }

  @override
  Widget build(BuildContext context) {
    final displayQty = widget.item.locationQuantity ?? widget.item.quantity;
    final quantityText = _loadingAvailable
        ? '…/$displayQty'
        : '$_availableQuantity/$displayQty';

    return _EntityCardBase(
      title: widget.item.title,
      subtitle: quantityText,
      number: toAlphaCode(widget.item.itemNumber),
      icon: Icons.label_outline,
      typeColor: OrganizerColors.of(context).item,
      statusColor: _statusColor(context),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      selected: widget.selected,
      trailingButton: widget.selected || _isFree
          ? null
          : IconButton(
              icon: Icon(_availableQuantity <= 0 && !_loadingAvailable
                  ? Icons.input
                  : Icons.output),
              onPressed: _openRemovalDialog,
            ),
    );
  }
}
