import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/category_tag_provider.dart';

/// A chip-based tag selector that only allows picking from predefined tags.
///
/// Selected tags are highlighted; tapping toggles selection.
/// When no tags are defined yet, shows a helper message.
class TagSelector extends StatelessWidget {
  final List<String> selected;
  final ValueChanged<List<String>> onChanged;

  const TagSelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final tags = context.watch<CategoryTagProvider>().tags;

    if (tags.isEmpty) {
      return Text(
        'No tags defined yet. Add them in Categories & Tags settings.',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      );
    }

    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: tags.map((tag) {
        final isSelected = selected.contains(tag.name);
        return FilterChip(
          label: Text(tag.name),
          selected: isSelected,
          onSelected: (value) {
            final updated = List<String>.from(selected);
            if (value) {
              updated.add(tag.name);
            } else {
              updated.remove(tag.name);
            }
            onChanged(updated);
          },
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        );
      }).toList(),
    );
  }
}
