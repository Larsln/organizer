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
  List<ItemRemoval> _activeRemovals = [];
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
          _activeRemovals = removals;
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

  void _showReturnDialog(ItemRemoval removal) {
    showDialog(
      context: context,
      builder: (ctx) => ReturnDialog(
        removal: removal,
        onCompleted: () => _loadRemovals(),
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

    if (_activeRemovals.isEmpty) {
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
        itemCount: _activeRemovals.length,
        itemBuilder: (context, index) {
          final removal = _activeRemovals[index];
          return _RemovalCard(
            removal: removal,
            onReturnTap: () => _showReturnDialog(removal),
            onItemTap: () => context.push('/items/${removal.itemId}'),
          );
        },
      ),
    );
  }
}

class _RemovalCard extends StatelessWidget {
  final ItemRemoval removal;
  final VoidCallback onReturnTap;
  final VoidCallback onItemTap;

  const _RemovalCard({
    required this.removal,
    required this.onReturnTap,
    required this.onItemTap,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isTemporary = removal.removalType == RemovalType.temporary;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header bar
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: isTemporary
                ? colorScheme.primaryContainer
                : colorScheme.errorContainer,
            child: Row(
              children: [
                Icon(
                  isTemporary ? Icons.timer : Icons.delete_forever,
                  size: 16,
                  color: isTemporary
                      ? colorScheme.onPrimaryContainer
                      : colorScheme.onErrorContainer,
                ),
                const SizedBox(width: 8),
                Text(
                  isTemporary ? l.removalTypeTemporary : l.removalTypePermanent,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: isTemporary
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.onErrorContainer,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                Text(
                  _formatDate(removal.removedAt),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: isTemporary
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.onErrorContainer,
                  ),
                ),
              ],
            ),
          ),

          // Content
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: onItemTap,
                  child: Text(
                    removal.itemTitle ?? 'Item ${removal.itemNumber != null ? toAlphaCode(removal.itemNumber!) : ''}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l.quantityOut(removal.quantityOut),
                  style: theme.textTheme.bodySmall,
                ),
                if (removal.reason != null && removal.reason!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    l.reasonPrefix(removal.reason!),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (isTemporary && !removal.isFullyReturned) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: onReturnTap,
                      icon: const Icon(Icons.assignment_return, size: 18),
                      label: Text(l.returnButton),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }
}
