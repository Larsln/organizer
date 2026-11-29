import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:organizer/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../models/box.dart';
import '../models/cabinet.dart';
import '../models/item.dart';
import '../providers/household_provider.dart';
import '../services/box_service.dart';
import '../services/cabinet_service.dart';
import '../services/item_location_service.dart';
import '../services/removal_service.dart';
import '../theme/app_theme.dart';
import '../utils/id_format.dart';
import 'code_badge.dart';
import 'qr_code_widget.dart';
import 'qr_scan_sheet.dart';

/// Where something is moved to. Neither id set means "no fixed place".
class MoveTarget {
  final String? cabinetId;
  final String? boxId;
  final String label;
  final int quantity;

  const MoveTarget({
    this.cabinetId,
    this.boxId,
    required this.label,
    this.quantity = 1,
  });

  bool get isLoose => cabinetId == null && boxId == null;
}

/// Lets the person pick a destination by scanning its label or tapping it in
/// one list of all cabinets and boxes. A tap is the decision: there is no
/// extra confirm step.
Future<MoveTarget?> showMoveSheet(
  BuildContext context, {
  required String subject,
  String? currentCabinetId,
  String? currentBoxId,

  /// The box being moved; it and everything inside it cannot be a target.
  String? movingBoxId,
  int maxQuantity = 1,
  int? initialQuantity,
}) {
  return showModalBottomSheet<MoveTarget>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _MoveSheet(
      subject: subject,
      currentCabinetId: currentCabinetId,
      currentBoxId: currentBoxId,
      movingBoxId: movingBoxId,
      maxQuantity: maxQuantity,
      initialQuantity: initialQuantity,
    ),
  );
}

/// Asks where [item] should go and moves it. Returns true if it moved.
Future<bool> moveItemWithSheet(
  BuildContext context,
  Item item, {
  int? initialQuantity,
  int? maxQuantity,
}) async {
  final l = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);

  var available = maxQuantity;
  if (available == null) {
    try {
      final out = await RemovalService().getQuantityOut(item.id);
      available = (item.quantity - out).clamp(0, item.quantity);
    } catch (_) {
      available = item.quantity;
    }
  }
  if (!context.mounted) return false;

  final target = await showMoveSheet(
    context,
    subject: item.title,
    currentCabinetId: item.cabinetId,
    currentBoxId: item.boxId,
    maxQuantity: available < 1 ? 1 : available,
    initialQuantity: initialQuantity,
  );
  if (target == null) return false;

  final locations = ItemLocationService();
  try {
    if (target.quantity >= item.quantity) {
      // Everything moves: one single location at the destination.
      await locations.deleteAllForItem(item.id);
      await locations.addLocation(
        itemId: item.id,
        cabinetId: target.cabinetId,
        boxId: target.boxId,
        quantity: target.quantity,
      );
    } else {
      await locations.movePartial(
        item,
        target.quantity,
        toCabinetId: target.cabinetId,
        toBoxId: target.boxId,
      );
    }
    messenger.showSnackBar(SnackBar(
      content: Text(target.isLoose
          ? l.movedLoose(item.title)
          : l.movedTo(item.title, target.label)),
    ));
    return true;
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(l.moveFailed)));
    return false;
  }
}

/// Asks where [box] should go and moves it with everything inside.
/// Returns true if it moved.
Future<bool> moveBoxWithSheet(BuildContext context, ItemBox box) async {
  final l = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);

  final target = await showMoveSheet(
    context,
    subject: box.title,
    currentCabinetId: box.cabinetId,
    currentBoxId: box.parentBoxId,
    movingBoxId: box.id,
  );
  if (target == null) return false;

  try {
    await BoxService().updateBox(
      box.id,
      cabinetId: target.cabinetId,
      parentBoxId: target.boxId,
      clearPlacement: target.isLoose,
    );
    messenger.showSnackBar(SnackBar(
      content: Text(target.isLoose
          ? l.movedLoose(box.title)
          : l.movedTo(box.title, target.label)),
    ));
    return true;
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(l.moveFailed)));
    return false;
  }
}

/// The boxes [movingBoxId] may be moved into: a box cannot go into itself
/// or into a box that sits somewhere inside it.
List<ItemBox> boxesAllowedAsTarget(List<ItemBox> all, String? movingBoxId) {
  if (movingBoxId == null) return all;
  final blocked = <String>{movingBoxId};
  var grew = true;
  while (grew) {
    grew = false;
    for (final b in all) {
      if (b.parentBoxId != null &&
          blocked.contains(b.parentBoxId) &&
          blocked.add(b.id)) {
        grew = true;
      }
    }
  }
  return all.where((b) => !blocked.contains(b.id)).toList();
}

class _MoveSheet extends StatefulWidget {
  final String subject;
  final String? currentCabinetId;
  final String? currentBoxId;
  final String? movingBoxId;
  final int maxQuantity;
  final int? initialQuantity;

  const _MoveSheet({
    required this.subject,
    this.currentCabinetId,
    this.currentBoxId,
    this.movingBoxId,
    required this.maxQuantity,
    this.initialQuantity,
  });

  @override
  State<_MoveSheet> createState() => _MoveSheetState();
}

class _MoveSheetState extends State<_MoveSheet> {
  List<Cabinet> _cabinets = const [];
  List<ItemBox> _boxes = const [];
  bool _loading = true;
  bool _failed = false;
  String _query = '';
  late int _quantity;

  @override
  void initState() {
    super.initState();
    _quantity = (widget.initialQuantity ?? widget.maxQuantity)
        .clamp(1, widget.maxQuantity);
    _load();
  }

  Future<void> _load() async {
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;
    try {
      final results = await Future.wait([
        CabinetService().getCabinets(household.id),
        BoxService().getBoxes(household.id),
      ]);
      if (!mounted) return;
      setState(() {
        _cabinets = results[0] as List<Cabinet>;
        _boxes = boxesAllowedAsTarget(
            results[1] as List<ItemBox>, widget.movingBoxId);
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  bool _matches(String code, String title) {
    if (_query.isEmpty) return true;
    final q = _query.toUpperCase();
    return code.toUpperCase().contains(q) || title.toUpperCase().contains(q);
  }

  void _choose({String? cabinetId, String? boxId, required String label}) {
    Navigator.of(context).pop(MoveTarget(
      cabinetId: cabinetId,
      boxId: boxId,
      label: label,
      quantity: _quantity,
    ));
  }

  Future<void> _scan() async {
    final l = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final raw = await showQrScanSheet(context);
    if (raw == null || !mounted) return;

    final parsed = QrCodeData.tryParse(raw);
    final number = parsed?.number.toUpperCase();
    if (parsed?.type == QrEntityType.cabinet) {
      final c = _cabinets
          .where((c) => c.containerNumber.toUpperCase() == number)
          .firstOrNull;
      if (c != null && c.id != widget.currentCabinetId) {
        return _choose(cabinetId: c.id, label: c.title);
      }
    } else if (parsed?.type == QrEntityType.box) {
      final b = _boxes
          .where((b) => b.containerNumber.toUpperCase() == number)
          .firstOrNull;
      if (b != null && b.id != widget.currentBoxId) {
        return _choose(boxId: b.id, label: b.title);
      }
    }
    messenger.showSnackBar(SnackBar(content: Text(l.moveScanNoTarget)));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = OrganizerColors.of(context);
    final isLooseNow =
        widget.currentCabinetId == null && widget.currentBoxId == null;

    final cabinets = _cabinets
        .where((c) =>
            _matches(containerAlphaCode(c.containerNumber), c.title))
        .toList();
    final boxes = _boxes
        .where((b) =>
            _matches(containerAlphaCode(b.containerNumber), b.title))
        .toList();

    return Padding(
      padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.85,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l.moveSheetTitle(widget.subject),
                    style: theme.textTheme.titleLarge,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (widget.maxQuantity > 1) ...[
                    const SizedBox(height: 12),
                    _QuantityRow(
                      label: l.moveQuantity(widget.maxQuantity),
                      value: _quantity,
                      max: widget.maxQuantity,
                      onChanged: (v) => setState(() => _quantity = v),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _loading || _failed ? null : _scan,
                    icon: const Icon(Icons.qr_code_scanner),
                    label: Text(l.moveScanTarget),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    onChanged: (v) => setState(() => _query = v.trim()),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: l.moveSearchHint,
                      prefixIcon: const Icon(Icons.search),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _failed
                      ? Center(child: Text(l.moveLoadFailed))
                      : ListView(
                          padding: const EdgeInsets.only(bottom: 16),
                          children: [
                            for (final c in cabinets)
                              _TargetTile(
                                icon: Icons.kitchen_outlined,
                                color: colors.cabinet,
                                code: containerAlphaCode(c.containerNumber),
                                title: c.title,
                                isCurrent: c.id == widget.currentCabinetId,
                                currentLabel: l.moveCurrent,
                                onTap: () =>
                                    _choose(cabinetId: c.id, label: c.title),
                              ),
                            for (final b in boxes)
                              _TargetTile(
                                icon: Icons.inventory_2_outlined,
                                color: colors.box,
                                code: containerAlphaCode(b.containerNumber),
                                title: b.title,
                                isCurrent: b.id == widget.currentBoxId,
                                currentLabel: l.moveCurrent,
                                onTap: () =>
                                    _choose(boxId: b.id, label: b.title),
                              ),
                            if (_query.isEmpty)
                              _TargetTile(
                                icon: Icons.all_out,
                                color: theme.colorScheme.onSurfaceVariant,
                                title: l.locationLoose,
                                isCurrent: isLooseNow,
                                currentLabel: l.moveCurrent,
                                onTap: () =>
                                    _choose(label: l.locationLoose),
                              ),
                            if (cabinets.isEmpty &&
                                boxes.isEmpty &&
                                _query.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  l.moveNoMatch(_query),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                          ],
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TargetTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String? code;
  final String title;
  final bool isCurrent;
  final String currentLabel;
  final VoidCallback onTap;

  const _TargetTile({
    required this.icon,
    required this.color,
    this.code,
    required this.title,
    required this.isCurrent,
    required this.currentLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      enabled: !isCurrent,
      leading: Icon(icon, color: isCurrent ? null : color),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: isCurrent ? Text(currentLabel) : null,
      trailing: code == null ? null : CodeBadge(code: code!, color: color),
      onTap: onTap,
    );
  }
}

class _QuantityRow extends StatelessWidget {
  final String label;
  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  const _QuantityRow({
    required this.label,
    required this.value,
    required this.max,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
        IconButton.outlined(
          onPressed: value > 1
              ? () {
                  HapticFeedback.selectionClick();
                  onChanged(value - 1);
                }
              : null,
          icon: const Icon(Icons.remove),
        ),
        SizedBox(
          width: 48,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
        ),
        IconButton.outlined(
          onPressed: value < max
              ? () {
                  HapticFeedback.selectionClick();
                  onChanged(value + 1);
                }
              : null,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}
