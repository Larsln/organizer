import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/item_removal.dart';
import '../../utils/id_format.dart';
import '../../providers/household_provider.dart';
import '../../services/item_service.dart';
import '../../services/removal_service.dart';
import '../../widgets/empty_state.dart';
import 'return_dialog.dart';

class RemovalListScreen extends StatefulWidget {
  const RemovalListScreen({super.key});

  @override
  State<RemovalListScreen> createState() => _RemovalListScreenState();
}

class _RemovalListScreenState extends State<RemovalListScreen> {
  final _removalService = RemovalService();
  final _itemService = ItemService();
  List<_GroupedRemoval> _grouped = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadRemovals();
  }

  Future<void> _loadRemovals() async {
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final removals = await _removalService.getActiveRemovals(household.id);
      if (mounted) {
        setState(() {
          _grouped = _groupByItemLocation(removals);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = AppLocalizations.of(context)!.failedToLoadRemovals;
          _isLoading = false;
        });
      }
    }
  }

  List<_GroupedRemoval> _groupByItemLocation(List<ItemRemoval> removals) {
    final map = <String, List<ItemRemoval>>{};
    for (final r in removals) {
      final key = '${r.itemId}|${r.fromCabinetId ?? ''}|${r.fromBoxId ?? ''}';
      map.putIfAbsent(key, () => []).add(r);
    }
    return map.entries.map((e) {
      final list = e.value;
      final first = list.first;
      final totalOut = list.fold<int>(0, (sum, r) => sum + r.quantityOut);
      return _GroupedRemoval(
        itemId: first.itemId,
        itemTitle: first.itemTitle ?? '',
        itemNumber: first.itemNumber,
        totalOut: totalOut,
        removals: list,
        hasTemporary: list.any((r) => r.removalType == RemovalType.temporary),
        fromCabinetId: first.fromCabinetId,
        fromBoxId: first.fromBoxId,
        fromCabinetTitle: first.fromCabinetTitle,
        fromCabinetContainerNumber: first.fromCabinetContainerNumber,
        fromBoxTitle: first.fromBoxTitle,
        fromBoxContainerNumber: first.fromBoxContainerNumber,
      );
    }).toList()
      ..sort((a, b) {
        final cmp = a.itemTitle.compareTo(b.itemTitle);
        if (cmp != 0) return cmp;
        return a.locationKey.compareTo(b.locationKey);
      });
  }

  void _showReturnDialog(_GroupedRemoval group) async {
    final temporaryRemovals = group.removals
        .where((r) => r.removalType == RemovalType.temporary)
        .toList();
    if (temporaryRemovals.isEmpty) return;

    try {
      final item = await _itemService.getItem(group.itemId);
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (_) => ReturnDialog(
          item: item,
          removals: temporaryRemovals,
          onCompleted: _loadRemovals,
        ),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.activeRemovalsTitle),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    final l = AppLocalizations.of(context)!;

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: 16),
            FilledButton(onPressed: _loadRemovals, child: Text(l.retry)),
          ],
        ),
      );
    }

    if (_grouped.isEmpty) {
      return EmptyState(
        icon: Icons.assignment_return,
        title: l.noActiveRemovals,
        subtitle: l.noActiveRemovalsSubtitle,
      );
    }

    return RefreshIndicator(
      onRefresh: _loadRemovals,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _grouped.length,
        itemBuilder: (context, index) {
          final group = _grouped[index];
          final isFirst =
              index == 0 || _grouped[index - 1].itemId != group.itemId;
          final isLast = index == _grouped.length - 1 ||
              _grouped[index + 1].itemId != group.itemId;
          return _GroupedRemovalCard(
            group: group,
            onReturnTap: group.hasTemporary ? () => _showReturnDialog(group) : null,
            onItemTap: () => context.push('/items/${group.itemId}'),
            isFirstOfItem: isFirst,
            isLastOfItem: isLast,
          );
        },
      ),
    );
  }
}

class _GroupedRemoval {
  final String itemId;
  final String itemTitle;
  final int? itemNumber;
  final int totalOut;
  final List<ItemRemoval> removals;
  final bool hasTemporary;
  final String? fromCabinetId;
  final String? fromBoxId;
  final String? fromCabinetTitle;
  final String? fromCabinetContainerNumber;
  final String? fromBoxTitle;
  final String? fromBoxContainerNumber;

  const _GroupedRemoval({
    required this.itemId,
    required this.itemTitle,
    required this.itemNumber,
    required this.totalOut,
    required this.removals,
    required this.hasTemporary,
    this.fromCabinetId,
    this.fromBoxId,
    this.fromCabinetTitle,
    this.fromCabinetContainerNumber,
    this.fromBoxTitle,
    this.fromBoxContainerNumber,
  });

  String get locationKey =>
      '${fromCabinetId ?? ''}|${fromBoxId ?? ''}';
}

class _GroupedRemovalCard extends StatelessWidget {
  final _GroupedRemoval group;
  final VoidCallback? onReturnTap;
  final VoidCallback onItemTap;
  final bool isFirstOfItem;
  final bool isLastOfItem;

  const _GroupedRemovalCard({
    required this.group,
    this.onReturnTap,
    required this.onItemTap,
    this.isFirstOfItem = true,
    this.isLastOfItem = true,
  });

  String _locationLabel(AppLocalizations l) {
    if (group.fromBoxId != null && group.fromBoxTitle != null) {
      final code = group.fromBoxContainerNumber != null
          ? containerAlphaCode(group.fromBoxContainerNumber!)
          : '';
      return '$code ${group.fromBoxTitle}'.trim();
    }
    if (group.fromCabinetId != null && group.fromCabinetTitle != null) {
      final code = group.fromCabinetContainerNumber != null
          ? containerAlphaCode(group.fromCabinetContainerNumber!)
          : '';
      return '$code ${group.fromCabinetTitle}'.trim();
    }
    return l.locationLoose;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final accent = Colors.red.shade600;
    final numberText = group.itemNumber != null
        ? toAlphaCode(group.itemNumber!)
        : '?';
    final locLabel = _locationLabel(l);

    return Padding(
      padding: EdgeInsets.only(
        top: isFirstOfItem ? 0 : 1,
        bottom: isLastOfItem ? 8 : 0,
      ),
      child: Card(
        clipBehavior: Clip.antiAlias,
        elevation: isFirstOfItem ? 1 : 0.5,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(isFirstOfItem ? 12 : 4),
            bottom: Radius.circular(isLastOfItem ? 12 : 4),
          ),
        ),
        child: InkWell(
          onTap: onItemTap,
          child: Row(
            children: [
              Container(width: 4, height: 64, color: accent),
              const SizedBox(width: 10),
              if (isFirstOfItem)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: accent.withValues(alpha: 0.4), width: 1.5),
                  ),
                  child: Text(
                    numberText,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                )
              else
                const SizedBox(width: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isFirstOfItem)
                        Text(
                          group.itemTitle,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      if (!isFirstOfItem)
                        const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(
                            group.fromBoxId != null
                                ? Icons.inventory_2
                                : group.fromCabinetId != null
                                    ? Icons.kitchen
                                    : Icons.help_outline,
                            size: 14,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '${l.removalFromLocation(locLabel)} · ${l.quantityOut(group.totalOut)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (onReturnTap != null)
                IconButton(
                  icon: const Icon(Icons.input),
                  onPressed: onReturnTap,
                ),
              if (onReturnTap == null) ...[
                const Icon(Icons.chevron_right, size: 20),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
