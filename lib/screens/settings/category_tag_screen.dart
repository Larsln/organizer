import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/category_tag_provider.dart';
import '../../providers/household_provider.dart';
import '../../services/category_tag_service.dart';

class CategoryTagScreen extends StatefulWidget {
  const CategoryTagScreen({super.key});

  @override
  State<CategoryTagScreen> createState() => _CategoryTagScreenState();
}

class _CategoryTagScreenState extends State<CategoryTagScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Categories & Tags'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Item Categories'),
            Tab(text: 'Box Categories'),
            Tab(text: 'Tags'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _LabelTab(entityType: 'item', isTag: false),
          _LabelTab(entityType: 'box', isTag: false),
          _LabelTab(entityType: null, isTag: true),
        ],
      ),
    );
  }
}

class _LabelTab extends StatefulWidget {
  /// 'item', 'box', or null (for tags)
  final String? entityType;
  final bool isTag;

  const _LabelTab({required this.entityType, required this.isTag});

  @override
  State<_LabelTab> createState() => _LabelTabState();
}

class _LabelTabState extends State<_LabelTab>
    with AutomaticKeepAliveClientMixin {
  final _service = CategoryTagService();
  final _controller = TextEditingController();
  bool _saving = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<LabelEntry> _entries(CategoryTagProvider provider) {
    if (widget.isTag) return provider.tags;
    if (widget.entityType == 'item') return provider.itemCategories;
    return provider.boxCategories;
  }

  Future<void> _add() async {
    final name = _controller.text.trim();
    if (name.isEmpty) return;

    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;

    setState(() => _saving = true);
    try {
      if (widget.isTag) {
        await _service.createTag(household.id, name);
      } else {
        await _service.createCategory(household.id, name, widget.entityType!);
      }
      _controller.clear();
      if (mounted) {
        await Provider.of<CategoryTagProvider>(context, listen: false)
            .load(household.id);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not add: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete(LabelEntry entry) async {
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;

    try {
      if (widget.isTag) {
        await _service.deleteTag(entry.id);
      } else {
        await _service.deleteCategory(entry.id);
      }
      if (mounted) {
        await Provider.of<CategoryTagProvider>(context, listen: false)
            .load(household.id);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<CategoryTagProvider>();
    final entries = _entries(provider);

    return Column(
      children: [
        // Add field
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    hintText: widget.isTag ? 'New tag…' : 'New category…',
                    border: const OutlineInputBorder(),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                  ),
                  onSubmitted: (_) => _add(),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _saving ? null : _add,
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Add'),
              ),
            ],
          ),
        ),

        const Divider(height: 1),

        // List
        if (!provider.loaded)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (entries.isEmpty)
          const Expanded(
            child: Center(
              child: Text(
                'No entries yet.\nAdd one above.',
                textAlign: TextAlign.center,
              ),
            ),
          )
        else
          Expanded(
            child: ListView.builder(
              itemCount: entries.length,
              itemBuilder: (context, index) {
                final entry = entries[index];
                return ListTile(
                  title: Text(entry.name),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Delete',
                    onPressed: () => _delete(entry),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
