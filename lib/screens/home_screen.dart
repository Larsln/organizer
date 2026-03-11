import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/item_removal.dart';
import '../providers/auth_provider.dart';
import '../providers/household_provider.dart';
import '../providers/inventory_provider.dart';
import '../services/removal_service.dart' hide RemovalType;
import 'removal/return_dialog.dart';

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
    final householdProvider = context.watch<HouseholdProvider>();
    final household = householdProvider.currentHousehold;

    if (household == null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('No household selected.'),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go('/households'),
                child: const Text('Select Household'),
              ),
            ],
          ),
        ),
      );
    }

    final pages = [
      _OverviewTab(householdId: household.id),
      const _ScanTab(),
      _RemovedItemsTab(householdId: household.id),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(household.name),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back to households',
          onPressed: () {
            householdProvider.clearCurrentHousehold();
            context.go('/households');
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Household Settings',
            onPressed: () =>
                context.push('/households/${household.id}/settings'),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Sign Out',
            onPressed: () async {
              await context.read<AuthProvider>().signOut();
              if (context.mounted) {
                context.go('/login');
              }
            },
          ),
        ],
      ),
      body: pages[_currentIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Overview',
          ),
          NavigationDestination(
            icon: Icon(Icons.qr_code_scanner_outlined),
            selectedIcon: Icon(Icons.qr_code_scanner),
            label: 'Scan',
          ),
          NavigationDestination(
            icon: Icon(Icons.delete_outline),
            selectedIcon: Icon(Icons.delete),
            label: 'Removed',
          ),
        ],
      ),
    );
  }
}

class _OverviewTab extends StatelessWidget {
  final String householdId;

  const _OverviewTab({required this.householdId});

  @override
  Widget build(BuildContext context) {
    final inventoryProvider = context.watch<InventoryProvider>();
    final colorScheme = Theme.of(context).colorScheme;

    return RefreshIndicator(
      onRefresh: () => inventoryProvider.loadSummary(householdId),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Search bar
          SearchBar(
            hintText: 'Search items, boxes, cabinets...',
            leading: const Padding(
              padding: EdgeInsets.only(left: 8),
              child: Icon(Icons.search),
            ),
            padding: WidgetStateProperty.all(
              const EdgeInsets.symmetric(horizontal: 8),
            ),
            onTap: () => context.push('/items'),
          ),
          const SizedBox(height: 24),

          // Summary cards
          Text(
            'Summary',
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
                    label: 'Cabinets',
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
                    label: 'Boxes',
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
                    label: 'Items',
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
                          style: TextStyle(
                            color: colorScheme.onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          const SizedBox(height: 24),

          // Quick access
          Text(
            'Quick Access',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 12),

          _QuickAccessTile(
            icon: Icons.kitchen,
            title: 'Cabinets',
            subtitle: 'View and manage cabinets',
            onTap: () => context.push('/cabinets'),
          ),
          _QuickAccessTile(
            icon: Icons.inbox,
            title: 'Boxes',
            subtitle: 'View and manage boxes',
            onTap: () => context.push('/boxes'),
          ),
          _QuickAccessTile(
            icon: Icons.inventory_2,
            title: 'Items',
            subtitle: 'View and manage items',
            onTap: () => context.push('/items'),
          ),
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
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: onColor,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickAccessTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _QuickAccessTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: colorScheme.secondaryContainer,
          child: Icon(icon, color: colorScheme.onSecondaryContainer),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class _ScanTab extends StatelessWidget {
  const _ScanTab();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.qr_code_scanner,
            size: 64,
            color: colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          Text(
            'Scan QR Code',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Point your camera at a QR code\nto find an item or box.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => context.push('/scan'),
            icon: const Icon(Icons.camera_alt),
            label: const Text('Open Scanner'),
          ),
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

class _RemovedItemsTabState extends State<_RemovedItemsTab> {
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
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final removals =
          await _removalService.getActiveRemovals(widget.householdId);
      if (mounted) {
        setState(() {
          _activeRemovals = removals;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Failed to load removals.';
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

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_error!,
                style: TextStyle(color: colorScheme.error)),
            const SizedBox(height: 16),
            FilledButton(
                onPressed: _loadRemovals, child: const Text('Retry')),
          ],
        ),
      );
    }

    if (_activeRemovals.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.assignment_return_outlined,
              size: 64,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              'No removed items',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'Temporarily removed items will appear here.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadRemovals,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _activeRemovals.length,
        itemBuilder: (context, index) {
          final removal = _activeRemovals[index];
          final isTemporary =
              removal.removalType == RemovalType.temporary;
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
                        isTemporary ? 'Temporary' : 'Permanent',
                        style:
                            Theme.of(context).textTheme.labelMedium?.copyWith(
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
                          removal.itemTitle ??
                              'Item #${removal.itemNumber ?? ''}',
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: colorScheme.primary,
                              ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text('Quantity out: ${removal.quantityOut}',
                          style: Theme.of(context).textTheme.bodySmall),
                      if (removal.reason != null &&
                          removal.reason!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Reason: ${removal.reason}',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                        ),
                      ],
                      if (isTemporary && !removal.isFullyReturned) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: () => _showReturnDialog(removal),
                            icon: const Icon(Icons.assignment_return, size: 18),
                            label: const Text('Return'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
