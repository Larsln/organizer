import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/box_removal.dart';
import '../widgets/expandable_fab.dart';
import '../models/item.dart';
import '../models/item_removal.dart';
import '../providers/household_provider.dart';
import '../providers/inventory_provider.dart';
import '../services/box_removal_service.dart';
import '../services/removal_service.dart' hide RemovalType;
import 'removal/box_return_dialog.dart';
import 'removal/return_dialog.dart';
import '../utils/id_format.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final household =
          context.read<HouseholdProvider>().currentHousehold;
      if (household != null) {
        context.read<InventoryProvider>().loadSummary(household.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final householdProvider = context.watch<HouseholdProvider>();
    final household = householdProvider.currentHousehold;

    if (household == null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(l.noHouseholdSelectedHome),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go('/households'),
                child: Text(l.selectHousehold),
              ),
            ],
          ),
        ),
      );
    }

    final pages = [
      _OverviewTab(householdId: household.id),
      const SizedBox.shrink(), // Scan tab – opens /scan directly
      _RemovedItemsTab(householdId: household.id),
    ];

    void goBack() {
      householdProvider.clearCurrentHousehold();
      context.pop();
    }

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) householdProvider.clearCurrentHousehold();
      },
      child: Scaffold(
      appBar: AppBar(
        title: Text(household.name),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: l.backToHouseholdsTooltip,
          onPressed: goBack,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.group_outlined),
            tooltip: l.householdSettingsTooltip,
            onPressed: () =>
                context.push('/households/${household.id}/settings'),
          ),
        ],
      ),
      body: pages[_currentIndex],
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: _currentIndex == 0
          ? ExpandableFab(
              actions: [
                ExpandableFabAction(
                  icon: Icons.kitchen,
                  label: l.createCabinet,
                  color: const Color(0xFF00897B),
                  onPressed: () => context.push('/cabinets/create'),
                ),
                ExpandableFabAction(
                  icon: Icons.inventory_2,
                  label: l.createBox,
                  color: const Color(0xFF5C6BC0),
                  onPressed: () => context.push('/boxes/create'),
                ),
                ExpandableFabAction(
                  icon: Icons.label_outline,
                  label: l.createItem,
                  color: const Color(0xFFEF6C00),
                  onPressed: () => context.push('/items/create'),
                ),
              ],
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          if (index == 1) {
            context.push('/scan');
          } else {
            setState(() => _currentIndex = index);
          }
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.dashboard_outlined),
            selectedIcon: const Icon(Icons.dashboard),
            label: l.navOverview,
          ),
          NavigationDestination(
            icon: const Icon(Icons.qr_code_scanner_outlined),
            selectedIcon: const Icon(Icons.qr_code_scanner),
            label: l.navScan,
          ),
          NavigationDestination(
            icon: const Icon(Icons.delete_outline),
            selectedIcon: const Icon(Icons.delete),
            label: l.navRemoved,
          ),
        ],
      ),
    ));
  }
}

class _OverviewTab extends StatelessWidget {
  final String householdId;

  const _OverviewTab({required this.householdId});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final inventoryProvider = context.watch<InventoryProvider>();
    final colorScheme = Theme.of(context).colorScheme;

    final recentItems = [...inventoryProvider.items]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final topItems = recentItems.take(5).toList();

    return RefreshIndicator(
      onRefresh: () => inventoryProvider.loadSummary(householdId),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Search bar
          SearchBar(
            hintText: l.searchBarHint,
            leading: const Padding(
              padding: EdgeInsets.only(left: 8),
              child: Icon(Icons.search),
            ),
            padding: WidgetStateProperty.all(
              const EdgeInsets.symmetric(horizontal: 8),
            ),
            onTap: () => context.push('/search'),
          ),
          const SizedBox(height: 24),

          // Summary cards
          Text(
            l.summarySection,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 12),

          if (inventoryProvider.isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(),
              ),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: _SummaryCard(
                    icon: Icons.kitchen,
                    label: l.cabinetsTitle,
                    count: inventoryProvider.cabinetCount,
                    color: colorScheme.primaryContainer,
                    onColor: colorScheme.onPrimaryContainer,
                    onTap: () => context.push('/cabinets'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SummaryCard(
                    icon: Icons.inbox,
                    label: l.boxesTitle,
                    count: inventoryProvider.boxCount,
                    color: colorScheme.secondaryContainer,
                    onColor: colorScheme.onSecondaryContainer,
                    onTap: () => context.push('/boxes'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SummaryCard(
                    icon: Icons.inventory_2,
                    label: l.itemsTitle,
                    count: inventoryProvider.itemCount,
                    color: colorScheme.tertiaryContainer,
                    onColor: colorScheme.onTertiaryContainer,
                    onTap: () => context.push('/items'),
                  ),
                ),
              ],
            ),
          ],

          if (inventoryProvider.error != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Card(
                color: colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline,
                          color: colorScheme.onErrorContainer),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          inventoryProvider.error!,
                          style: TextStyle(color: colorScheme.onErrorContainer),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          const SizedBox(height: 28),

          // Recently added
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l.recentItemsSection,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              if (topItems.isNotEmpty)
                TextButton(
                  onPressed: () => context.push('/items'),
                  child: Text(l.showAll),
                ),
            ],
          ),
          const SizedBox(height: 8),

          if (!inventoryProvider.isLoading && topItems.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.inventory_2_outlined,
                        size: 48, color: colorScheme.onSurfaceVariant),
                    const SizedBox(height: 12),
                    Text(l.recentItemsEmpty,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            )),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => context.push('/items/create'),
                      icon: const Icon(Icons.add),
                      label: Text(l.addItem),
                    ),
                  ],
                ),
              ),
            )
          else
            ...topItems.map((item) => _RecentItemTile(item: item)),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final int count;
  final Color color;
  final Color onColor;
  final VoidCallback? onTap;

  const _SummaryCard({
    required this.icon,
    required this.label,
    required this.count,
    required this.color,
    required this.onColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: color,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(icon, color: onColor, size: 28),
              const SizedBox(height: 8),
              Text(
                count.toString(),
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: onColor,
                    ),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: onColor,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentItemTile extends StatelessWidget {
  final Item item;

  const _RecentItemTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: () => context.push('/items/${item.id}'),
        leading: CircleAvatar(
          backgroundColor: colorScheme.primaryContainer,
          child: Text(
            toAlphaCode(item.itemNumber),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: colorScheme.onPrimaryContainer,
            ),
          ),
        ),
        title: Text(item.title,
            style: const TextStyle(fontWeight: FontWeight.w500)),
        subtitle: item.tags.isNotEmpty
            ? Wrap(
                spacing: 4,
                children: item.tags
                    .take(3)
                    .map((t) => Chip(
                          label: Text(t,
                              style: const TextStyle(fontSize: 11)),
                          padding: EdgeInsets.zero,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        ))
                    .toList(),
              )
            : null,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${item.quantity}×',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}

class _RemovedItemsTab extends StatefulWidget {
  final String householdId;

  const _RemovedItemsTab({required this.householdId});

  @override
  State<_RemovedItemsTab> createState() => _RemovedItemsTabState();
}

class _RemovedItemsTabState extends State<_RemovedItemsTab>
    with SingleTickerProviderStateMixin {
  final _removalService = RemovalService();
  final _boxRemovalService = BoxRemovalService();

  List<ItemRemoval> _itemRemovals = [];
  List<BoxRemoval> _boxRemovals = [];
  bool _isLoading = true;
  String? _error;
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadRemovals();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadRemovals() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _removalService.getActiveRemovals(widget.householdId),
        _boxRemovalService.getActiveBoxRemovals(widget.householdId),
      ]);
      if (mounted) {
        setState(() {
          _itemRemovals = results[0] as List<ItemRemoval>;
          _boxRemovals = results[1] as List<BoxRemoval>;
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
        onCompleted: _loadRemovals,
      ),
    );
  }

  void _showBoxReturnDialog(BoxRemoval removal) {
    showDialog(
      context: context,
      builder: (ctx) => BoxReturnDialog(
        removal: removal,
        onCompleted: _loadRemovals,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_error!, style: TextStyle(color: colorScheme.error)),
            const SizedBox(height: 16),
            FilledButton(onPressed: _loadRemovals, child: Text(l.retry)),
          ],
        ),
      );
    }

    return Column(
      children: [
        TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: l.tabAll),
            Tab(text: l.itemsTitle),
            Tab(text: l.boxesTitle),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              // Alle
              _buildCombinedList(l, colorScheme),
              // Gegenstände
              _buildItemList(l, colorScheme),
              // Kisten
              _buildBoxList(l, colorScheme),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCombinedList(AppLocalizations l, ColorScheme colorScheme) {
    if (_itemRemovals.isEmpty && _boxRemovals.isEmpty) {
      return _buildEmpty(l, colorScheme, l.noRemovedItems, l.noRemovedItemsSubtitle);
    }
    return RefreshIndicator(
      onRefresh: _loadRemovals,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ..._itemRemovals.map((r) => _ItemRemovalCard(
                removal: r,
                onReturnTap: () => _showReturnDialog(r),
              )),
          ..._boxRemovals.map((r) => _BoxRemovalCard(
                removal: r,
                onReturnTap: () => _showBoxReturnDialog(r),
              )),
        ],
      ),
    );
  }

  Widget _buildItemList(AppLocalizations l, ColorScheme colorScheme) {
    if (_itemRemovals.isEmpty) {
      return _buildEmpty(l, colorScheme, l.noRemovedItems, l.noRemovedItemsSubtitle);
    }
    return RefreshIndicator(
      onRefresh: _loadRemovals,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: _itemRemovals
            .map((r) => _ItemRemovalCard(
                  removal: r,
                  onReturnTap: () => _showReturnDialog(r),
                ))
            .toList(),
      ),
    );
  }

  Widget _buildBoxList(AppLocalizations l, ColorScheme colorScheme) {
    if (_boxRemovals.isEmpty) {
      return _buildEmpty(l, colorScheme, l.noRemovedBoxes, l.noRemovedBoxesSubtitle);
    }
    return RefreshIndicator(
      onRefresh: _loadRemovals,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: _boxRemovals
            .map((r) => _BoxRemovalCard(
                  removal: r,
                  onReturnTap: () => _showBoxReturnDialog(r),
                ))
            .toList(),
      ),
    );
  }

  Widget _buildEmpty(AppLocalizations l, ColorScheme colorScheme,
      String title, String subtitle) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.assignment_return_outlined,
              size: 64, color: colorScheme.onSurfaceVariant),
          const SizedBox(height: 16),
          Text(title,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(color: colorScheme.onSurfaceVariant)),
          const SizedBox(height: 8),
          Text(subtitle,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _ItemRemovalCard extends StatelessWidget {
  final ItemRemoval removal;
  final VoidCallback onReturnTap;

  const _ItemRemovalCard({required this.removal, required this.onReturnTap});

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
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () => context.push('/items/${removal.itemId}'),
                  child: Text(
                    removal.itemTitle ?? 'Item ${removal.itemNumber != null ? toAlphaCode(removal.itemNumber!) : ''}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(l.quantityOut(removal.quantityOut),
                    style: theme.textTheme.bodySmall),
                if (removal.reason != null && removal.reason!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(l.reasonPrefix(removal.reason!),
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: colorScheme.onSurfaceVariant)),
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
}

class _BoxRemovalCard extends StatelessWidget {
  final BoxRemoval removal;
  final VoidCallback onReturnTap;

  const _BoxRemovalCard({required this.removal, required this.onReturnTap});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: colorScheme.secondaryContainer,
            child: Row(
              children: [
                Icon(Icons.inventory_2,
                    size: 16, color: colorScheme.onSecondaryContainer),
                const SizedBox(width: 8),
                Text(
                  l.boxFallbackTitle,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSecondaryContainer,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () => context.push('/boxes/${removal.boxId}'),
                  child: Text(
                    removal.boxTitle ?? 'Box ${removal.boxNumber != null ? containerAlphaCode(removal.boxNumber!) : ''}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colorScheme.primary,
                    ),
                  ),
                ),
                if (removal.reason != null && removal.reason!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(l.reasonPrefix(removal.reason!),
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: colorScheme.onSurfaceVariant)),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: onReturnTap,
                    icon: const Icon(Icons.input, size: 18),
                    label: Text(l.returnBox),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
