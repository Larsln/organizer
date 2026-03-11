import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/box.dart';
import '../../providers/household_provider.dart';
import '../../services/box_service.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/entity_card.dart';

class BoxListScreen extends StatefulWidget {
  const BoxListScreen({super.key});

  @override
  State<BoxListScreen> createState() => _BoxListScreenState();
}

class _BoxListScreenState extends State<BoxListScreen> {
  final _boxService = BoxService();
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
          _error = 'Failed to load boxes.';
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Boxes'),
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
            FilledButton(onPressed: _loadBoxes, child: const Text('Retry')),
          ],
        ),
      );
    }

    if (_boxes.isEmpty) {
      return EmptyState(
        icon: Icons.inventory_2,
        title: 'No boxes yet',
        subtitle: 'Create your first box to start organizing items.',
        actionLabel: 'Create Box',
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
            ),
          );
        },
      ),
    );
  }
}
