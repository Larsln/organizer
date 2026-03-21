import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models/item_removal.dart';
import '../../utils/id_format.dart';
import '../../services/removal_service.dart';

/// A dialog for returning previously removed items.
class ReturnDialog extends StatefulWidget {
  final ItemRemoval removal;
  final VoidCallback? onCompleted;

  const ReturnDialog({
    super.key,
    required this.removal,
    this.onCompleted,
  });

  @override
  State<ReturnDialog> createState() => _ReturnDialogState();
}

class _ReturnDialogState extends State<ReturnDialog> {
  final _removalService = RemovalService();
  late int _quantityToReturn;
  bool _isSubmitting = false;

  int get _maxReturn => widget.removal.quantityOut;

  @override
  void initState() {
    super.initState();
    _quantityToReturn = _maxReturn;
  }

  Future<void> _submit() async {
    final l = AppLocalizations.of(context)!;
    setState(() => _isSubmitting = true);

    try {
      final totalReturned =
          (widget.removal.quantityReturned ?? 0) + _quantityToReturn;
      await _removalService.returnItem(
        widget.removal.id,
        totalReturned,
        widget.removal.quantityRemoved,
      );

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

    return AlertDialog(
      title: Text(l.returnItemTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.removal.itemTitle ?? 'Item ${widget.removal.itemNumber != null ? toAlphaCode(widget.removal.itemNumber!) : ''}',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l.currentlyOut(_maxReturn),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),

          // Quantity to return
          Text(
            l.quantityToReturn(_quantityToReturn),
            style: theme.textTheme.labelLarge,
          ),
          if (_maxReturn > 1)
            Slider(
              value: _quantityToReturn.toDouble(),
              min: 1,
              max: _maxReturn.toDouble(),
              divisions: _maxReturn > 1 ? _maxReturn - 1 : 1,
              label: _quantityToReturn.toString(),
              onChanged: (value) {
                setState(() => _quantityToReturn = value.round());
              },
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                l.returnedCount(1),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: _isSubmitting ? null : _submit,
          child: _isSubmitting
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l.returnButton),
        ),
      ],
    );
  }
}
