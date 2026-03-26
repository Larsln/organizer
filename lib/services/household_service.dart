import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';

class HouseholdService {
  final SupabaseClient _client = Supabase.instance.client;

  String get _userId => _client.auth.currentUser!.id;

  String? get currentUserId => _client.auth.currentUser?.id;

  String? get _userEmail => _client.auth.currentUser?.email;
  String? get currentUserEmail => _client.auth.currentUser?.email;

  /// Creates a new household. A database trigger automatically adds the
  /// creator as an admin member.
  Future<Household> createHousehold(String name) async {
    final data = await _client
        .from('households')
        .insert({'name': name, 'created_by': _userId})
        .select()
        .single();
    return Household.fromJson(data);
  }

  /// Returns all households the current user belongs to via the
  /// household_members join table.
  Future<List<Household>> getMyHouseholds() async {
    final data = await _client
        .from('households')
        .select('*, household_members!inner(*)')
        .eq('household_members.user_id', _userId);
    return (data as List).map((e) => Household.fromJson(e)).toList();
  }

  Future<Household> updateHousehold(String id, String name) async {
    final data = await _client
        .from('households')
        .update({'name': name})
        .eq('id', id)
        .select()
        .single();
    return Household.fromJson(data);
  }

  Future<void> deleteHousehold(String id) async {
    await _client.from('households').delete().eq('id', id);
  }

  Future<List<HouseholdMember>> getMembers(String householdId) async {
    // Fetch basic member rows.
    final memberRows = await _client
        .from('household_members')
        .select()
        .eq('household_id', householdId);
    final members = (memberRows as List)
        .map((e) => HouseholdMember.fromJson(e))
        .toList();

    // Enrich with emails via SECURITY DEFINER RPC.
    try {
      final emailRows = await _client.rpc(
        'get_household_member_emails',
        params: {'p_household_id': householdId},
      );
      final enrichMap = {
        for (final r in (emailRows as List))
          r['user_id'] as String: r,
      };
      return members.map((m) {
        final r = enrichMap[m.userId];
        return m.copyWith(
          email: r?['email'] as String?,
          displayName: r?['display_name'] as String?,
        );
      }).toList();
    } catch (_) {
      return members;
    }
  }

  Future<void> leaveHousehold(String householdId) async {
    await _client.rpc('leave_household', params: {
      'p_household_id': householdId,
    });
  }

  Future<void> revokeInvitation(String invitationId) async {
    await _client
        .from('household_invitations')
        .delete()
        .eq('id', invitationId);
  }

  Future<void> removeMember(String householdId, String userId) async {
    await _client
        .from('household_members')
        .delete()
        .eq('household_id', householdId)
        .eq('user_id', userId);
  }

  /// Creates an invitation for the given email to join the household.
  Future<HouseholdInvitation> inviteMember(
    String householdId,
    String email,
  ) async {
    final data = await _client
        .from('household_invitations')
        .insert({
          'household_id': householdId,
          'invited_email': email,
          'invited_by': _userId,
        })
        .select()
        .single();
    return HouseholdInvitation.fromJson(data);
  }

  Future<List<HouseholdInvitation>> getInvitationsForHousehold(
    String householdId,
  ) async {
    final data = await _client
        .from('household_invitations')
        .select()
        .eq('household_id', householdId)
        .eq('status', 'pending')
        .order('created_at', ascending: false);
    return (data as List)
        .map((e) => HouseholdInvitation.fromJson(e))
        .toList();
  }

  /// Returns pending invitations addressed to the current user's email.
  Future<List<HouseholdInvitation>> getMyInvitations() async {
    if (_userEmail == null) return [];
    final data = await _client
        .from('household_invitations')
        .select()
        .eq('invited_email', _userEmail!)
        .eq('status', 'pending')
        .order('created_at', ascending: false);
    return (data as List)
        .map((e) => HouseholdInvitation.fromJson(e))
        .toList();
  }

  /// Accepts an invitation via a security-definer RPC that atomically
  /// updates the invitation status and inserts the household member.
  Future<void> acceptInvitation(String invitationId) async {
    await _client.rpc('accept_invitation', params: {
      'p_invitation_id': invitationId,
    });
  }

  Future<void> declineInvitation(String invitationId) async {
    await _client
        .from('household_invitations')
        .update({'status': 'declined'})
        .eq('id', invitationId);
    await _client.from('invitation_responses').insert({
      'invitation_id': invitationId,
    });
  }
}
