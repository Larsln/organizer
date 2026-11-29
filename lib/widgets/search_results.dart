import 'package:flutter/material.dart';
import 'package:organizer/l10n/app_localizations.dart';

import '../services/search_service.dart';
import 'code_badge.dart';

/// The hits of a search as a list; tapping one opens it.
class SearchResultsList extends StatelessWidget {
  final SearchOutcome outcome;
  final bool searching;
  final ValueChanged<SearchResult> onOpen;

  const SearchResultsList({
    super.key,
    required this.outcome,
    required this.searching,
    required this.onOpen,
  });

  String _kind(AppLocalizations l, SearchResult result) => switch (result) {
        CabinetResult(cabinet: final c) => c.location.isNotEmpty
            ? '${l.cabinetFallbackTitle} · ${c.location}'
            : l.cabinetFallbackTitle,
        BoxResult() => l.boxFallbackTitle,
        ItemResult(item: final i) => i.categories.isNotEmpty
            ? '${l.itemFallbackTitle} · ${i.categories.first}'
            : l.itemFallbackTitle,
      };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    if (outcome.results.isEmpty) {
      return Center(
        child: searching
            ? const CircularProgressIndicator()
            : Text(l.noMatches,
                style: theme.textTheme.titleMedium?.copyWith(color: muted)),
      );
    }

    return ListView(
      // Newest keystrokes re-run the search; keep what is shown meanwhile.
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        for (final result in outcome.results)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: Icon(
                switch (result) {
                  CabinetResult() => Icons.kitchen_outlined,
                  BoxResult() => Icons.inventory_2_outlined,
                  ItemResult() => Icons.sell_outlined,
                },
                color: muted,
              ),
              title: Text(result.title,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(_kind(l, result)),
              trailing: CodeBadge(code: result.alphaCode),
              onTap: () => onOpen(result),
            ),
          ),
      ],
    );
  }
}
