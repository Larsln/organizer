import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/household_provider.dart';

class HouseholdListScreen extends StatefulWidget {
  const HouseholdListScreen({super.key});

  @override
  State<HouseholdListScreen> createState() => _HouseholdListScreenState();
}

class _HouseholdListScreenState extends State<HouseholdListScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<HouseholdProvider>();
      provider.loadHouseholds();
      provider.loadMyInvitations();
    });
  }

  @override
  Widget build(BuildContext context) {
    final householdProvider = context.watch<HouseholdProvider>();
    final colorScheme = Theme.of(context).colorScheme;
    final households = householdProvider.households;
    final pendingInvitations = householdProvider.myInvitations;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Households'),
        actions: [
          IconButton(
            icon: const Icon(Icons.mail_outlined),
            tooltip: 'Invitations',
            onPressed: () => context.push('/invitations'),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Sign Out',
            onPressed: () async {
              await context.read<AuthProvider>().signOut();
              if (context.mounted) {
                context.go('/login');
              }
            },
          ),
        ],
      ),
      body: householdProvider.isLoading && households.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () async {
                await householdProvider.loadHouseholds();
                await householdProvider.loadMyInvitations();
              },
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (pendingInvitations.isNotEmpty) ...[
                    Card(
                      color: colorScheme.primaryContainer,
                      child: ListTile(
                        leading: Icon(
                          Icons.mail,
                          color: colorScheme.onPrimaryContainer,
                        ),
                        title: Text(
                          '${pendingInvitations.length} pending invitation${pendingInvitations.length > 1 ? 's' : ''}',
                          style: TextStyle(
                            color: colorScheme.onPrimaryContainer,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        trailing: Icon(
                          Icons.chevron_right,
                          color: colorScheme.onPrimaryContainer,
                        ),
                        onTap: () => context.push('/invitations'),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (households.isEmpty && !householdProvider.isLoading)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 64),
                        child: Column(
                          children: [
                            Icon(
                              Icons.home_outlined,
                              size: 64,
                              color: colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No households yet',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Create one to get started',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ...households.map(
                    (household) => Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: colorScheme.secondaryContainer,
                          child: Icon(
                            Icons.home,
                            color: colorScheme.onSecondaryContainer,
                          ),
                        ),
                        title: Text(
                          household.name,
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                        subtitle: const Text('Tap to open'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          await householdProvider
                              .selectHousehold(household);
                          if (context.mounted) {
                            context.go('/home');
                          }
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/households/create'),
        icon: const Icon(Icons.add),
        label: const Text('New Household'),
      ),
    );
  }
}
