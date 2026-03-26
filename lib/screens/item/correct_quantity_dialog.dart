import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models/item.dart';
import '../../services/item_location_service.dart';
import '../../services/removal_service.dart';

/// Dialog for correcting the available (x) and total (y) quantity of an item.
///
/// Both steppers are independent. The only constraint is x ≤ y and y ≥ 1.
/// On save:
/// - item.quantity is set to y
/// - if x == y (all available), all active temporary removals are cleared
class CorrectQuantityDialog extends StatefulWidget {
  final Item item;
  final VoidCallback? onSaved;

  const CorrectQuantityDialog({
    super.key,
    required this.item,
    this.onSaved,
  });

  @override
  State<CorrectQuantityDialog> createState() => _CorrectQuantityDialogState();
}

class _CorrectQuantityDialogState extends State<CorrectQuantityDialog> {
  final _removalService = RemovalService();
  final _locationService = ItemLocationService();

  int _total = 0;
  int _available = 0;
  bool _loading = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _total = widget.item.quantity;
    _loadAvailable();
  }

  Future<void> _loadAvailable() async {
    try {
      final out = await _removalService.getQuantityOut(widget.item.id);
      if (mounted) {
        setState(() {
          _available = (_total - out).clamp(0, _total);
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _available = _total;
          _loading = false;
        });
      }
    }
  }

  void _adjustTotal(int delta) {
    final newTotal = (_total + delta).clamp(1, 9999);
    setState(() {
      _total = newTotal;
      // keep available ≤ total
      if (_available > newTotal) _available = newTotal;
    });
  }

  void _adjustAvailable(int delta) {
    final newAvail = (_available + delta).clamp(0, _total);
    setState(() => _available = newAvail);
  }

  Future<void> _save() async {
    setState(() => _submitting = true);
    try {
      final delta = _total - widget.item.quantity;
      if (delta != 0) {
        await _locationService.adjustPrimaryQuantity(widget.item.id, delta);
      }
      if (_available == _total) {
        // all items are present → clear any outstanding removals
        await _removalService.returnAllActiveForItem(widget.item.id);
      }
      if (mounted) {
        Navigator.of(context).pop();
        widget.onSaved?.call();
      }
    } catch (_) {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text(l.correctQuantity)),
          IconButton(
            icon: const Icon(Icons.close),
            visualDensity: VisualDensity.compact,
            onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          ),
        ],
      ),
      content: _loading
          ? const SizedBox(
              height: 60,
              child: Center(child: CircularProgressIndicator()),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.item.title,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 24),
                _QuantityRow(
                  label: l.labelAvailable,
                  value: _available,
                  onDecrement: _available > 0 ? () => _adjustAvailable(-1) : null,
                  onIncrement:
                      _available < _total ? () => _adjustAvailable(1) : null,
                ),
                const SizedBox(height: 16),
                _QuantityRow(
                  label: l.labelTotal,
                  value: _total,
                  onDecrement: _total > 1 ? () => _adjustTotal(-1) : null,
                  onIncrement: () => _adjustTotal(1),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _submitting ? null : _save,
                    child: _submitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(l.save),
                  ),
                ),
              ],
            ),
      actions: const [],
    );
  }
}

class _QuantityRow extends StatelessWidget {
  final String label;
  final int value;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;

  const _QuantityRow({
    required this.label,
    required this.value,
    this.onDecrement,
    this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        SizedBox(
          width: 90,
          child: Text(label, style: theme.textTheme.labelLarge),
        ),
        IconButton.outlined(
          onPressed: onDecrement,
          icon: const Icon(Icons.remove),
          visualDensity: VisualDensity.compact,
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 48,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.outlined(
          onPressed: onIncrement,
          icon: const Icon(Icons.add),
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }
}
