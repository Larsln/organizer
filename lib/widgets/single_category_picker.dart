import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/category_tag_provider.dart';
import '../providers/household_provider.dart';
import '../services/category_tag_service.dart';
import '../l10n/app_localizations.dart';

/// A tappable field that opens a bottom sheet to pick a single category.
class SingleCategoryPickerField extends StatelessWidget {
  final String? selected;
  final ValueChanged<String?> onChanged;

  const SingleCategoryPickerField({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context)!;
    final householdId = Provider.of<HouseholdProvider>(context, listen: false)
            .currentHousehold
            ?.id ??
        '';
    final allNames = context.watch<CategoryTagProvider>().categories.map((c) => c.name).toList();

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final result = await showModalBottomSheet<String?>(
          context: context,
          isScrollControlled: true,
          builder: (_) => _SingleCategoryPickerSheet(
            selected: selected,
            householdId: householdId,
            allNames: allNames,
          ),
        );
        // result == null means the sheet was dismissed without confirming,
        // result == '' means "no category" was confirmed
        if (result != null) {
          onChanged(result.isEmpty ? null : result);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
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
              child: selected == null
                  ? Text(
                      l.noCategoryOption,
                      style: theme.textTheme.bodyLarge
                          ?.copyWith(color: theme.hintColor),
                    )
                  : Chip(
                      label: Text(selected!),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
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

class _SingleCategoryPickerSheet extends StatefulWidget {
  final String? selected;
  final String householdId;
  final List<String> allNames;

  const _SingleCategoryPickerSheet({
    required this.selected,
    required this.householdId,
    required this.allNames,
  });

  @override
  State<_SingleCategoryPickerSheet> createState() =>
      _SingleCategoryPickerSheetState();
}

class _SingleCategoryPickerSheetState
    extends State<_SingleCategoryPickerSheet> {
  final _service = CategoryTagService();
  final _controller = TextEditingController();
  String? _selected;
  late List<String> _allCategories;
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.selected;
    _allCategories = List.from(widget.allNames);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _addCustom() async {
    final name = _controller.text.trim();
    if (name.isEmpty) return;
    setState(() => _adding = true);
    try {
      await _service.createCategory(widget.householdId, name);
      if (mounted) {
        setState(() {
          if (!_allCategories.contains(name)) _allCategories.add(name);
          _selected = name;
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
                if (_selected != null)
                  TextButton(
                    onPressed: () => setState(() => _selected = null),
                    child: Text(l.noCategoryOption),
                  ),
                // '' signals "confirmed with no category"
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(_selected ?? ''),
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
                      selected: _selected == cat,
                      onSelected: (_) => setState(
                          () => _selected = _selected == cat ? null : cat),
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
