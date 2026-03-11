import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../providers/household_provider.dart';

/// A chip-based tag input widget.
///
/// Shows existing tags as chips with delete buttons, provides a text field
/// to add new tags, and suggests existing tags from the household.
class TagInput extends StatefulWidget {
  final List<String> tags;
  final ValueChanged<List<String>> onChanged;
  final String hintText;

  const TagInput({
    super.key,
    required this.tags,
    required this.onChanged,
    this.hintText = 'Add tag...',
  });

  @override
  State<TagInput> createState() => _TagInputState();
}

class _TagInputState extends State<TagInput> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  List<String> _suggestions = [];
  bool _showSuggestions = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      if (!_focusNode.hasFocus) {
        setState(() => _showSuggestions = false);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _addTag(String tag) {
    final trimmed = tag.trim().toLowerCase();
    if (trimmed.isEmpty) return;
    if (widget.tags.contains(trimmed)) return;

    final updated = [...widget.tags, trimmed];
    widget.onChanged(updated);
    _controller.clear();
    setState(() => _showSuggestions = false);
  }

  void _removeTag(String tag) {
    final updated = widget.tags.where((t) => t != tag).toList();
    widget.onChanged(updated);
  }

  Future<void> _loadSuggestions(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        _suggestions = [];
        _showSuggestions = false;
      });
      return;
    }

    final householdProvider =
        Provider.of<HouseholdProvider>(context, listen: false);
    final household = householdProvider.currentHousehold;
    if (household == null) return;

    try {
      final supabase = Supabase.instance.client;
      // Query items for tags matching the query in this household
      final rows = await supabase
          .from('items')
          .select('tags')
          .eq('household_id', household.id)
          .limit(50);

      final allTags = <String>{};
      for (final row in (rows as List)) {
        final tags = (row['tags'] as List<dynamic>?) ?? [];
        for (final tag in tags) {
          final t = tag.toString().toLowerCase();
          if (t.contains(query.toLowerCase()) && !widget.tags.contains(t)) {
            allTags.add(t);
          }
        }
      }

      if (mounted) {
        setState(() {
          _suggestions = allTags.toList()..sort();
          _showSuggestions = _suggestions.isNotEmpty && _focusNode.hasFocus;
        });
      }
    } catch (_) {
      // Silently fail
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Existing tags as chips
        if (widget.tags.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: widget.tags.map((tag) {
                return Chip(
                  label: Text(tag),
                  deleteIcon: const Icon(Icons.close, size: 16),
                  onDeleted: () => _removeTag(tag),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                );
              }).toList(),
            ),
          ),

        // Text input
        TextField(
          controller: _controller,
          focusNode: _focusNode,
          decoration: InputDecoration(
            hintText: widget.hintText,
            isDense: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            suffixIcon: IconButton(
              icon: const Icon(Icons.add, size: 20),
              onPressed: () => _addTag(_controller.text),
            ),
          ),
          onChanged: _loadSuggestions,
          onSubmitted: (value) {
            _addTag(value);
            _focusNode.requestFocus();
          },
        ),

        // Suggestions dropdown
        if (_showSuggestions)
          Container(
            margin: const EdgeInsets.only(top: 4),
            constraints: const BoxConstraints(maxHeight: 150),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 4),
              itemCount: _suggestions.length,
              itemBuilder: (context, index) {
                final suggestion = _suggestions[index];
                return ListTile(
                  dense: true,
                  title: Text(suggestion),
                  leading: const Icon(Icons.tag, size: 18),
                  onTap: () => _addTag(suggestion),
                );
              },
            ),
          ),
      ],
    );
  }
}
