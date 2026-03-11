import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/cabinet.dart';
import '../../providers/household_provider.dart';
import '../../services/cabinet_service.dart';
import '../../widgets/empty_state.dart';

class CabinetListScreen extends StatefulWidget {
  const CabinetListScreen({super.key});

  @override
  State<CabinetListScreen> createState() => _CabinetListScreenState();
}

class _CabinetListScreenState extends State<CabinetListScreen> {
  final _cabinetService = CabinetService();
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
          _error = 'Failed to load cabinets.';
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cabinets'),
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
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_cabinets.isEmpty) {
      return EmptyState(
        icon: Icons.kitchen,
        title: 'No cabinets yet',
        subtitle: 'Create your first cabinet to start organizing.',
        actionLabel: 'Create Cabinet',
        onAction: () async {
          await context.push('/cabinets/create');
          _loadCabinets();
        },
      );
    }

    return RefreshIndicator(
      onRefresh: _loadCabinets,
      child: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.4,
        ),
        itemCount: _cabinets.length,
        itemBuilder: (context, index) {
          final cabinet = _cabinets[index];
          return _CabinetGridCard(
            cabinet: cabinet,
            onTap: () async {
              await context.push('/cabinets/${cabinet.id}');
              _loadCabinets();
            },
          );
        },
      ),
    );
  }
}

class _CabinetGridCard extends StatelessWidget {
  final Cabinet cabinet;
  final VoidCallback? onTap;

  const _CabinetGridCard({required this.cabinet, this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.kitchen, color: colorScheme.tertiary, size: 24),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: colorScheme.tertiaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '#${cabinet.containerNumber}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onTertiaryContainer,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                cabinet.title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (cabinet.location != null) ...[
                const SizedBox(height: 4),
                Text(
                  cabinet.location!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
