import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:organizer/l10n/app_localizations.dart';

import '../models/item.dart';
import '../services/item_service.dart';
import '../utils/id_format.dart';
import 'code_badge.dart';

/// Adds items to a box or cabinet one after the other.
///
/// Filling a box is typing a list: name, enter, name, enter. The sheet stays
/// open after each item, shows what was added with its code (for the label),
/// and leaves everything beyond name and number to the full form.
class QuickAddSheet extends StatefulWidget {
  final String householdId;
  final String placeName;
  final String? boxId;
  final String? cabinetId;

  /// Opens the full form for an item that needs more than a name.
  final VoidCallback onMoreDetails;

  const QuickAddSheet({
    super.key,
    required this.householdId,
    required this.placeName,
    this.boxId,
    this.cabinetId,
    required this.onMoreDetails,
  });

  /// Returns true if at least one item was added.
  static Future<bool> show(
    BuildContext context, {
    required String householdId,
    required String placeName,
    String? boxId,
    String? cabinetId,
    required VoidCallback onMoreDetails,
  }) async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => QuickAddSheet(
        householdId: householdId,
        placeName: placeName,
        boxId: boxId,
        cabinetId: cabinetId,
        onMoreDetails: onMoreDetails,
      ),
    );
    return added ?? false;
  }

  @override
  State<QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends State<QuickAddSheet> {
  final _service = ItemService();
  final _titleController = TextEditingController();
  final _focus = FocusNode();

  final List<Item> _added = [];
  int _quantity = 1;
  bool _saving = false;
  bool _failed = false;

  @override
  void dispose() {
    _titleController.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final title = _titleController.text.trim();
    if (title.isEmpty || _saving) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      final item = await _service.createItem(
        widget.householdId,
        title,
        boxId: widget.boxId,
        cabinetId: widget.cabinetId,
        quantity: _quantity,
      );
      if (!mounted) return;
      HapticFeedback.lightImpact();
      setState(() {
        _added.insert(0, item);
        _titleController.clear();
        _quantity = 1;
        _saving = false;
      });
      _focus.requestFocus();
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _failed = true;
        });
      }
    }
  }

  void _close() => Navigator.of(context).pop(_added.isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l.quickAddTitle(widget.placeName),
                      style: theme.textTheme.titleLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton(onPressed: _close, child: Text(l.quickAddDone)),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _titleController,
                      focusNode: _focus,
                      autofocus: true,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _add(),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(hintText: l.quickAddHint),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    onPressed: _quantity > 1
                        ? () => setState(() => _quantity--)
                        : null,
                    icon: const Icon(Icons.remove),
                  ),
                  SizedBox(
                    width: 32,
                    child: Text(
                      '$_quantity',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  IconButton.outlined(
                    onPressed: () => setState(() => _quantity++),
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              if (_failed) ...[
                const SizedBox(height: 8),
                Text(l.genericError, style: TextStyle(color: scheme.error)),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).pop(_added.isNotEmpty);
                      widget.onMoreDetails();
                    },
                    child: Text(l.quickAddMore),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed:
                        _titleController.text.trim().isEmpty || _saving
                            ? null
                            : _add,
                    child: Text(l.add),
                  ),
                ],
              ),
              if (_added.isNotEmpty) ...[
                const Divider(height: 24),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 132),
                  child: ListView(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    children: [
                      for (final item in _added)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Icon(Icons.check, size: 18, color: scheme.primary),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  item.quantity > 1
                                      ? '${item.quantity} × ${item.title}'
                                      : item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              CodeBadge(code: toAlphaCode(item.itemNumber)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
