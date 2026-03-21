import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models/box_removal.dart';
import '../../utils/id_format.dart';
import '../../services/box_removal_service.dart';

class BoxReturnDialog extends StatefulWidget {
  final BoxRemoval removal;
  final VoidCallback? onCompleted;

  const BoxReturnDialog({
    super.key,
    required this.removal,
    this.onCompleted,
  });

  @override
  State<BoxReturnDialog> createState() => _BoxReturnDialogState();
}

class _BoxReturnDialogState extends State<BoxReturnDialog> {
  final _boxRemovalService = BoxRemovalService();
  bool _isSubmitting = false;

  Future<void> _submit() async {
    final l = AppLocalizations.of(context)!;
    setState(() => _isSubmitting = true);

    try {
      await _boxRemovalService.returnBox(widget.removal.id);

      if (mounted) {
        Navigator.of(context).pop();
        widget.onCompleted?.call();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.failedToReturnBox)),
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
      title: Text(l.returnBoxTitle),
      content: Text(
        widget.removal.boxTitle ??
            'Box ${widget.removal.boxNumber != null ? containerAlphaCode(widget.removal.boxNumber!) : ''}',
        style: theme.textTheme.titleSmall
            ?.copyWith(fontWeight: FontWeight.w600),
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
              : Text(l.returnBox),
        ),
      ],
    );
  }
}
