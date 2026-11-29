import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/item.dart';
import '../../models/item_location.dart';
import '../../models/item_removal.dart';
import '../../providers/household_provider.dart';
import '../../services/item_location_service.dart';
import '../../services/item_service.dart';
import '../../services/removal_service.dart';

/// Takes pieces of an item out of their place.
///
/// One sheet covers both meanings of "taking something out": it comes back
/// (the pieces are out for a while, the stock stays) or it is gone
/// (consumed, given away, ... the stock goes down). Before confirming, the
/// sheet says in one sentence what will be true afterwards.
class RemovalSheet extends StatefulWidget {
  final Item item;

  /// The cabinet/box this was opened from, to pre-select the source.
  final String? sourceCabinetId;
  final String? sourceBoxId;

  const RemovalSheet({
    super.key,
    required this.item,
    this.sourceCabinetId,
    this.sourceBoxId,
  });

  /// Returns true if something was taken out.
  static Future<bool> show(
    BuildContext context, {
    required Item item,
    String? sourceCabinetId,
    String? sourceBoxId,
  }) async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => RemovalSheet(
        item: item,
        sourceCabinetId: sourceCabinetId,
        sourceBoxId: sourceBoxId,
      ),
    );
    return done ?? false;
  }

  @override
  State<RemovalSheet> createState() => _RemovalSheetState();
}

class _RemovalSheetState extends State<RemovalSheet> {
  final _removalService = RemovalService();
  final _itemService = ItemService();
  final _locationService = ItemLocationService();
  final _noteController = TextEditingController();

  List<ItemLocation> _locations = [];
  ItemLocation? _source;
  int _available = 0;
  int _outElsewhere = 0;
  int _quantity = 1;
  bool _loading = true;
  bool _submitting = false;

  bool _comesBack = true;
  RemovalReason _reason = RemovalReason.consumed;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final locations = await _locationService.getLocations(widget.item.id);
      if (!mounted) return;

      ItemLocation? source;
      if (locations.isNotEmpty) {
        final hasContext =
            widget.sourceCabinetId != null || widget.sourceBoxId != null;
        source = locations
                .where((l) => l.matchesLocation(
                      cabinetId: hasContext
                          ? widget.sourceCabinetId
                          : widget.item.cabinetId,
                      boxId:
                          hasContext ? widget.sourceBoxId : widget.item.boxId,
                    ))
                .firstOrNull ??
            locations.first;
      }
      _locations = locations;
      await _selectSource(source);
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _selectSource(ItemLocation? source) async {
    setState(() {
      _source = source;
      _loading = true;
    });
    var available = widget.item.quantity;
    var totalOut = 0;
    try {
      totalOut = await _removalService.getQuantityOut(widget.item.id);
      if (source != null) {
        final outHere = await _removalService.getQuantityOutAtLocation(
          widget.item.id,
          cabinetId: source.cabinetId,
          boxId: source.boxId,
        );
        available = (source.quantity - outHere).clamp(0, source.quantity);
      } else {
        available = (widget.item.quantity - totalOut)
            .clamp(0, widget.item.quantity);
      }
    } catch (_) {
      // Fall back to the stored quantity; the server rejects impossible moves.
    }
    if (!mounted) return;
    setState(() {
      _available = available;
      _outElsewhere = totalOut;
      _quantity = available < 1 ? 0 : _quantity.clamp(1, available);
      _loading = false;
    });
  }

  void _setQuantity(int value) {
    if (_available < 1) return;
    HapticFeedback.selectionClick();
    setState(() => _quantity = value.clamp(1, _available));
  }

  String _placeName(AppLocalizations l, ItemLocation? loc) =>
      loc?.boxTitle ?? loc?.cabinetTitle ?? l.locationLoose;

  Future<void> _submit() async {
    final l = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null || _quantity < 1) return;

    setState(() => _submitting = true);

    final fromCabinetId =
        _source != null ? _source!.cabinetId : widget.item.cabinetId;
    final fromBoxId = _source != null ? _source!.boxId : widget.item.boxId;
    final note = _noteController.text;

    try {
      if (_comesBack) {
        await _removalService.temporaryRemove(
          widget.item.id,
          household.id,
          _quantity,
          fromBoxId: fromBoxId,
          fromCabinetId: fromCabinetId,
          reason: note.trim(),
        );
      } else {
        // Keep a record of what left and why, then lower the stock.
        await _removalService.permanentRemove(
          widget.item.id,
          household.id,
          _quantity,
          fromBoxId: fromBoxId,
          fromCabinetId: fromCabinetId,
          reason: _reason.encode(note),
        );
        if (_source != null) {
          final remaining = await _locationService.reduceAtLocation(
              _source!.id, _quantity);
          if (!remaining) await _itemService.deleteItem(widget.item.id);
        } else if (widget.item.quantity - _quantity <= 0) {
          await _itemService.deleteItem(widget.item.id);
        } else {
          await _locationService.adjustPrimaryQuantity(
              widget.item.id, -_quantity);
        }
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l.errorRemoving)));
      if (mounted) setState(() => _submitting = false);
    }
  }

  String _reasonLabel(AppLocalizations l, RemovalReason reason) =>
      switch (reason) {
        RemovalReason.consumed => l.reasonConsumed,
        RemovalReason.gifted => l.reasonGifted,
        RemovalReason.sold => l.reasonSold,
        RemovalReason.disposed => l.reasonDisposed,
        RemovalReason.lost => l.reasonLost,
      };

  String _consequence(AppLocalizations l) {
    final total = widget.item.quantity;
    if (_comesBack) {
      final outAfter = _outElsewhere + _quantity;
      return l.removalConsequenceBack(total - outAfter, outAfter, total);
    }
    final left = total - _quantity;
    if (left <= 0) return l.removalConsequenceLast;
    return l.removalConsequenceGone(total, left);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final canSubmit = !_loading && !_submitting && _quantity >= 1;
    final wantsPerson = !_comesBack &&
        (_reason == RemovalReason.gifted || _reason == RemovalReason.sold);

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
              l.removalSheetTitle(widget.item.title),
              style: theme.textTheme.titleLarge,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              _loading
                  ? ' '
                  : _available < 1
                      ? l.noneAvailableAlreadyRemoved
                      : l.removalAvailableAt(
                          _available, _placeName(l, _source)),
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),

            // Where from, when the item lies in several places.
            if (_locations.length > 1) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final loc in _locations)
                    ChoiceChip(
                      label: Text('${_placeName(l, loc)} · ${loc.quantity}'),
                      selected: loc.id == _source?.id,
                      onSelected:
                          _submitting ? null : (_) => _selectSource(loc),
                    ),
                ],
              ),
            ],

            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.outlined(
                  onPressed: _quantity > 1
                      ? () => _setQuantity(_quantity - 1)
                      : null,
                  iconSize: 28,
                  padding: const EdgeInsets.all(14),
                  icon: const Icon(Icons.remove),
                ),
                SizedBox(
                  width: 120,
                  child: Column(
                    children: [
                      Text(
                        '$_quantity',
                        style: theme.textTheme.displayMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        l.removalOf(_available),
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                IconButton.outlined(
                  onPressed: _quantity < _available
                      ? () => _setQuantity(_quantity + 1)
                      : null,
                  iconSize: 28,
                  padding: const EdgeInsets.all(14),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            if (_available > 2) ...[
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: _quantity == _available
                      ? null
                      : () => _setQuantity(_available),
                  child: Text(l.removalAll(_available)),
                ),
              ),
            ],

            const SizedBox(height: 16),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: true, label: Text(l.removalComesBack)),
                ButtonSegment(value: false, label: Text(l.removalIsGone)),
              ],
              selected: {_comesBack},
              onSelectionChanged: _submitting
                  ? null
                  : (s) => setState(() => _comesBack = s.first),
            ),

            if (!_comesBack) ...[
              const SizedBox(height: 16),
              Text(l.removalWhatHappened, style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final reason in RemovalReason.values)
                    ChoiceChip(
                      label: Text(_reasonLabel(l, reason)),
                      selected: reason == _reason,
                      onSelected: _submitting
                          ? null
                          : (_) => setState(() => _reason = reason),
                    ),
                ],
              ),
            ],

            const SizedBox(height: 16),
            TextField(
              controller: _noteController,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText:
                    wantsPerson ? l.removalToWhom : l.removalNoteOptional,
              ),
            ),

            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _comesBack
                    ? scheme.tertiaryContainer
                    : scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _quantity < 1 ? l.noneAvailableAlreadyRemoved : _consequence(l),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: _comesBack
                      ? scheme.onTertiaryContainer
                      : scheme.onSurface,
                ),
              ),
            ),

            const SizedBox(height: 16),
            FilledButton(
              onPressed: canSubmit ? _submit : null,
              child: _submitting
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.5, color: scheme.onPrimary),
                    )
                  : Text(_comesBack
                      ? l.removalConfirmBack(_quantity)
                      : l.removalConfirmGone(
                          _quantity, _reasonLabel(l, _reason))),
            ),
          ],
        ),
      ),
    );
  }
}
