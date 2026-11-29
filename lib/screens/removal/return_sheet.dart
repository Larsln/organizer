import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/item.dart';
import '../../models/item_removal.dart';
import '../../providers/household_provider.dart';
import '../../services/item_location_service.dart';
import '../../services/stock_service.dart';
import '../../widgets/item_sections.dart';
import '../../widgets/move_sheet.dart';

/// Puts pieces of an item back.
///
/// The usual case is one tap: back to where they came from. The two other
/// cases sit below it: put them somewhere else, or admit they will not come
/// back and book them as gone.
class ReturnSheet extends StatefulWidget {
  final Item item;

  /// The open removals to close, each with pieces still out.
  final List<ItemRemoval> removals;

  /// Starts with "book as gone" opened.
  final bool startWithWriteOff;

  const ReturnSheet({
    super.key,
    required this.item,
    required this.removals,
    this.startWithWriteOff = false,
  });

  /// Returns true if something changed.
  static Future<bool> show(
    BuildContext context, {
    required Item item,
    required List<ItemRemoval> removals,
    bool startWithWriteOff = false,
  }) async {
    final open = removals.where((r) => r.quantityOut > 0).toList();
    if (open.isEmpty) return false;
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ReturnSheet(
        item: item,
        removals: open,
        startWithWriteOff: startWithWriteOff,
      ),
    );
    return changed ?? false;
  }

  @override
  State<ReturnSheet> createState() => _ReturnSheetState();
}

class _ReturnSheetState extends State<ReturnSheet> {
  final _stock = StockService();
  final _locations = ItemLocationService();
  final _noteController = TextEditingController();

  late final int _out =
      widget.removals.fold(0, (sum, r) => sum + r.quantityOut);
  late int _quantity = _out;
  late bool _writeOff = widget.startWithWriteOff;
  RemovalReason _reason = RemovalReason.lost;
  bool _busy = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  /// Where the pieces came from, if they all came from one place.
  String? _origin() {
    final names = {
      for (final r in widget.removals) r.fromBoxTitle ?? r.fromCabinetTitle,
    };
    return names.length == 1 ? names.first : null;
  }

  Future<void> _run(Future<void> Function() action) async {
    final l = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l.returnFailed)));
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _putBack() =>
      _run(() => _stock.putBack(widget.removals, _quantity));

  Future<void> _putElsewhere() async {
    final first = widget.removals.first;
    final target = await showMoveSheet(
      context,
      subject: widget.item.title,
      currentCabinetId: first.fromCabinetId,
      currentBoxId: first.fromBoxId,
    );
    if (target == null || !mounted) return;
    await _run(() async {
      await _stock.putBack(widget.removals, _quantity);
      // The pieces lie at their source again; move them on from there.
      await _locations.movePartial(
        widget.item,
        _quantity,
        toCabinetId: target.cabinetId,
        toBoxId: target.boxId,
        from: (cabinetId: first.fromCabinetId, boxId: first.fromBoxId),
      );
    });
  }

  Future<void> _bookAsGone() async {
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;
    await _run(() => _stock.writeOff(
          item: widget.item,
          householdId: household.id,
          removals: widget.removals,
          quantity: _quantity,
          reason: _reason,
          note: _noteController.text,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final origin = _origin();

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l.returnSheetTitle(widget.item.title),
              style: theme.textTheme.titleLarge,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              l.outPieces(_out),
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
            if (_out > 1) ...[
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton.outlined(
                    onPressed: _quantity > 1 && !_busy
                        ? () {
                            HapticFeedback.selectionClick();
                            setState(() => _quantity--);
                          }
                        : null,
                    iconSize: 28,
                    padding: const EdgeInsets.all(14),
                    icon: const Icon(Icons.remove),
                  ),
                  SizedBox(
                    width: 120,
                    child: Column(
                      children: [
                        Text('$_quantity',
                            style: theme.textTheme.displayMedium),
                        Text(
                          l.removalOf(_out),
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  IconButton.outlined(
                    onPressed: _quantity < _out && !_busy
                        ? () {
                            HapticFeedback.selectionClick();
                            setState(() => _quantity++);
                          }
                        : null,
                    iconSize: 28,
                    padding: const EdgeInsets.all(14),
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            if (!_writeOff) ...[
              FilledButton.icon(
                onPressed: _busy ? null : _putBack,
                icon: const Icon(Icons.input),
                label: Text(origin == null
                    ? l.returnConfirm(_quantity)
                    : l.returnTo(origin)),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _busy ? null : _putElsewhere,
                child: Text(l.returnElsewhere),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed:
                    _busy ? null : () => setState(() => _writeOff = true),
                child: Text(l.outWriteOff),
              ),
            ] else ...[
              Text(l.removalWhatHappened, style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final reason in RemovalReason.values)
                    ChoiceChip(
                      label: Text(HistoryCard.reasonLabel(l, reason)),
                      selected: reason == _reason,
                      onSelected: _busy
                          ? null
                          : (_) => setState(() => _reason = reason),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _noteController,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: _reason == RemovalReason.gifted ||
                          _reason == RemovalReason.sold
                      ? l.removalToWhom
                      : l.removalNoteOptional,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy ? null : _bookAsGone,
                child: Text(l.removalConfirmGone(
                    _quantity, HistoryCard.reasonLabel(l, _reason))),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed:
                    _busy ? null : () => setState(() => _writeOff = false),
                child: Text(l.cancel),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
