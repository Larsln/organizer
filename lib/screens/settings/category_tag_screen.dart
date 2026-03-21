import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/category_tag_provider.dart';
import '../../providers/household_provider.dart';
import '../../services/category_tag_service.dart';
import 'package:organizer/l10n/app_localizations.dart';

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
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.categoriesAndTagsTitle),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: l.categoryLabel),
            Tab(text: l.tabTags),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _LabelTab(entityType: 'shared', isTag: false),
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
    return provider.categories;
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
        await _service.createCategory(household.id, name);
      }
      _controller.clear();
      if (mounted) {
        await Provider.of<CategoryTagProvider>(context, listen: false)
            .load(household.id);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.couldNotAdd(e.toString()))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete(LabelEntry entry) async {
    final l = AppLocalizations.of(context)!;
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;

    if (!widget.isTag) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l.deleteCategoryTitle),
          content: Text(l.deleteCategoryConfirm(entry.name)),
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
    }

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
          SnackBar(content: Text(AppLocalizations.of(context)!.couldNotDelete(e.toString()))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l = AppLocalizations.of(context)!;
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
                    hintText: widget.isTag ? l.newTagHint : l.newCategoryHint,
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
                    : Text(l.add),
              ),
            ],
          ),
        ),

        const Divider(height: 1),

        // List
        if (!provider.loaded)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (entries.isEmpty)
          Expanded(
            child: Center(
              child: Text(
                l.noEntriesYet,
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
                    tooltip: l.deleteTooltip,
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
