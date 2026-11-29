import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/household_provider.dart';
import '../../providers/locale_provider.dart';
import 'package:organizer/l10n/app_localizations.dart';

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
    final l = AppLocalizations.of(context)!;
    final householdProvider = context.watch<HouseholdProvider>();
    final colorScheme = Theme.of(context).colorScheme;
    final households = householdProvider.households;
    final pendingInvitations = householdProvider.myInvitations;

    return Scaffold(
      appBar: AppBar(
        title: Text(l.myHouseholdsTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.mail_outlined),
            tooltip: l.invitationsTooltip,
            onPressed: () => context.push('/invitations'),
          ),
          const _LanguageButton(),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: l.signOut,
            onPressed: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text(l.signOutConfirmTitle),
                  content: Text(l.signOutConfirmContent),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: Text(l.cancel),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: Text(l.signOut),
                    ),
                  ],
                ),
              );
              if (confirmed != true || !context.mounted) return;
              context.read<HouseholdProvider>().clearCurrentHousehold();
              await context.read<AuthProvider>().signOut();
              if (context.mounted) context.go('/login');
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
                          l.pendingInvitationsCount(pendingInvitations.length),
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
                              l.noHouseholdsYet,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              l.createOneToGetStarted,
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
                        subtitle: Text(l.tapToOpen),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          await householdProvider
                              .selectHousehold(household);
                          // Home is the root screen: replace the stack so
                          // "back" never leads to this list again.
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
        label: Text(l.newHouseholdButton),
      ),
    );
  }
}

class _LanguageButton extends StatelessWidget {
  const _LanguageButton();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final localeProvider = context.watch<LocaleProvider>();
    final current = localeProvider.locale?.languageCode;

    return PopupMenuButton<String?>(
      icon: const Icon(Icons.language),
      tooltip: l.language,
      onSelected: (code) {
        localeProvider.setLocale(code == null ? null : Locale(code));
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: null,
          child: Row(
            children: [
              const SizedBox(width: 24),
              const SizedBox(width: 8),
              Text(l.languageSystem),
              if (current == null) ...[
                const Spacer(),
                const Icon(Icons.check, size: 18),
              ],
            ],
          ),
        ),
        PopupMenuItem(
          value: 'de',
          child: Row(
            children: [
              const SizedBox(width: 24),
              const SizedBox(width: 8),
              Text(l.languageGerman),
              if (current == 'de') ...[
                const Spacer(),
                const Icon(Icons.check, size: 18),
              ],
            ],
          ),
        ),
        PopupMenuItem(
          value: 'en',
          child: Row(
            children: [
              const SizedBox(width: 24),
              const SizedBox(width: 8),
              Text(l.languageEnglish),
              if (current == 'en') ...[
                const Spacer(),
                const Icon(Icons.check, size: 18),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
