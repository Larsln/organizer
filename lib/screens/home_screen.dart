import 'dart:async';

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
import '../services/search_service.dart';
import '../widgets/add_menu.dart';
import '../widgets/quick_add_sheet.dart';
import '../widgets/search_results.dart';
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

  final _searchService = SearchService();
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  Timer? _searchDebounce;
  SearchOutcome _outcome = SearchOutcome.empty;
  bool _searching = false;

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
    _searchFocus.addListener(() => setState(() {}));
    _restore();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// Searching happens in place: the field stays at the bottom and the hits
  /// take over the page above it.
  bool get _searchActive =>
      _searchFocus.hasFocus || _searchController.text.isNotEmpty;

  void _onSearchChanged(String text) {
    _searchDebounce?.cancel();
    if (text.trim().isEmpty) {
      setState(() {
        _outcome = SearchOutcome.empty;
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    _searchDebounce =
        Timer(const Duration(milliseconds: 300), () => _runSearch(text));
  }

  Future<SearchOutcome> _runSearch(String text) async {
    final householdId = _loadedHouseholdId;
    if (householdId == null) return SearchOutcome.empty;
    var outcome = SearchOutcome.empty;
    try {
      outcome = await _searchService.search(householdId, text);
    } catch (_) {
      // Shown as "nothing found"; the next keystroke tries again.
    }
    if (mounted && _searchController.text == text) {
      setState(() {
        _outcome = outcome;
        _searching = false;
      });
    }
    return outcome;
  }

  /// Enter on a code that stands for exactly one thing opens it directly.
  Future<void> _onSearchSubmitted(String text) async {
    _searchDebounce?.cancel();
    final hit = (await _runSearch(text)).directHit;
    if (hit != null && mounted) _openResult(hit);
  }

  void _closeSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    _searchFocus.unfocus();
    setState(() {
      _outcome = SearchOutcome.empty;
      _searching = false;
    });
  }

  Future<void> _openResult(SearchResult result) async {
    _searchFocus.unfocus();
    await _open(result.route);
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
      // The root screen: there is nothing to go back to. Back only leaves
      // the search.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _searchActive) _closeSearch();
      },
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: _searchActive
              ? (_searchController.text.trim().isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          l.searchHint,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant),
                        ),
                      ),
                    )
                  : SearchResultsList(
                      outcome: _outcome,
                      searching: _searching,
                      onOpen: _openResult,
                    ))
              : RefreshIndicator(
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
          searchController: _searchController,
          searchFocus: _searchFocus,
          searchActive: _searchActive,
          onSearchChanged: _onSearchChanged,
          onSearchSubmitted: _onSearchSubmitted,
          onCloseSearch: _closeSearch,
          onScan: () => _open('/scan'),
          addEntries: [
            AddMenuEntry(
              icon: Icons.sell_outlined,
              label: l.createItem,
              onTap: () async {
                final added = await QuickAddSheet.show(context,
                    householdId: household.id);
                if (added && mounted) _load();
              },
            ),
            AddMenuEntry(
              icon: Icons.inventory_2_outlined,
              label: l.createBox,
              onTap: () => _open('/boxes/create'),
            ),
            AddMenuEntry(
              icon: Icons.kitchen_outlined,
              label: l.createCabinet,
              onTap: () => _open('/cabinets/create'),
            ),
          ],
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

/// Add, search and scan, in reach of the thumb. The search field is a real
/// field: typing happens here and the bar rides up on the keyboard.
class _ActionBar extends StatelessWidget {
  final TextEditingController searchController;
  final FocusNode searchFocus;
  final bool searchActive;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String> onSearchSubmitted;
  final VoidCallback onCloseSearch;
  final VoidCallback onScan;
  final List<AddMenuEntry> addEntries;

  const _ActionBar({
    required this.searchController,
    required this.searchFocus,
    required this.searchActive,
    required this.onSearchChanged,
    required this.onSearchSubmitted,
    required this.onCloseSearch,
    required this.onScan,
    required this.addEntries,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    const height = 54.0;
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: scheme.outlineVariant),
    );

    return Material(
      color: scheme.surface,
      child: Padding(
        // The bar sits on top of the keyboard while typing.
        padding: EdgeInsets.only(bottom: keyboard),
        child: SafeArea(
          top: false,
          bottom: keyboard == 0,
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, keyboard == 0 ? 4 : 8),
            child: Row(
              children: [
                if (!searchActive) ...[
                  AddSquareButton(
                    entries: addEntries,
                    tooltip: l.add,
                    size: height,
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: SizedBox(
                    height: height,
                    child: TextField(
                      key: const Key('home-search'),
                      controller: searchController,
                      focusNode: searchFocus,
                      onChanged: onSearchChanged,
                      onSubmitted: onSearchSubmitted,
                      textInputAction: TextInputAction.search,
                      autocorrect: false,
                      decoration: InputDecoration(
                        hintText: l.homeSearch,
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: searchActive
                            ? IconButton(
                                key: const Key('home-search-close'),
                                icon: const Icon(Icons.close),
                                tooltip: l.close,
                                onPressed: onCloseSearch,
                              )
                            : null,
                        filled: true,
                        fillColor: scheme.surfaceContainer,
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 12),
                        enabledBorder: border,
                        focusedBorder: border.copyWith(
                          borderSide:
                              BorderSide(color: scheme.primary, width: 2),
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
