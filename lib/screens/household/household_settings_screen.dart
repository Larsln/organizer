import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/household_member.dart';
import '../../providers/household_provider.dart';
import 'package:organizer/l10n/app_localizations.dart';

class HouseholdSettingsScreen extends StatefulWidget {
  const HouseholdSettingsScreen({super.key});

  @override
  State<HouseholdSettingsScreen> createState() =>
      _HouseholdSettingsScreenState();
}

class _HouseholdSettingsScreenState extends State<HouseholdSettingsScreen> {
  final _nameController = TextEditingController();
  final _inviteEmailController = TextEditingController();
  bool _isEditingName = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<HouseholdProvider>();
      _nameController.text = provider.currentHousehold?.name ?? '';
      provider.loadMembers();
      provider.loadInvitationsForHousehold();
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _inviteEmailController.dispose();
    super.dispose();
  }

  Future<void> _handleUpdateName() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    final provider = context.read<HouseholdProvider>();
    final success =
        await provider.updateHousehold(provider.currentHousehold!.id, name);

    if (!mounted) return;
    final l = AppLocalizations.of(context)!;

    if (success) {
      setState(() => _isEditingName = false);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(provider.error ?? l.failedToUpdateName),
        behavior: SnackBarBehavior.floating,
      ));
      provider.clearError();
    }
  }

  Future<void> _handleInvite() async {
    final email = _inviteEmailController.text.trim();
    if (email.isEmpty) return;

    if (!RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(email)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content:
            Text(AppLocalizations.of(context)!.validationValidEmailAddress),
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }

    final provider = context.read<HouseholdProvider>();

    if (email.toLowerCase() == (provider.currentUserEmail ?? '').toLowerCase()) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(AppLocalizations.of(context)!.cannotInviteYourself),
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }
    final success =
        await provider.inviteMember(provider.currentHousehold!.id, email);

    if (!mounted) return;
    final l = AppLocalizations.of(context)!;

    if (success) {
      _inviteEmailController.clear();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(provider.error ?? l.failedToSendInvitation),
        behavior: SnackBarBehavior.floating,
      ));
      provider.clearError();
    }
  }

  Future<void> _handleRemoveMember(HouseholdMember member) async {
    final l = AppLocalizations.of(context)!;
    final display = member.email ?? member.userId;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.removeMemberTitle),
        content: Text(l.removeMemberConfirm(display)),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l.cancel)),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error),
            child: Text(l.remove),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final provider = context.read<HouseholdProvider>();
    final success = await provider.removeMember(
        provider.currentHousehold!.id, member.userId);

    if (!mounted) return;

    if (!success) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(provider.error ?? l.failedToRemoveMember),
        behavior: SnackBarBehavior.floating,
      ));
      provider.clearError();
    }
  }

  Future<void> _handleRevokeInvitation(
      String invitationId, String email) async {
    final l = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.revokeInvitation),
        content: Text(l.revokeInvitationConfirm(email)),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l.cancel)),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error),
            child: Text(l.revokeInvitation),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final provider = context.read<HouseholdProvider>();
    final success = await provider.revokeInvitation(invitationId);

    if (!mounted) return;

    if (!success) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(provider.error ?? l.failedToRevokeInvitation),
        behavior: SnackBarBehavior.floating,
      ));
      provider.clearError();
    }
  }

  Future<void> _handleLeaveHousehold() async {
    final l = AppLocalizations.of(context)!;
    final provider = context.read<HouseholdProvider>();
    final householdId = provider.currentHousehold!.id;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.leaveHousehold),
        content: Text(l.leaveHouseholdConfirm),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l.cancel)),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error),
            child: Text(l.leaveHousehold),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final success = await provider.leaveHousehold(householdId);

    if (!mounted) return;

    if (success) {
      context.go('/households');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(provider.error ?? l.failedToLeaveHousehold),
        behavior: SnackBarBehavior.floating,
      ));
      provider.clearError();
    }
  }

  Future<void> _handleDeleteHousehold() async {
    final l = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.deleteHouseholdTitle),
        content: Text(l.deleteHouseholdConfirm),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l.cancel)),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error),
            child: Text(l.delete),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final provider = context.read<HouseholdProvider>();
    final success =
        await provider.deleteHousehold(provider.currentHousehold!.id);

    if (!mounted) return;

    if (success) {
      context.go('/households');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(provider.error ??
            AppLocalizations.of(context)!.failedToDeleteHousehold),
        behavior: SnackBarBehavior.floating,
      ));
      provider.clearError();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final provider = context.watch<HouseholdProvider>();
    final household = provider.currentHousehold;
    final members = provider.members;
    final invitations = provider.invitations;
    final isAdmin = provider.isAdmin;
    final currentUserId = provider.currentUserId;
    final colorScheme = Theme.of(context).colorScheme;

    if (household == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l.settings)),
        body: Center(child: Text(l.noHouseholdSelected)),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l.householdSettingsTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Household name ─────────────────────────────────────────
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.householdNameLabel,
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  if (_isEditingName && isAdmin)
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                                border: OutlineInputBorder(), isDense: true),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.check),
                          onPressed:
                              provider.isLoading ? null : _handleUpdateName,
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() {
                            _isEditingName = false;
                            _nameController.text = household.name;
                          }),
                        ),
                      ],
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: Text(household.name,
                              style: Theme.of(context).textTheme.bodyLarge),
                        ),
                        if (isAdmin)
                          IconButton(
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () =>
                                setState(() => _isEditingName = true),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // ── Members ────────────────────────────────────────────────
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.membersSection,
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  if (members.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else
                    ...members.map(
                      (member) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: colorScheme.secondaryContainer,
                          child: Icon(Icons.person,
                              color: colorScheme.onSecondaryContainer),
                        ),
                        // Show display name → email → userId (fallback chain).
                        title: Text(member.displayName ?? member.email ?? member.userId),
                        subtitle: Text(
                          l.rolePrefix(member.role.name.toUpperCase()),
                          style: TextStyle(
                            color: member.role == HouseholdRole.admin
                                ? colorScheme.primary
                                : colorScheme.onSurfaceVariant,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        trailing: isAdmin &&
                                member.userId != currentUserId &&
                                member.role != HouseholdRole.admin
                            ? IconButton(
                                icon: Icon(Icons.remove_circle_outline,
                                    color: colorScheme.error),
                                onPressed: () => _handleRemoveMember(member),
                              )
                            : null,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // ── Invite member (admin only) ─────────────────────────────
          if (isAdmin) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.inviteMemberSection,
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _inviteEmailController,
                            keyboardType: TextInputType.emailAddress,
                            decoration: InputDecoration(
                              labelText: l.emailAddressLabel,
                              prefixIcon: const Icon(Icons.email_outlined),
                              border: const OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          onPressed:
                              provider.isLoading ? null : _handleInvite,
                          icon: const Icon(Icons.send),
                          label: Text(l.invite),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // ── Pending invitations with revoke (admin only) ───────────
          if (isAdmin && invitations.isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.pendingInvitationsSection,
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    ...invitations.map(
                      (invitation) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.mail_outlined,
                            color: colorScheme.primary),
                        title: Text(invitation.invitedEmail),
                        subtitle: Text(
                          l.rolePrefix(invitation.role.name),
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: IconButton(
                          icon: Icon(Icons.cancel_outlined,
                              color: colorScheme.error),
                          tooltip: l.revokeInvitation,
                          onPressed: () => _handleRevokeInvitation(
                            invitation.id,
                            invitation.invitedEmail,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // ── Leave / Delete ─────────────────────────────────────────
          const SizedBox(height: 8),
          if (!isAdmin)
            OutlinedButton.icon(
              onPressed: _handleLeaveHousehold,
              icon: Icon(Icons.exit_to_app, color: colorScheme.error),
              label: Text(l.leaveHousehold,
                  style: TextStyle(color: colorScheme.error)),
              style: OutlinedButton.styleFrom(
                  side: BorderSide(color: colorScheme.error)),
            ),
          if (isAdmin) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _handleDeleteHousehold,
              icon: Icon(Icons.delete_forever, color: colorScheme.error),
              label: Text(l.deleteHouseholdButton,
                  style: TextStyle(color: colorScheme.error)),
              style: OutlinedButton.styleFrom(
                  side: BorderSide(color: colorScheme.error)),
            ),
          ],
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
