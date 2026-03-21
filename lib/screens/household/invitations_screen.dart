import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/invitation.dart';
import '../../providers/household_provider.dart';
import 'package:organizer/l10n/app_localizations.dart';

class InvitationsScreen extends StatefulWidget {
  const InvitationsScreen({super.key});

  @override
  State<InvitationsScreen> createState() => _InvitationsScreenState();
}

class _InvitationsScreenState extends State<InvitationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<HouseholdProvider>().loadMyInvitations();
    });
  }

  Future<void> _handleAccept(HouseholdInvitation invitation) async {
    final provider = context.read<HouseholdProvider>();
    final success = await provider.acceptInvitation(invitation.id);

    if (!mounted) return;

    final l = AppLocalizations.of(context)!;

    if (!success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.error ?? l.failedToAcceptInvitation),
          behavior: SnackBarBehavior.floating,
        ),
      );
      provider.clearError();
    }
  }

  Future<void> _handleDecline(HouseholdInvitation invitation) async {
    final provider = context.read<HouseholdProvider>();
    final success = await provider.declineInvitation(invitation.id);

    if (!mounted) return;

    final l = AppLocalizations.of(context)!;

    if (!success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.error ?? l.failedToDeclineInvitation),
          behavior: SnackBarBehavior.floating,
        ),
      );
      provider.clearError();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final provider = context.watch<HouseholdProvider>();
    final invitations = provider.myInvitations;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(l.invitationsTitle),
      ),
      body: provider.isLoading && invitations.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : invitations.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.mail_outlined,
                        size: 64,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        l.noPendingInvitations,
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () =>
                      provider.loadMyInvitations(),
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: invitations.length,
                    itemBuilder: (context, index) {
                      final invitation = invitations[index];
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.home,
                                    color: colorScheme.primary,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      l.householdLabel(invitation.householdId),
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                l.invitedBy(invitation.invitedBy),
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                l.rolePrefix(invitation.role.name),
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  OutlinedButton(
                                    onPressed: provider.isLoading
                                        ? null
                                        : () =>
                                            _handleDecline(invitation),
                                    child: Text(l.decline),
                                  ),
                                  const SizedBox(width: 8),
                                  FilledButton(
                                    onPressed: provider.isLoading
                                        ? null
                                        : () =>
                                            _handleAccept(invitation),
                                    child: Text(l.accept),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
