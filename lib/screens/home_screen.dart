import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/box.dart';
import '../models/box_removal.dart';
import '../models/cabinet.dart';
import '../widgets/entity_card.dart';
import '../widgets/expandable_fab.dart';
import '../models/item.dart';
import '../models/item_removal.dart';
import '../providers/household_provider.dart';
import '../services/box_removal_service.dart';
import '../services/box_service.dart';
import '../services/cabinet_service.dart';
import '../services/item_location_service.dart';
import '../services/item_service.dart';
import '../services/removal_service.dart';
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

class _OverviewTab extends StatefulWidget {
  final String householdId;

  const _OverviewTab({required this.householdId});

  @override
  State<_OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<_OverviewTab>
    with SingleTickerProviderStateMixin {
  final _cabinetService = CabinetService();
  final _boxService = BoxService();
  final _locationService = ItemLocationService();

  late final TabController _tabController;
  List<Cabinet> _cabinets = [];
  List<ItemBox> _freeBoxes = [];
  List<Item> _freeItems = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _cabinetService.getCabinets(widget.householdId),
        _boxService.getBoxes(widget.householdId, looseOnly: true),
        _locationService.getDistributedLooseItems(),
      ]);
      if (mounted) {
        setState(() {
          _cabinets = results[0] as List<Cabinet>;
          _freeBoxes = results[1] as List<ItemBox>;
          _freeItems = results[2] as List<Item>;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        // Search bar
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: SearchBar(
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
        ),
        TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: l.tabCabinets),
            Tab(text: l.tabFreeBoxes),
            Tab(text: l.tabFreeItems),
          ],
        ),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(_error!,
                              style: TextStyle(color: colorScheme.error)),
                          const SizedBox(height: 16),
                          FilledButton(
                              onPressed: _loadData, child: Text(l.retry)),
                        ],
                      ),
                    )
                  : TabBarView(
                      controller: _tabController,
                      children: [
                        _buildCabinetList(l, colorScheme),
                        _buildFreeBoxList(l, colorScheme),
                        _buildFreeItemList(l, colorScheme),
                      ],
                    ),
        ),
      ],
    );
  }

  Widget _buildCabinetList(AppLocalizations l, ColorScheme colorScheme) {
    if (_cabinets.isEmpty) {
      return _buildEmpty(
        colorScheme,
        Icons.kitchen_outlined,
        l.noCabinetsYet,
        l.noCabinetsSubtitle,
      );
    }
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _cabinets.length,
        itemBuilder: (context, index) {
          final cabinet = _cabinets[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CabinetCard(
              cabinet: cabinet,
              onTap: () async {
                await context.push('/cabinets/${cabinet.id}');
                _loadData();
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildFreeBoxList(AppLocalizations l, ColorScheme colorScheme) {
    if (_freeBoxes.isEmpty) {
      return _buildEmpty(
        colorScheme,
        Icons.inventory_2_outlined,
        l.noFreeBoxes,
        l.noFreeBoxesSubtitle,
      );
    }
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _freeBoxes.length,
        itemBuilder: (context, index) {
          final box = _freeBoxes[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: BoxCard(
              box: box,
              onTap: () async {
                await context.push('/boxes/${box.id}');
                _loadData();
              },
              onChanged: _loadData,
            ),
          );
        },
      ),
    );
  }

  Widget _buildFreeItemList(AppLocalizations l, ColorScheme colorScheme) {
    if (_freeItems.isEmpty) {
      return _buildEmpty(
        colorScheme,
        Icons.label_outline,
        l.noFreeItems,
        l.noFreeItemsSubtitle,
      );
    }
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _freeItems.length,
        itemBuilder: (context, index) {
          final item = _freeItems[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ItemCard(
              item: item,
              onTap: () async {
                await context.push('/items/${item.id}');
                _loadData();
              },
              onRemoved: _loadData,
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmpty(
      ColorScheme colorScheme, IconData icon, String title, String subtitle) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 64, color: colorScheme.onSurfaceVariant),
          const SizedBox(height: 16),
          Text(title,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(color: colorScheme.onSurfaceVariant)),
          const SizedBox(height: 8),
          Text(subtitle,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: colorScheme.onSurfaceVariant)),
        ],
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
  final _itemService = ItemService();

  List<_GroupedItemRemoval> _groupedItems = [];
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

  /// Groups removals by (itemId, fromCabinetId, fromBoxId) so each
  /// item+location combination gets its own entry, then sorts by item title.
  List<_GroupedItemRemoval> _groupByItemLocation(List<ItemRemoval> removals) {
    final map = <String, List<ItemRemoval>>{};
    for (final r in removals) {
      final key = '${r.itemId}|${r.fromCabinetId ?? ''}|${r.fromBoxId ?? ''}';
      map.putIfAbsent(key, () => []).add(r);
    }
    return map.entries.map((e) {
      final list = e.value;
      final first = list.first;
      final totalOut = list.fold<int>(0, (sum, r) => sum + r.quantityOut);
      return _GroupedItemRemoval(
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
        // Same item: sort by location label for consistent ordering
        return a.locationKey.compareTo(b.locationKey);
      });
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
          _groupedItems = _groupByItemLocation(results[0] as List<ItemRemoval>);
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

  void _showReturnDialog(_GroupedItemRemoval group) async {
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

  List<Widget> _buildGroupedItemCards(List<_GroupedItemRemoval> groups) {
    final widgets = <Widget>[];
    for (var i = 0; i < groups.length; i++) {
      final g = groups[i];
      final isFirst =
          i == 0 || groups[i - 1].itemId != g.itemId;
      final isLast =
          i == groups.length - 1 || groups[i + 1].itemId != g.itemId;
      widgets.add(_GroupedItemRemovalCard(
        group: g,
        onReturnTap: g.hasTemporary ? () => _showReturnDialog(g) : null,
        onItemTap: () => context.push('/items/${g.itemId}'),
        isFirstOfItem: isFirst,
        isLastOfItem: isLast,
      ));
    }
    return widgets;
  }

  Widget _buildCombinedList(AppLocalizations l, ColorScheme colorScheme) {
    if (_groupedItems.isEmpty && _boxRemovals.isEmpty) {
      return _buildEmpty(l, colorScheme, l.noRemovedItems, l.noRemovedItemsSubtitle);
    }
    return RefreshIndicator(
      onRefresh: _loadRemovals,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ..._buildGroupedItemCards(_groupedItems),
          ..._boxRemovals.map((r) => _BoxRemovalCard(
                removal: r,
                onReturnTap: () => _showBoxReturnDialog(r),
              )),
        ],
      ),
    );
  }

  Widget _buildItemList(AppLocalizations l, ColorScheme colorScheme) {
    if (_groupedItems.isEmpty) {
      return _buildEmpty(l, colorScheme, l.noRemovedItems, l.noRemovedItemsSubtitle);
    }
    return RefreshIndicator(
      onRefresh: _loadRemovals,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: _buildGroupedItemCards(_groupedItems),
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

class _GroupedItemRemoval {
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

  const _GroupedItemRemoval({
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

  /// Composite key for sorting entries of the same item.
  String get locationKey =>
      '${fromCabinetId ?? ''}|${fromBoxId ?? ''}';
}

class _GroupedItemRemovalCard extends StatelessWidget {
  final _GroupedItemRemoval group;
  final VoidCallback? onReturnTap;
  final VoidCallback onItemTap;
  /// Whether this card is the first entry for its item (shows the item badge).
  final bool isFirstOfItem;
  /// Whether this card is the last entry for its item (adds bottom margin).
  final bool isLastOfItem;

  const _GroupedItemRemovalCard({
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
    final numberText =
        group.itemNumber != null ? toAlphaCode(group.itemNumber!) : '?';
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
                // Indent for grouped entries without badge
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
                if (removal.reason.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(l.reasonPrefix(removal.reason),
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
