import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/category_tag_provider.dart';
import '../providers/household_provider.dart';
import '../services/category_tag_service.dart';
import '../l10n/app_localizations.dart';

/// A tappable field that opens a bottom sheet for multi-select category picking.
class MultiCategoryPickerField extends StatelessWidget {
  final List<String> selected;
  final ValueChanged<List<String>> onChanged;

  const MultiCategoryPickerField({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context)!;
    final provider = context.watch<CategoryTagProvider>();
    final householdId =
        Provider.of<HouseholdProvider>(context, listen: false)
                .currentHousehold
                ?.id ??
            '';
    final customCategories = provider.categories.map((c) => c.name).toList();

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final result = await showModalBottomSheet<List<String>>(
          context: context,
          isScrollControlled: true,
          builder: (_) => _MultiCategoryPickerSheet(
            selected: selected,
            householdId: householdId,
            customCategories: customCategories,
            onReload: () => provider.load(householdId),
          ),
        );
        if (result != null) onChanged(result);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          border: Border.all(color: theme.colorScheme.outline),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(Icons.category_outlined,
                color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(
              child: selected.isEmpty
                  ? Text(
                      l.noCategoryOption,
                      style: theme.textTheme.bodyLarge
                          ?.copyWith(color: theme.hintColor),
                    )
                  : Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: selected
                          .map((c) => Chip(
                                label: Text(c),
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                visualDensity: VisualDensity.compact,
                              ))
                          .toList(),
                    ),
            ),
            Icon(Icons.chevron_right,
                color: theme.colorScheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _MultiCategoryPickerSheet extends StatefulWidget {
  final List<String> selected;
  final String householdId;
  final List<String> customCategories;
  final VoidCallback onReload;

  const _MultiCategoryPickerSheet({
    required this.selected,
    required this.householdId,
    required this.customCategories,
    required this.onReload,
  });

  @override
  State<_MultiCategoryPickerSheet> createState() =>
      _MultiCategoryPickerSheetState();
}

class _MultiCategoryPickerSheetState extends State<_MultiCategoryPickerSheet> {
  final _service = CategoryTagService();
  final _controller = TextEditingController();
  late List<String> _selected;
  late List<String> _allCategories;
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    _selected = List.from(widget.selected);
    _allCategories = List.from(widget.customCategories)..sort();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle(String cat) {
    setState(() {
      if (_selected.contains(cat)) {
        _selected.remove(cat);
      } else {
        _selected.add(cat);
      }
    });
  }

  Future<void> _deleteCategory(String cat) async {
    final l = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.deleteCategoryTitle),
        content: Text(l.deleteCategoryConfirm(cat)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _service.deleteCategoryByName(widget.householdId, cat);
      widget.onReload();
      if (mounted) {
        setState(() {
          _allCategories.remove(cat);
          _selected.remove(cat);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.couldNotDelete(e.toString()))),
        );
      }
    }
  }

  Future<void> _addCustom() async {
    final name = _controller.text.trim();
    if (name.isEmpty) return;
    setState(() => _adding = true);
    try {
      await _service.createCategory(widget.householdId, name);
      widget.onReload();
      if (mounted) {
        setState(() {
          if (!_allCategories.contains(name)) {
            _allCategories.add(name);
            _allCategories.sort();
          }
          if (!_selected.contains(name)) _selected.add(name);
          _controller.clear();
          _adding = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _adding = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.couldNotAdd(e.toString()))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context)!;

    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      minChildSize: 0.4,
      expand: false,
      builder: (ctx, scroll) => Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(l.categoryLabel, style: theme.textTheme.titleMedium),
                const Spacer(),
                if (_selected.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(() => _selected.clear()),
                    child: Text(l.noCategoryOption),
                  ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(_selected),
                  child: const Text('OK'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _allCategories.map((cat) {
                    return FilterChip(
                      label: Text(cat),
                      selected: _selected.contains(cat),
                      onSelected: (_) => _toggle(cat),
                      onDeleted: () => _deleteCategory(cat),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        decoration: InputDecoration(
                          hintText: l.newCategoryHint,
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                        textCapitalization: TextCapitalization.words,
                        onSubmitted: (_) => _addCustom(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _adding ? null : _addCustom,
                      child: _adding
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.add),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
