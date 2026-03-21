import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/item.dart';
import '../../models/item_removal.dart';
import '../../services/item_service.dart';
import '../../services/removal_service.dart' hide RemovalType;
import '../../providers/household_provider.dart';

/// A dialog for removing an item (temporarily or permanently).
class RemovalDialog extends StatefulWidget {
  final Item item;
  final VoidCallback? onCompleted;

  const RemovalDialog({
    super.key,
    required this.item,
    this.onCompleted,
  });

  @override
  State<RemovalDialog> createState() => _RemovalDialogState();
}

class _RemovalDialogState extends State<RemovalDialog> {
  final _removalService = RemovalService();
  final _itemService = ItemService();
  final _quantityController = TextEditingController(text: '1');

  late int _quantity;
  int _availableQuantity = 1;
  bool _isSubmitting = false;
  bool _loadingAvailable = true;

  @override
  void initState() {
    super.initState();
    _availableQuantity = widget.item.quantity;
    _quantity = 1;
    _loadAvailable();
  }

  Future<void> _loadAvailable() async {
    try {
      final out = await _removalService.getQuantityOut(widget.item.id);
      if (mounted) {
        setState(() {
          _availableQuantity =
              (widget.item.quantity - out).clamp(0, widget.item.quantity);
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

  Future<void> _submit(RemovalType type) async {
    final l = AppLocalizations.of(context)!;
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;

    setState(() => _isSubmitting = true);

    try {
      if (type == RemovalType.temporary) {
        await _removalService.temporaryRemove(
          widget.item.id,
          household.id,
          _quantity,
          fromBoxId: widget.item.boxId,
          fromCabinetId: widget.item.cabinetId,
        );
      } else {
        final newQuantity = widget.item.quantity - _quantity;
        if (newQuantity <= 0) {
          await _itemService.deleteItem(widget.item.id);
        } else {
          await _itemService.updateItem(widget.item.id, {'quantity': newQuantity});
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.item.title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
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

            const SizedBox(height: 20),

            // Action buttons
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: canSubmit ? () => _submit(RemovalType.temporary) : null,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(l.removeTemporary),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: canSubmit ? () => _submit(RemovalType.permanent) : null,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      backgroundColor: colorScheme.error,
                      foregroundColor: colorScheme.onError,
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(l.removePermanent),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: const [],
    );
  }
}
