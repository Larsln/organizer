import 'package:flutter/material.dart';

import '../models/box.dart';
import '../models/box_removal.dart';
import '../models/cabinet.dart';
import '../utils/id_format.dart';
import '../models/item.dart';
import '../screens/removal/box_removal_dialog.dart';
import '../screens/removal/box_return_dialog.dart';
import '../screens/removal/removal_dialog.dart';
import '../services/box_removal_service.dart';
import '../services/removal_service.dart';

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
  final Color? accentColor;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget? trailingButton;

  const _EntityCardBase({
    required this.title,
    this.subtitle,
    required this.number,
    this.accentColor,
    this.onTap,
    this.onLongPress,
    this.trailingButton,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = accentColor ?? theme.colorScheme.primary;

    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 1,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Row(
          children: [
            // Colored accent bar
            Container(width: 4, height: 64, color: accent),
            const SizedBox(width: 10),
            // Number pill badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: accent.withValues(alpha: 0.4), width: 1.5),
              ),
              child: Text(
                number,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 12),
            // Title and subtitle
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
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            // Trailing: action button or chevron
            if (trailingButton != null)
              trailingButton!
            else ...[
              const Icon(Icons.chevron_right, size: 20),
              const SizedBox(width: 8),
            ],
          ],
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

  const CabinetCard({
    super.key,
    required this.cabinet,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return _EntityCardBase(
      title: cabinet.title,
      subtitle: cabinet.location ?? cabinet.description,
      number: containerAlphaCode(cabinet.containerNumber),
      accentColor: Colors.green.shade600,
      onTap: onTap,
      onLongPress: onLongPress,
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

  const BoxCard({
    super.key,
    required this.box,
    this.onTap,
    this.onLongPress,
    this.onChanged,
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

  Color _trafficLight(BuildContext context) {
    if (_loading) return Theme.of(context).colorScheme.secondary;
    return _activeRemoval != null ? Colors.red.shade600 : Colors.green.shade600;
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

  @override
  Widget build(BuildContext context) {
    return _EntityCardBase(
      title: widget.box.title,
      subtitle: widget.box.category ?? widget.box.description,
      number: containerAlphaCode(widget.box.containerNumber),
      accentColor: _trafficLight(context),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      trailingButton: IconButton(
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
  final VoidCallback? onRemoved;

  const ItemCard({
    super.key,
    required this.item,
    this.onTap,
    this.onRemoved,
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
      final out = await _removalService.getQuantityOut(widget.item.id);
      if (mounted) {
        setState(() {
          _availableQuantity =
              (widget.item.quantity - out).clamp(0, widget.item.quantity);
          _loadingAvailable = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingAvailable = false);
    }
  }

  void _openRemovalDialog() {
    showDialog(
      context: context,
      builder: (_) => RemovalDialog(
        item: widget.item,
        onCompleted: widget.onRemoved,
      ),
    );
  }

  Color _trafficLight(BuildContext context) {
    if (_loadingAvailable) return Theme.of(context).colorScheme.primary;
    if (_availableQuantity == 0) return Colors.red.shade600;
    if (_availableQuantity >= widget.item.quantity) return Colors.green.shade600;
    return Colors.orange.shade600;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = _trafficLight(context);
    final quantityText = _loadingAvailable
        ? '…/${widget.item.quantity}'
        : '$_availableQuantity/${widget.item.quantity}';

    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 1,
      child: Row(
        children: [
          // Colored accent bar
          Container(width: 4, height: 64, color: accent),
          const SizedBox(width: 10),
          // ID pill badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: accent.withValues(alpha: 0.4), width: 1.5),
            ),
            child: Text(
              toAlphaCode(widget.item.itemNumber),
              style: theme.textTheme.labelMedium?.copyWith(
                color: accent,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Tappable centre: title + available/total
          Expanded(
            child: InkWell(
              onTap: widget.onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.item.title,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      quantityText,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Remove button
          IconButton(
            icon: const Icon(Icons.output),
            onPressed: _openRemovalDialog,
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}
