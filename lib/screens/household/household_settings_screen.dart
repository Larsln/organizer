import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/household_member.dart';
import '../../providers/household_provider.dart';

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
    final success = await provider.updateHousehold(provider.currentHousehold!.id, name);

    if (!mounted) return;

    if (success) {
      setState(() => _isEditingName = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Household name updated.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.error ?? 'Failed to update name.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      provider.clearError();
    }
  }

  Future<void> _handleInvite() async {
    final email = _inviteEmailController.text.trim();
    if (email.isEmpty) return;

    if (!RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid email address.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final provider = context.read<HouseholdProvider>();
    final success = await provider.inviteMember(provider.currentHousehold!.id, email);

    if (!mounted) return;

    if (success) {
      _inviteEmailController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Invitation sent!'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.error ?? 'Failed to send invitation.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      provider.clearError();
    }
  }

  Future<void> _handleRemoveMember(HouseholdMember member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Member'),
        content: Text(
          'Are you sure you want to remove this member (${member.userId})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final provider = context.read<HouseholdProvider>();
    final success = await provider.removeMember(provider.currentHousehold!.id, member.userId);

    if (!mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Member removed.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.error ?? 'Failed to remove member.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      provider.clearError();
    }
  }

  Future<void> _handleDeleteHousehold() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Household'),
        content: const Text(
          'Are you sure you want to delete this household? '
          'This action cannot be undone and all data will be lost.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final provider = context.read<HouseholdProvider>();
    final success = await provider.deleteHousehold(provider.currentHousehold!.id);

    if (!mounted) return;

    if (success) {
      context.go('/households');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.error ?? 'Failed to delete household.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      provider.clearError();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HouseholdProvider>();
    final household = provider.currentHousehold;
    final members = provider.members;
    final invitations = provider.invitations;
    final isAdmin = provider.isAdmin;
    final colorScheme = Theme.of(context).colorScheme;

    if (household == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: const Center(child: Text('No household selected.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Household Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Household name section
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Household Name',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  if (_isEditingName && isAdmin)
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.check),
                          onPressed: provider.isLoading
                              ? null
                              : _handleUpdateName,
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            setState(() {
                              _isEditingName = false;
                              _nameController.text = household.name;
                            });
                          },
                        ),
                      ],
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            household.name,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ),
                        if (isAdmin)
                          IconButton(
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () {
                              setState(() => _isEditingName = true);
                            },
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Members section
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Members',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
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
                          child: Icon(
                            Icons.person,
                            color: colorScheme.onSecondaryContainer,
                          ),
                        ),
                        title: Text(member.userId),
                        subtitle: Text(
                          member.role.name.toUpperCase(),
                          style: TextStyle(
                            color: member.role == HouseholdRole.admin
                                ? colorScheme.primary
                                : colorScheme.onSurfaceVariant,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        trailing: isAdmin &&
                                member.role != HouseholdRole.admin
                            ? IconButton(
                                icon: Icon(
                                  Icons.remove_circle_outline,
                                  color: colorScheme.error,
                                ),
                                onPressed: () =>
                                    _handleRemoveMember(member),
                              )
                            : null,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Invite member section
          if (isAdmin) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Invite Member',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _inviteEmailController,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Email address',
                              prefixIcon: Icon(Icons.email_outlined),
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          onPressed:
                              provider.isLoading ? null : _handleInvite,
                          icon: const Icon(Icons.send),
                          label: const Text('Invite'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Pending invitations section
          if (invitations.isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pending Invitations',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    ...invitations.map(
                      (invitation) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.mail_outlined,
                          color: colorScheme.primary,
                        ),
                        title: Text(invitation.invitedEmail),
                        subtitle: Text(
                          'Role: ${invitation.role.name}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Delete household section
          if (isAdmin) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _handleDeleteHousehold,
              icon: Icon(Icons.delete_forever, color: colorScheme.error),
              label: Text(
                'Delete Household',
                style: TextStyle(color: colorScheme.error),
              ),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: colorScheme.error),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
