import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../../models/item_removal.dart';
import '../../services/removal_service.dart';

/// A dialog for returning previously removed items.
///
/// Accepts one or more active removals for the same item and shows the
/// combined total quantity out. On submit it distributes the return across
/// the underlying removal records.
class ReturnDialog extends StatefulWidget {
  final String itemTitle;
  final List<ItemRemoval> removals;
  final VoidCallback? onCompleted;

  const ReturnDialog({
    super.key,
    required this.itemTitle,
    required this.removals,
    this.onCompleted,
  });

  @override
  State<ReturnDialog> createState() => _ReturnDialogState();
}

class _ReturnDialogState extends State<ReturnDialog> {
  final _removalService = RemovalService();
  final _quantityController = TextEditingController();
  late int _quantity;
  bool _isSubmitting = false;

  int get _totalOut =>
      widget.removals.fold<int>(0, (sum, r) => sum + r.quantityOut);

  @override
  void initState() {
    super.initState();
    _quantity = _totalOut;
    _quantityController.text = _quantity.toString();
  }

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  void _adjustQuantity(int delta) {
    final newVal = (_quantity + delta).clamp(1, _totalOut);
    setState(() {
      _quantity = newVal;
      _quantityController.text = newVal.toString();
    });
  }

  void _onQuantityChanged(String value) {
    final parsed = int.tryParse(value);
    if (parsed != null) {
      setState(() => _quantity = parsed.clamp(1, _totalOut));
    }
  }

  Future<void> _submit() async {
    final l = AppLocalizations.of(context)!;
    setState(() => _isSubmitting = true);

    try {
      // Distribute the return across removals (oldest first)
      var remaining = _quantity;
      final sorted = List<ItemRemoval>.from(widget.removals)
        ..sort((a, b) => a.removedAt.compareTo(b.removedAt));

      for (final removal in sorted) {
        if (remaining <= 0) break;
        final canReturn = removal.quantityOut;
        final toReturn = remaining < canReturn ? remaining : canReturn;
        final totalReturned = (removal.quantityReturned ?? 0) + toReturn;
        await _removalService.returnItem(
          removal.id,
          totalReturned,
          removal.quantityRemoved,
        );
        remaining -= toReturn;
      }

      if (mounted) {
        Navigator.of(context).pop();
        widget.onCompleted?.call();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.failedToReturnItem)),
        );
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text(l.returnItemTitle)),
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
                widget.itemTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 20),

            // Currently out info
            Text(
              l.currentlyOut(_totalOut),
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 8),

            // Quantity stepper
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
                  onPressed:
                      _quantity < _totalOut ? () => _adjustQuantity(1) : null,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Return button
            FilledButton(
              onPressed: _isSubmitting ? null : _submit,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: _isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l.returnButton),
            ),
          ],
        ),
      ),
      actions: const [],
    );
  }
}
