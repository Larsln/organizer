import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/item.dart';
import '../../models/item_removal.dart';
import '../../providers/household_provider.dart';
import '../../services/removal_service.dart' hide RemovalType;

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
  final _reasonController = TextEditingController();

  RemovalType _removalType = RemovalType.temporary;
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
          _availableQuantity = (widget.item.quantity - out).clamp(0, widget.item.quantity);
          _quantity = _availableQuantity.clamp(1, _availableQuantity);
          _loadingAvailable = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingAvailable = false);
    }
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;

    setState(() => _isSubmitting = true);

    try {
      if (_removalType == RemovalType.temporary) {
        await _removalService.temporaryRemove(
          widget.item.id,
          household.id,
          _quantity,
          fromBoxId: widget.item.boxId,
          fromCabinetId: widget.item.cabinetId,
          reason: _reasonController.text.trim().isEmpty
              ? null
              : _reasonController.text.trim(),
        );
      } else {
        await _removalService.permanentRemove(
          widget.item.id,
          household.id,
          _quantity,
          fromBoxId: widget.item.boxId,
          fromCabinetId: widget.item.cabinetId,
          reason: _reasonController.text.trim().isEmpty
              ? null
              : _reasonController.text.trim(),
        );
      }

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _removalType == RemovalType.temporary
                  ? 'Item temporarily removed.'
                  : 'Item permanently removed.',
            ),
          ),
        );
        widget.onCompleted?.call();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to remove item.')),
        );
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: const Text('Remove Item'),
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
            const SizedBox(height: 16),

            // Removal type
            Text('Removal Type', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            RadioGroup<RemovalType>(
              groupValue: _removalType,
              onChanged: (value) {
                if (value != null) setState(() => _removalType = value);
              },
              child: Column(
                children: [
                  RadioListTile<RemovalType>(
                    title: const Text('Temporary'),
                    subtitle: const Text('Can be returned later'),
                    value: RemovalType.temporary,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                  RadioListTile<RemovalType>(
                    title: const Text('Permanent'),
                    subtitle: const Text('Will not be returned'),
                    value: RemovalType.permanent,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Quantity slider
            if (_loadingAvailable)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: LinearProgressIndicator(),
              )
            else if (_availableQuantity <= 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'None available — all already removed.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              )
            else ...[
              Text(
                'Quantity: $_quantity  ($_availableQuantity available)',
                style: theme.textTheme.labelLarge,
              ),
              if (_availableQuantity > 1)
                Slider(
                  value: _quantity.toDouble(),
                  min: 1,
                  max: _availableQuantity.toDouble(),
                  divisions: _availableQuantity - 1,
                  label: _quantity.toString(),
                  onChanged: (value) {
                    setState(() => _quantity = value.round());
                  },
                )
              else
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Only 1 available',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 16),

            // Reason
            TextField(
              controller: _reasonController,
              decoration: const InputDecoration(
                labelText: 'Reason (optional)',
                hintText: 'Why is this being removed?',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _isSubmitting || _loadingAvailable || _availableQuantity <= 0 ? null : _submit,
          child: _isSubmitting
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Remove'),
        ),
      ],
    );
  }
}
