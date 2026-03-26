import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/id_format.dart';
import '../providers/household_provider.dart';

/// A search result entry with entity type, title, subtitle, and ID.
class SearchResult {
  final String id;
  final String title;
  final String? subtitle;
  final SearchResultType type;

  const SearchResult({
    required this.id,
    required this.title,
    this.subtitle,
    required this.type,
  });
}

enum SearchResultType {
  cabinet,
  box,
  item;

  IconData get icon => switch (this) {
        SearchResultType.cabinet => Icons.kitchen,
        SearchResultType.box => Icons.inventory_2,
        SearchResultType.item => Icons.label_outline,
      };

  String get label => switch (this) {
        SearchResultType.cabinet => 'Cabinet',
        SearchResultType.box => 'Box',
        SearchResultType.item => 'Item',
      };
}

/// A search bar widget that filters items, boxes, and cabinets across the
/// current household.
///
/// Features debounced text input and shows results in a dropdown list.
/// Each result displays the entity type icon, title, and location context.
class SearchBarWidget extends StatefulWidget {
  /// Called when a search result is tapped. Receives the type and entity ID.
  final void Function(SearchResultType type, String id)? onResultTap;

  /// Hint text for the search field.
  final String hintText;

  const SearchBarWidget({
    super.key,
    this.onResultTap,
    this.hintText = 'Search cabinets, boxes, items...',
  });

  @override
  State<SearchBarWidget> createState() => _SearchBarWidgetState();
}

class _SearchBarWidgetState extends State<SearchBarWidget> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  Timer? _debounce;
  List<SearchResult> _results = [];
  bool _isLoading = false;
  bool _showResults = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      setState(() {
        _showResults = _focusNode.hasFocus && _results.isNotEmpty;
      });
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    if (query.trim().isEmpty) {
      setState(() {
        _results = [];
        _showResults = false;
      });
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 350), () {
      _performSearch(query.trim());
    });
  }

  Future<void> _performSearch(String query) async {
    final householdProvider =
        Provider.of<HouseholdProvider>(context, listen: false);
    final household = householdProvider.currentHousehold;
    if (household == null) return;

    setState(() => _isLoading = true);

    try {
      final supabase = Supabase.instance.client;
      final results = <SearchResult>[];

      // Search cabinets
      final cabinetRows = await supabase
          .from('cabinets')
          .select()
          .eq('household_id', household.id)
          .ilike('title', '%$query%')
          .limit(5);

      for (final row in (cabinetRows as List)) {
        final loc = (row['location'] as String?) ?? '';
        final cn = (row['container_number'] as String?) ?? '';
        results.add(SearchResult(
          id: row['id'] as String,
          title: row['title'] as String,
          subtitle: loc.isNotEmpty ? loc : 'Cabinet ${containerAlphaCode(cn)}',
          type: SearchResultType.cabinet,
        ));
      }

      // Search boxes
      final boxRows = await supabase
          .from('boxes')
          .select()
          .eq('household_id', household.id)
          .ilike('title', '%$query%')
          .limit(5);

      for (final row in (boxRows as List)) {
        final desc = (row['description'] as String?) ?? '';
        final cn = (row['container_number'] as String?) ?? '';
        results.add(SearchResult(
          id: row['id'] as String,
          title: row['title'] as String,
          subtitle: desc.isNotEmpty ? desc : 'Box ${containerAlphaCode(cn)}',
          type: SearchResultType.box,
        ));
      }

      // Search items
      final itemRows = await supabase
          .from('items')
          .select()
          .eq('household_id', household.id)
          .ilike('title', '%$query%')
          .limit(10);

      for (final row in (itemRows as List)) {
        final desc = (row['description'] as String?) ?? '';
        results.add(SearchResult(
          id: row['id'] as String,
          title: row['title'] as String,
          subtitle: desc.isNotEmpty ? desc : null,
          type: SearchResultType.item,
        ));
      }

      if (mounted) {
        setState(() {
          _results = results;
          _showResults = results.isNotEmpty && _focusNode.hasFocus;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Search text field
        TextField(
          controller: _controller,
          focusNode: _focusNode,
          onChanged: _onSearchChanged,
          decoration: InputDecoration(
            hintText: widget.hintText,
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _isLoading
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : _controller.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _controller.clear();
                          _onSearchChanged('');
                        },
                      )
                    : null,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            filled: true,
            fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
        ),

        // Results dropdown
        if (_showResults)
          Container(
            margin: const EdgeInsets.only(top: 4),
            constraints: const BoxConstraints(maxHeight: 300),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 4),
              itemCount: _results.length,
              itemBuilder: (context, index) {
                final result = _results[index];
                return ListTile(
                  leading: Icon(result.type.icon, size: 24),
                  title: Text(
                    result.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: result.subtitle != null
                      ? Text(
                          result.subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        )
                      : null,
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      result.type.label,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                  dense: true,
                  onTap: () {
                    _focusNode.unfocus();
                    widget.onResultTap?.call(result.type, result.id);
                  },
                );
              },
            ),
          ),
      ],
    );
  }
}
