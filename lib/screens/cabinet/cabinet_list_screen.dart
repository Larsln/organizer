import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/cabinet.dart';
import '../../providers/household_provider.dart';
import '../../services/box_service.dart';
import '../../services/cabinet_service.dart';
import '../../services/item_service.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/entity_card.dart';
import 'package:organizer/l10n/app_localizations.dart';

class CabinetListScreen extends StatefulWidget {
  const CabinetListScreen({super.key});

  @override
  State<CabinetListScreen> createState() => _CabinetListScreenState();
}

class _CabinetListScreenState extends State<CabinetListScreen> {
  final _cabinetService = CabinetService();
  final _boxService = BoxService();
  final _itemService = ItemService();
  List<Cabinet> _cabinets = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCabinets();
  }

  Future<void> _loadCabinets() async {
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final cabinets = await _cabinetService.getCabinets(household.id);
      if (mounted) {
        setState(() {
          _cabinets = cabinets;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = AppLocalizations.of(context)!.failedToLoadCabinets;
          _isLoading = false;
        });
      }
    }
  }

  void _showCardMenu(Cabinet cabinet) {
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
                await context.push('/cabinets/${cabinet.id}/edit');
                _loadCabinets();
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: Text(l.delete, style: const TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.of(ctx).pop();
                _deleteCabinet(cabinet);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteCabinet(Cabinet cabinet) async {
    final l = AppLocalizations.of(context)!;
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;

    // Fetch content to show in dialog
    final boxes = await _boxService.getBoxes(household.id, cabinetId: cabinet.id);
    final items = await _itemService.getItems(household.id, cabinetId: cabinet.id);
    if (!mounted) return;

    final hasContent = boxes.isNotEmpty || items.isNotEmpty;
    final deleteContents = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.deleteCabinet),
        content: Text(hasContent
            ? l.deleteCabinetConfirm(boxes.length, items.length)
            : l.deleteCabinetEmpty),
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
        await _itemService.deleteItemsByCabinet(cabinet.id);
        for (final box in boxes) {
          await _itemService.deleteItemsByBox(box.id);
        }
        await _boxService.deleteBoxesByCabinet(cabinet.id);
      } else {
        await _boxService.unassignBoxesFromCabinet(cabinet.id);
        await _itemService.unassignItemsFromCabinet(cabinet.id);
      }
      await _cabinetService.deleteCabinet(cabinet.id);
      if (mounted) {
        _loadCabinets();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.failedToDeleteCabinet)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.cabinetsTitle),
      ),
      body: _buildBody(),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await context.push('/cabinets/create');
          _loadCabinets();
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
            FilledButton(
              onPressed: _loadCabinets,
              child: Text(l.retry),
            ),
          ],
        ),
      );
    }

    if (_cabinets.isEmpty) {
      return EmptyState(
        icon: Icons.kitchen,
        title: l.noCabinetsYet,
        subtitle: l.noCabinetsSubtitle,
        actionLabel: l.createCabinet,
        onAction: () async {
          await context.push('/cabinets/create');
          _loadCabinets();
        },
      );
    }

    return RefreshIndicator(
      onRefresh: _loadCabinets,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _cabinets.length,
        itemBuilder: (context, index) {
          final cabinet = _cabinets[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CabinetCard(
              cabinet: cabinet,
              onTap: () async {
                await context.push('/cabinets/${cabinet.id}');
                _loadCabinets();
              },
              onLongPress: () => _showCardMenu(cabinet),
            ),
          );
        },
      ),
    );
  }
}
