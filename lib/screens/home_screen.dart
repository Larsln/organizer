import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/box.dart';
import '../models/cabinet.dart';
import '../models/household.dart';
import '../models/item.dart';
import '../providers/household_provider.dart';
import '../services/box_removal_service.dart';
import '../services/box_service.dart';
import '../services/cabinet_service.dart';
import '../services/item_location_service.dart';
import '../services/removal_service.dart';
import '../services/field_service.dart';
import '../models/item_field.dart';
import '../theme/app_theme.dart';
import '../widgets/entity_card.dart';
import 'removal/out_tab.dart';

/// The start screen and the place "back" always ends.
///
/// One scrolling page instead of tabs: what is out, then the cabinets, then
/// whatever has no fixed place. The three things people do all the time sit
/// in a bar under the thumb: add, search, scan.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _cabinetService = CabinetService();
  final _boxService = BoxService();
  final _locationService = ItemLocationService();
  final _removalService = RemovalService();
  final _boxRemovalService = BoxRemovalService();

  bool _restoring = true;
  String? _loadedHouseholdId;

  List<Cabinet> _cabinets = [];
  List<ItemBox> _looseBoxes = [];
  List<Item> _looseItems = [];
  List<String> _outTitles = [];
  List<ExpiringItem> _expiring = [];
  int _invitations = 0;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  /// Without a household this opens the one used last; only if there is
  /// none to open does it hand over to the household list.
  Future<void> _restore() async {
    final provider = context.read<HouseholdProvider>();
    // initState runs while the tree is being built; the provider must not
    // notify its listeners before that is finished.
    await Future<void>.delayed(Duration.zero);
    final ok = await provider.restoreHousehold();
    if (!mounted) return;
    if (ok) {
      setState(() => _restoring = false);
    } else {
      context.go('/households');
    }
  }

  Future<void> _load() async {
    final householdId = _loadedHouseholdId;
    if (householdId == null) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final results = await Future.wait([
        _cabinetService.getCabinets(householdId),
        _boxService.getBoxes(householdId, looseOnly: true),
        _locationService.getDistributedLooseItems(),
        _removalService.getActiveRemovals(householdId),
        _boxRemovalService.getActiveBoxRemovals(householdId),
      ]);
      // Extras: the page works without them.
      final expiring = await FieldService()
          .getExpiring(householdId)
          .catchError((Object _) => <ExpiringItem>[]);
      if (!mounted || householdId != _loadedHouseholdId) return;
      final households = context.read<HouseholdProvider>();
      await households.loadMyInvitations();
      if (!mounted || householdId != _loadedHouseholdId) return;

      final outTitles = <String>{
        for (final r in results[3] as List) (r.itemTitle as String?) ?? '',
        for (final r in results[4] as List) (r.boxTitle as String?) ?? '',
      }..remove('');

      setState(() {
        _cabinets = results[0] as List<Cabinet>;
        _looseBoxes = results[1] as List<ItemBox>;
        _looseItems = results[2] as List<Item>;
        _outTitles = outTitles.toList();
        _expiring = expiring;
        _invitations = households.myInvitations.length;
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

  Future<void> _open(String route) async {
    await context.push(route);
    if (mounted) _load();
  }

  void _showHouseholdMenu(Household household) {
    final l = AppLocalizations.of(context)!;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.group_outlined),
              title: Text(l.householdSettingsTooltip),
              onTap: () {
                Navigator.of(ctx).pop();
                context.push('/households/${household.id}/settings');
              },
            ),
            ListTile(
              leading: const Icon(Icons.swap_horiz),
              title: Text(l.switchHousehold),
              onTap: () {
                Navigator.of(ctx).pop();
                context.push('/households');
              },
            ),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: Text(l.settings),
              onTap: () {
                Navigator.of(ctx).pop();
                context.push('/settings');
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showCreateMenu() {
    final l = AppLocalizations.of(context)!;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (icon, label, route) in [
              (Icons.sell_outlined, l.createItem, '/items/create'),
              (Icons.inventory_2_outlined, l.createBox, '/boxes/create'),
              (Icons.kitchen_outlined, l.createCabinet, '/cabinets/create'),
            ])
              ListTile(
                leading: Icon(icon),
                title: Text(label),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _open(route);
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final household = context.watch<HouseholdProvider>().currentHousehold;

    if (household == null && _restoring) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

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

    if (household.id != _loadedHouseholdId) {
      _loadedHouseholdId = household.id;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }

    return PopScope(
      // The root screen: there is nothing to go back to.
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
              children: [
                _HouseholdTitle(
                  name: household.name,
                  onTap: () => _showHouseholdMenu(household),
                ),
                const SizedBox(height: 20),
                ..._content(l),
              ],
            ),
          ),
        ),
        bottomNavigationBar: _ActionBar(
          onCreate: _showCreateMenu,
          onSearch: () => _open('/search'),
          onScan: () => _open('/scan'),
        ),
      ),
    );
  }

  List<Widget> _content(AppLocalizations l) {
    final theme = Theme.of(context);

    if (_loading && _cabinets.isEmpty && _looseBoxes.isEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.only(top: 96),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }

    if (_failed) {
      return [
        const SizedBox(height: 64),
        Text(l.homeLoadFailed, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        Center(child: FilledButton(onPressed: _load, child: Text(l.retry))),
      ];
    }

    final nothingYet =
        _cabinets.isEmpty && _looseBoxes.isEmpty && _looseItems.isEmpty;

    final today = DateTime.now();

    return [
      if (_invitations > 0) ...[
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            leading: const Icon(Icons.mail_outline),
            title: Text(l.invitationsWaiting(_invitations)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open('/invitations'),
          ),
        ),
        const SizedBox(height: 12),
      ],
      if (_outTitles.isNotEmpty) ...[
        _OutSummary(titles: _outTitles, onTap: () => _open('/removals')),
        const SizedBox(height: 24),
      ],
      if (_expiring.isNotEmpty) ...[
        _SectionTitle(l.expiringTitle),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (index, e) in _expiring.take(5).indexed) ...[
                if (index > 0) const Divider(height: 1, indent: 16),
                ListTile(
                  title: Text(e.title,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: Text(
                    switch (e.daysFrom(today)) {
                      0 => l.expiresToday,
                      < 0 => l.expiredDays(-e.daysFrom(today)),
                      _ => l.expiresInDays(e.daysFrom(today)),
                    },
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: e.daysFrom(today) <= 7
                          ? OrganizerColors.of(context).out
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  onTap: () => _open('/items/${e.itemId}'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
      ],
      if (nothingYet) ...[
        const SizedBox(height: 48),
        Icon(Icons.kitchen_outlined,
            size: 56, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(height: 16),
        Text(l.noCabinetsYet,
            textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Text(
          l.noCabinetsSubtitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ],
      if (_cabinets.isNotEmpty) ...[
        _SectionTitle(l.tabCabinets),
        for (final cabinet in _cabinets)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CabinetCard(
              cabinet: cabinet,
              onTap: () => _open('/cabinets/${cabinet.id}'),
            ),
          ),
        const SizedBox(height: 16),
      ],
      if (_looseBoxes.isNotEmpty) ...[
        _SectionTitle(l.homeLooseBoxes),
        for (final box in _looseBoxes)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: BoxCard(
              box: box,
              onTap: () => _open('/boxes/${box.id}'),
              onChanged: _load,
            ),
          ),
        const SizedBox(height: 16),
      ],
      if (_looseItems.isNotEmpty) ...[
        _SectionTitle(l.homeLooseItems),
        for (final item in _looseItems)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ItemCard(
              item: item,
              onTap: () => _open('/items/${item.id}'),
              onRemoved: _load,
            ),
          ),
      ],
    ];
  }
}

/// The household name as the page title; tapping it opens settings and
/// switching, which are needed too rarely to deserve their own buttons.
class _HouseholdTitle extends StatelessWidget {
  final String name;
  final VoidCallback onTap;

  const _HouseholdTitle({required this.name, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        key: const Key('home-household'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.headlineMedium,
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.expand_more, color: theme.colorScheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

/// One line that says what is out right now and leads to the full list.
class _OutSummary extends StatelessWidget {
  final List<String> titles;
  final VoidCallback onTap;

  const _OutSummary({required this.titles, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = OrganizerColors.of(context);
    final shown = titles.take(2).join(', ');
    final more = titles.length - 2;

    return Card(
      key: const Key('home-out'),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.outbox_outlined, color: colors.out),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.homeOutCount(titles.length),
                      style: theme.textTheme.titleMedium
                          ?.copyWith(color: colors.out),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      more > 0 ? l.homeOutMore(shown, more) : shown,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right,
                  color: theme.colorScheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

/// Add, search and scan, in reach of the thumb.
class _ActionBar extends StatelessWidget {
  final VoidCallback onCreate;
  final VoidCallback onSearch;
  final VoidCallback onScan;

  const _ActionBar({
    required this.onCreate,
    required this.onSearch,
    required this.onScan,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const height = 54.0;
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));

    return Material(
      color: scheme.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              SizedBox(
                width: height,
                height: height,
                child: IconButton.outlined(
                  key: const Key('home-create'),
                  onPressed: onCreate,
                  tooltip: l.add,
                  style: IconButton.styleFrom(
                    shape: shape,
                    side: BorderSide(color: scheme.outlineVariant),
                    backgroundColor: scheme.surfaceContainerLow,
                  ),
                  icon: const Icon(Icons.add),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Material(
                  color: scheme.surfaceContainer,
                  shape: shape.copyWith(
                    side: BorderSide(color: scheme.outlineVariant),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: const Key('home-search'),
                    onTap: onSearch,
                    child: SizedBox(
                      height: height,
                      child: Row(
                        children: [
                          const SizedBox(width: 14),
                          Icon(Icons.search, color: scheme.onSurfaceVariant),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l.homeSearch,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                  color: scheme.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: height,
                child: FilledButton.icon(
                  key: const Key('home-scan'),
                  onPressed: onScan,
                  style: FilledButton.styleFrom(shape: shape),
                  icon: const Icon(Icons.qr_code_scanner),
                  label: Text(l.navScan),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The full list of what is out, opened from the start screen.
class OutScreen extends StatelessWidget {
  const OutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final household = context.watch<HouseholdProvider>().currentHousehold;
    return Scaffold(
      appBar: AppBar(title: Text(l.navRemoved)),
      body: household == null
          ? const SizedBox.shrink()
          : OutTab(householdId: household.id),
    );
  }
}
