import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/box.dart';
import '../../providers/household_provider.dart';
import '../../services/box_service.dart';
import '../../services/item_service.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/entity_card.dart';
import 'package:organizer/l10n/app_localizations.dart';

class BoxListScreen extends StatefulWidget {
  const BoxListScreen({super.key});

  @override
  State<BoxListScreen> createState() => _BoxListScreenState();
}

class _BoxListScreenState extends State<BoxListScreen> {
  final _boxService = BoxService();
  final _itemService = ItemService();
  List<ItemBox> _boxes = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadBoxes();
  }

  Future<void> _loadBoxes() async {
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final boxes = await _boxService.getBoxes(household.id);
      if (mounted) {
        setState(() {
          _boxes = boxes;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = AppLocalizations.of(context)!.failedToLoadBoxes;
          _isLoading = false;
        });
      }
    }
  }

  void _showCardMenu(ItemBox box) {
    final l = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(l.edit),
              onTap: () async {
                Navigator.of(ctx).pop();
                await context.push('/boxes/${box.id}/edit');
                _loadBoxes();
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: Text(l.delete, style: const TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.of(ctx).pop();
                _deleteBox(box);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteBox(ItemBox box) async {
    final l = AppLocalizations.of(context)!;
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;

    final childBoxes = await _boxService.getChildBoxes(box.id);
    final items = await _itemService.getItems(household.id, boxId: box.id);
    if (!mounted) return;

    final hasContent = childBoxes.isNotEmpty || items.isNotEmpty;
    final deleteContents = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.deleteBox),
        content: Text(hasContent
            ? l.deleteBoxConfirm(childBoxes.length, items.length)
            : l.deleteBoxEmpty),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l.cancel),
          ),
          if (hasContent) ...[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l.deleteKeepContents),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              child: Text(l.deleteAlsoContents),
            ),
          ] else
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              child: Text(l.delete),
            ),
        ],
      ),
    );

    if (deleteContents == null || !mounted) return;

    try {
      if (deleteContents) {
        await _itemService.deleteItemsByBox(box.id);
        for (final child in childBoxes) {
          await _itemService.deleteItemsByBox(child.id);
        }
        await _boxService.deleteChildBoxes(box.id);
      } else {
        await _boxService.unassignChildBoxes(box.id);
        await _itemService.unassignItemsFromBox(box.id);
      }
      await _boxService.deleteBox(box.id);
      if (mounted) {
        _loadBoxes();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.failedToDeleteBox)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.boxesTitle),
      ),
      body: _buildBody(),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await context.push('/boxes/create');
          _loadBoxes();
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildBody() {
    final l = AppLocalizations.of(context)!;

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: 16),
            FilledButton(onPressed: _loadBoxes, child: Text(l.retry)),
          ],
        ),
      );
    }

    if (_boxes.isEmpty) {
      return EmptyState(
        icon: Icons.inventory_2,
        title: l.noBoxesYet,
        subtitle: l.noBoxesSubtitle,
        actionLabel: l.createBox,
        onAction: () async {
          await context.push('/boxes/create');
          _loadBoxes();
        },
      );
    }

    return RefreshIndicator(
      onRefresh: _loadBoxes,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _boxes.length,
        itemBuilder: (context, index) {
          final box = _boxes[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: BoxCard(
              box: box,
              onTap: () async {
                await context.push('/boxes/${box.id}');
                _loadBoxes();
              },
              onLongPress: () => _showCardMenu(box),
            ),
          );
        },
      ),
    );
  }
}
