import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/item.dart';
import '../../models/item_location.dart';
import '../../models/item_removal.dart';
import '../../utils/id_format.dart';
import '../../services/item_location_service.dart';
import '../../services/item_service.dart';
import '../../services/removal_service.dart';
import '../../providers/household_provider.dart';

/// Result returned when the user chooses "Verschieben" in the RemovalDialog.
class MoveRequest {
  final int quantity;
  const MoveRequest(this.quantity);
}

/// A dialog for removing an item (temporarily or permanently).
class RemovalDialog extends StatefulWidget {
  final Item item;
  final VoidCallback? onCompleted;
  /// The cabinet/box context this dialog was opened from (for pre-selection).
  final String? sourceCabinetId;
  final String? sourceBoxId;

  const RemovalDialog({
    super.key,
    required this.item,
    this.onCompleted,
    this.sourceCabinetId,
    this.sourceBoxId,
  });

  @override
  State<RemovalDialog> createState() => _RemovalDialogState();
}

class _RemovalDialogState extends State<RemovalDialog> {
  final _removalService = RemovalService();
  final _itemService = ItemService();
  final _locationService = ItemLocationService();
  final _quantityController = TextEditingController(text: '1');

  late int _quantity;
  int _availableQuantity = 1;
  bool _isSubmitting = false;
  bool _loadingAvailable = true;

  List<ItemLocation> _locations = [];
  ItemLocation? _selectedLocation;

  @override
  void initState() {
    super.initState();
    _availableQuantity = widget.item.quantity;
    _quantity = 1;
    _loadAvailable();
  }

  Future<void> _loadAvailable() async {
    try {
      final locations = await _locationService.getLocations(widget.item.id);
      if (!mounted) return;

      // Pre-select the location matching the source context
      ItemLocation? selected;
      if (locations.isNotEmpty) {
        final hasSource =
            widget.sourceCabinetId != null || widget.sourceBoxId != null;
        final srcCabinet =
            hasSource ? widget.sourceCabinetId : widget.item.cabinetId;
        final srcBox = hasSource ? widget.sourceBoxId : widget.item.boxId;
        selected = locations
                .where((l) => l.matchesLocation(
                      cabinetId: srcCabinet,
                      boxId: srcBox,
                    ))
                .firstOrNull ??
            locations.first;
      }

      setState(() {
        _locations = locations;
        _selectedLocation = selected;
      });
      await _updateAvailableForLocation();
    } catch (_) {
      if (mounted) setState(() => _loadingAvailable = false);
    }
  }

  Future<void> _updateAvailableForLocation() async {
    if (_selectedLocation == null) {
      if (mounted) setState(() => _loadingAvailable = false);
      return;
    }
    try {
      final out = await _removalService.getQuantityOutAtLocation(
        widget.item.id,
        cabinetId: _selectedLocation!.cabinetId,
        boxId: _selectedLocation!.boxId,
      );
      final locQty = _selectedLocation!.quantity;
      if (mounted) {
        setState(() {
          _availableQuantity = (locQty - out).clamp(0, locQty);
          _quantity = _availableQuantity.clamp(1, _availableQuantity);
          _quantityController.text = _quantity.toString();
          _loadingAvailable = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingAvailable = false);
    }
  }

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  void _adjustQuantity(int delta) {
    final newVal = (_quantity + delta).clamp(1, _availableQuantity);
    setState(() {
      _quantity = newVal;
      _quantityController.text = newVal.toString();
    });
  }

  void _onQuantityChanged(String value) {
    final parsed = int.tryParse(value);
    if (parsed != null) {
      setState(() {
        _quantity = parsed.clamp(1, _availableQuantity);
      });
    }
  }

  String _locationLabel(ItemLocation loc) {
    if (loc.cabinetId != null && loc.cabinetTitle != null) {
      final code = loc.cabinetContainerNumber != null
          ? containerAlphaCode(loc.cabinetContainerNumber!)
          : '';
      return '$code ${loc.cabinetTitle}';
    }
    if (loc.boxId != null && loc.boxTitle != null) {
      final code = loc.boxContainerNumber != null
          ? containerAlphaCode(loc.boxContainerNumber!)
          : '';
      return '$code ${loc.boxTitle}';
    }
    return AppLocalizations.of(context)!.locationLoose;
  }

  Future<void> _submit(RemovalType type) async {
    final l = AppLocalizations.of(context)!;
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;

    setState(() => _isSubmitting = true);

    // Use selected location exactly (null boxId means cabinet-only, don't fall back)
    final fromCabinetId = _selectedLocation != null
        ? _selectedLocation!.cabinetId
        : widget.item.cabinetId;
    final fromBoxId = _selectedLocation != null
        ? _selectedLocation!.boxId
        : widget.item.boxId;

    try {
      if (type == RemovalType.temporary) {
        await _removalService.temporaryRemove(
          widget.item.id,
          household.id,
          _quantity,
          fromBoxId: fromBoxId,
          fromCabinetId: fromCabinetId,
        );
      } else {
        if (_selectedLocation != null) {
          final hasRemaining = await _locationService.reduceAtLocation(
            _selectedLocation!.id,
            _quantity,
          );
          if (!hasRemaining) {
            await _itemService.deleteItem(widget.item.id);
          }
        } else {
          // Fallback for items without item_locations
          final newQuantity = widget.item.quantity - _quantity;
          if (newQuantity <= 0) {
            await _itemService.deleteItem(widget.item.id);
          } else {
            await _locationService.adjustPrimaryQuantity(widget.item.id, -_quantity);
          }
        }
      }

      if (mounted) {
        Navigator.of(context).pop();
        widget.onCompleted?.call();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.errorRemoving)),
        );
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _requestMove() {
    Navigator.of(context).pop(MoveRequest(_quantity));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final canSubmit = !_isSubmitting && !_loadingAvailable && _availableQuantity > 0;

    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text(l.removeItemTitle)),
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Prominent item name
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                widget.item.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 20),

            // Quantity stepper
            if (_loadingAvailable)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: LinearProgressIndicator(),
              )
            else if (_availableQuantity <= 0)
              Text(
                l.noneAvailableAlreadyRemoved,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.error,
                ),
              )
            else ...[
              Text(
                l.quantityAvailable(_availableQuantity),
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  IconButton.outlined(
                    onPressed: _quantity > 1 ? () => _adjustQuantity(-1) : null,
                    icon: const Icon(Icons.remove),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _quantityController,
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      onChanged: _onQuantityChanged,
                      decoration: const InputDecoration(
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    onPressed: _quantity < _availableQuantity
                        ? () => _adjustQuantity(1)
                        : null,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
            ],

            // Source location picker (only if multiple locations)
            if (_locations.length > 1) ...[
              const SizedBox(height: 16),
              Text(
                l.selectSourceLocation,
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _selectedLocation?.id,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                items: _locations.map((loc) {
                  return DropdownMenuItem(
                    value: loc.id,
                    child: Text(
                      '${_locationLabel(loc)} (${loc.quantity}×)',
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: _isSubmitting
                    ? null
                    : (id) {
                        setState(() {
                          _selectedLocation =
                              _locations.where((l) => l.id == id).first;
                          _loadingAvailable = true;
                        });
                        _updateAvailableForLocation();
                      },
              ),
            ],

            const SizedBox(height: 20),

            // Row: Dauerhaft (left) | Verschieben (right)
            Row(
              children: [
                // Permanent: slide to confirm (left)
                Expanded(
                  child: _SlideToConfirm(
                    enabled: canSubmit,
                    label: l.removePermanent,
                    onConfirmed: () => _submit(RemovalType.permanent),
                  ),
                ),
                const SizedBox(width: 12),
                // Verschieben button (right)
                Expanded(
                  child: FilledButton.icon(
                    onPressed: canSubmit ? _requestMove : null,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      backgroundColor: colorScheme.tertiary,
                      foregroundColor: colorScheme.onTertiary,
                    ),
                    icon: const Icon(Icons.drive_file_move_outline, size: 18),
                    label: Text(l.moveItem),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Temporär button (full width below)
            FilledButton(
              onPressed: canSubmit ? () => _submit(RemovalType.temporary) : null,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                backgroundColor: Colors.amber.shade700,
                foregroundColor: Colors.white,
              ),
              child: _isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l.removeTemporary),
            ),
          ],
        ),
      ),
      actions: const [],
    );
  }
}

/// A slide-to-confirm widget (like iOS "slide to power off" / accept call).
class _SlideToConfirm extends StatefulWidget {
  final bool enabled;
  final String label;
  final VoidCallback onConfirmed;

  const _SlideToConfirm({
    required this.enabled,
    required this.label,
    required this.onConfirmed,
  });

  @override
  State<_SlideToConfirm> createState() => _SlideToConfirmState();
}

class _SlideToConfirmState extends State<_SlideToConfirm> {
  double _dragExtent = 0;
  bool _confirmed = false;
  final _trackKey = GlobalKey();
  double? _trackWidth;

  static const double _thumbSize = 40;
  static const double _trackHeight = 48;

  double get _maxDrag =>
      (_trackWidth ?? 200) - _thumbSize - 8;

  double get _progress =>
      _maxDrag > 0 ? (_dragExtent / _maxDrag).clamp(0.0, 1.0) : 0.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  void _measure() {
    final box = _trackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize) {
      final w = box.size.width;
      if (w != _trackWidth) {
        setState(() => _trackWidth = w);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final enabled = widget.enabled && !_confirmed;
    final progress = _progress;

    return Container(
      key: _trackKey,
      height: _trackHeight,
      decoration: BoxDecoration(
        color: enabled
            ? Color.lerp(
                colorScheme.errorContainer.withValues(alpha: 0.4),
                colorScheme.error,
                progress,
              )
            : colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(_trackHeight / 2),
      ),
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          // Label (fades out as thumb slides)
          Center(
            child: Opacity(
              opacity: enabled ? (1.0 - progress * 1.5).clamp(0.0, 1.0) : 0.4,
              child: Padding(
                padding: const EdgeInsets.only(left: _thumbSize),
                child: Text(
                  widget.label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: enabled
                        ? colorScheme.onErrorContainer
                        : colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
          // Draggable thumb
          Positioned(
            left: 4 + _dragExtent,
            child: GestureDetector(
              onHorizontalDragUpdate: enabled
                  ? (details) {
                      _measure();
                      setState(() {
                        _dragExtent = (_dragExtent + details.delta.dx)
                            .clamp(0.0, _maxDrag);
                      });
                    }
                  : null,
              onHorizontalDragEnd: enabled
                  ? (details) {
                      if (_dragExtent >= _maxDrag * 0.85) {
                        setState(() => _confirmed = true);
                        widget.onConfirmed();
                      } else {
                        setState(() => _dragExtent = 0);
                      }
                    }
                  : null,
              child: Container(
                width: _thumbSize,
                height: _thumbSize - 6,
                decoration: BoxDecoration(
                  color: enabled ? colorScheme.error : colorScheme.outline,
                  borderRadius:
                      BorderRadius.circular((_thumbSize - 6) / 2),
                ),
                child: Icon(
                  _confirmed ? Icons.check : Icons.chevron_right,
                  color: colorScheme.onError,
                  size: 24,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
