import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/item_removal.dart';
import '../../utils/id_format.dart';
import '../../providers/household_provider.dart';
import '../../services/removal_service.dart' hide RemovalType;
import '../../widgets/empty_state.dart';
import 'return_dialog.dart';

class RemovalListScreen extends StatefulWidget {
  const RemovalListScreen({super.key});

  @override
  State<RemovalListScreen> createState() => _RemovalListScreenState();
}

class _RemovalListScreenState extends State<RemovalListScreen> {
  final _removalService = RemovalService();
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
          _grouped = _groupByItem(removals);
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

  List<_GroupedRemoval> _groupByItem(List<ItemRemoval> removals) {
    final map = <String, List<ItemRemoval>>{};
    for (final r in removals) {
      map.putIfAbsent(r.itemId, () => []).add(r);
    }
    return map.entries.map((e) {
      final list = e.value;
      final totalOut = list.fold<int>(0, (sum, r) => sum + r.quantityOut);
      return _GroupedRemoval(
        itemId: e.key,
        itemTitle: list.first.itemTitle ?? '',
        itemNumber: list.first.itemNumber,
        totalOut: totalOut,
        removals: list,
        hasTemporary: list.any((r) => r.removalType == RemovalType.temporary),
      );
    }).toList()
      ..sort((a, b) => a.itemTitle.compareTo(b.itemTitle));
  }

  void _showReturnDialog(_GroupedRemoval group) {
    final temporaryRemovals = group.removals
        .where((r) => r.removalType == RemovalType.temporary)
        .toList();
    if (temporaryRemovals.isEmpty) return;

    showDialog(
      context: context,
      builder: (_) => ReturnDialog(
        itemTitle: group.itemTitle,
        removals: temporaryRemovals,
        onCompleted: _loadRemovals,
      ),
    );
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
          return _GroupedRemovalCard(
            group: group,
            onReturnTap: group.hasTemporary ? () => _showReturnDialog(group) : null,
            onItemTap: () => context.push('/items/${group.itemId}'),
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

  const _GroupedRemoval({
    required this.itemId,
    required this.itemTitle,
    required this.itemNumber,
    required this.totalOut,
    required this.removals,
    required this.hasTemporary,
  });
}

class _GroupedRemovalCard extends StatelessWidget {
  final _GroupedRemoval group;
  final VoidCallback? onReturnTap;
  final VoidCallback onItemTap;

  const _GroupedRemovalCard({
    required this.group,
    this.onReturnTap,
    required this.onItemTap,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final accent = Colors.red.shade600;
    final numberText = group.itemNumber != null
        ? toAlphaCode(group.itemNumber!)
        : '?';

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        clipBehavior: Clip.antiAlias,
        elevation: 1,
        child: InkWell(
          onTap: onItemTap,
          child: Row(
            children: [
              Container(width: 4, height: 64, color: accent),
              const SizedBox(width: 10),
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
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        group.itemTitle,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l.quantityOut(group.totalOut),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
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
              if (onReturnTap == null) ...const [
                Icon(Icons.chevron_right, size: 20),
                SizedBox(width: 8),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
