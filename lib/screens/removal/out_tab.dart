import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../models/box_removal.dart';
import '../../models/item_removal.dart';
import '../../services/box_removal_service.dart';
import '../../services/item_service.dart';
import '../../services/removal_service.dart';
import '../../theme/app_theme.dart';
import 'box_return_dialog.dart';
import 'return_sheet.dart';

/// Everything that is currently not where it belongs.
///
/// Items and boxes share one list and one row layout: what it is, how much
/// of it is out, where it belongs, and one button to put it back. The list
/// is grouped by how long things have been out, oldest group last.
class OutTab extends StatefulWidget {
  final String householdId;

  const OutTab({super.key, required this.householdId});

  @override
  State<OutTab> createState() => _OutTabState();
}

/// One row: an item at one source place, or a whole box.
class _OutEntry {
  final bool isBox;
  final String title;
  final String route;
  final DateTime since;

  /// Pieces out and the item's total stock; unused for boxes.
  final int out;
  final int? total;
  final String? place;
  final VoidCallback onReturn;

  /// Books the pieces as gone; offered once they have been out for long.
  final VoidCallback? onWriteOff;

  const _OutEntry({
    required this.isBox,
    required this.title,
    required this.route,
    required this.since,
    this.out = 0,
    this.total,
    this.place,
    required this.onReturn,
    this.onWriteOff,
  });
}

enum _Age { today, week, month, older }

class _OutTabState extends State<OutTab> {
  final _removalService = RemovalService();
  final _boxRemovalService = BoxRemovalService();
  final _itemService = ItemService();

  List<_OutEntry> _entries = const [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final results = await Future.wait([
        _removalService.getActiveRemovals(widget.householdId),
        _boxRemovalService.getActiveBoxRemovals(widget.householdId),
      ]);
      final removals = results[0] as List<ItemRemoval>;
      final boxRemovals = results[1] as List<BoxRemoval>;
      final totals = await _itemService.getQuantities(
        removals.map((r) => r.itemId).toSet().toList(),
      );

      // One row per item and source place.
      final groups = <String, List<ItemRemoval>>{};
      for (final r in removals) {
        final key = '${r.itemId}|${r.fromCabinetId ?? ''}|${r.fromBoxId ?? ''}';
        groups.putIfAbsent(key, () => []).add(r);
      }

      final entries = <_OutEntry>[
        for (final group in groups.values)
          _OutEntry(
            isBox: false,
            title: group.first.itemTitle ?? '',
            route: '/items/${group.first.itemId}',
            since: group
                .map((r) => r.removedAt)
                .reduce((a, b) => a.isBefore(b) ? a : b),
            out: group.fold(0, (sum, r) => sum + r.quantityOut),
            total: totals[group.first.itemId],
            place: group.first.fromBoxTitle ?? group.first.fromCabinetTitle,
            onReturn: () => _returnItem(group),
            onWriteOff: () => _returnItem(group, writeOff: true),
          ),
        for (final removal in boxRemovals)
          _OutEntry(
            isBox: true,
            title: removal.boxTitle ?? '',
            route: '/boxes/${removal.boxId}',
            since: removal.removedAt,
            onReturn: () => _returnBox(removal),
          ),
      ]..sort((a, b) => b.since.compareTo(a.since));

      if (mounted) {
        setState(() {
          _entries = entries;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  Future<void> _returnItem(
    List<ItemRemoval> group, {
    bool writeOff = false,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final l = AppLocalizations.of(context)!;
    try {
      final item = await _itemService.getItem(group.first.itemId);
      if (!mounted) return;
      final changed = await ReturnSheet.show(
        context,
        item: item,
        removals: group,
        startWithWriteOff: writeOff,
      );
      if (changed && mounted) _load();
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l.failedToLoadRemovals)));
    }
  }

  void _returnBox(BoxRemoval removal) {
    showDialog(
      context: context,
      builder: (_) => BoxReturnDialog(removal: removal, onCompleted: _load),
    );
  }

  static int _daysOut(DateTime since) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final local = since.toLocal();
    final day = DateTime(local.year, local.month, local.day);
    return today.difference(day).inDays;
  }

  static _Age _age(DateTime since) {
    final days = _daysOut(since);
    if (days <= 0) return _Age.today;
    if (days <= 7) return _Age.week;
    if (days <= 30) return _Age.month;
    return _Age.older;
  }

  String _ageLabel(AppLocalizations l, _Age age) => switch (age) {
    _Age.today => l.outGroupToday,
    _Age.week => l.outGroupWeek,
    _Age.month => l.outGroupMonth,
    _Age.older => l.outGroupOlder,
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    if (_loading) return const Center(child: CircularProgressIndicator());

    if (_failed) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(l.failedToLoadRemovals),
            const SizedBox(height: 16),
            FilledButton(onPressed: _load, child: Text(l.retry)),
          ],
        ),
      );
    }

    if (_entries.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(32),
          children: [
            const SizedBox(height: 96),
            Icon(
              Icons.check_circle_outline,
              size: 56,
              color: OrganizerColors.of(context).inPlace,
            ),
            const SizedBox(height: 16),
            Text(
              l.outEmpty,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
            child: Text(
              l.outSummary(_entries.length),
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          for (final age in _Age.values)
            if (_entries.any((e) => _age(e.since) == age)) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                child: Text(
                  _ageLabel(l, age),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (final (index, entry)
                        in _entries
                            .where((e) => _age(e.since) == age)
                            .indexed) ...[
                      if (index > 0) const Divider(height: 1, indent: 52),
                      _OutRow(entry: entry, days: _daysOut(entry.since)),
                    ],
                  ],
                ),
              ),
            ],
        ],
      ),
    );
  }
}

class _OutRow extends StatelessWidget {
  final _OutEntry entry;
  final int days;

  const _OutRow({required this.entry, required this.days});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = OrganizerColors.of(context);

    final String amount;
    if (entry.isBox) {
      amount = l.outWholeBox;
    } else if (entry.total != null) {
      amount = l.outOfTotal(entry.out, entry.total!);
    } else {
      amount = l.outPieces(entry.out);
    }
    final since = days <= 0 ? l.outSinceToday : l.outSinceDays(days);
    final detail = entry.place == null
        ? since
        : '${l.outBelongsTo(entry.place!)} · $since';

    final askWriteOff = days > 30 && entry.onWriteOff != null;

    return InkWell(
      onTap: () => context.push(entry.route),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Column(
          children: [
            Row(
              children: [
                Icon(
                  entry.isBox
                      ? Icons.inventory_2_outlined
                      : Icons.sell_outlined,
                  size: 22,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        amount,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.out,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        detail,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  onPressed: entry.onReturn,
                  child: Text(l.outPutBack),
                ),
              ],
            ),
            if (askWriteOff)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l.outWriteOffHint,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: entry.onWriteOff,
                      child: Text(l.outWriteOff),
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
