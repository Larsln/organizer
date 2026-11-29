import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../services/household_service.dart';

class HouseholdProvider extends ChangeNotifier {
  final HouseholdService _service = HouseholdService();

  List<Household> _households = [];
  Household? _currentHousehold;
  List<HouseholdMember> _members = [];
  List<HouseholdInvitation> _invitations = [];
  List<HouseholdInvitation> _myInvitations = [];
  bool _isLoading = false;
  String? _error;

  List<Household> get households => _households;
  Household? get currentHousehold => _currentHousehold;
  List<HouseholdMember> get members => _members;
  List<HouseholdInvitation> get invitations => _invitations;
  List<HouseholdInvitation> get myInvitations => _myInvitations;
  bool get isLoading => _isLoading;
  String? get error => _error;

  bool get isAdmin {
    if (_currentHousehold == null) return false;
    final userId = _service.currentUserId;
    if (userId == null) return false;
    final member = _members.where((m) => m.userId == userId).firstOrNull;
    return member?.role == HouseholdRole.admin;
  }

  String? get currentUserId => _service.currentUserId;
  String? get currentUserEmail => _service.currentUserEmail;

  // ── Households ─────────────────────────────────────────────────────

  Future<void> loadHouseholds() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _households = await _service.getMyHouseholds();
      // If the currently selected household was deleted, clear it.
      if (_currentHousehold != null &&
          !_households.any((h) => h.id == _currentHousehold!.id)) {
        _currentHousehold = null;
        _members = [];
        _invitations = [];
      }
    } catch (e) {
      _error = 'Failed to load households.';
    }
    _isLoading = false;
    notifyListeners();
  }

  static const _lastHouseholdKey = 'last_household_id';

  /// Opens the household used last time, or the only one there is.
  /// Returns false if the person has to choose.
  Future<bool> restoreHousehold() async {
    if (_currentHousehold != null) return true;
    await loadHouseholds();
    if (_households.isEmpty) return false;

    final prefs = await SharedPreferences.getInstance();
    final lastId = prefs.getString(_lastHouseholdKey);
    final match = _households.where((h) => h.id == lastId).firstOrNull ??
        (_households.length == 1 ? _households.first : null);
    if (match == null) return false;
    await selectHousehold(match);
    return true;
  }

  Future<void> selectHousehold(Household household) async {
    _currentHousehold = household;
    _members = [];
    _invitations = [];
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastHouseholdKey, household.id);
    await loadMembers();
    await loadInvitationsForHousehold();
  }

  Future<bool> createHousehold(String name) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final household = await _service.createHousehold(name);
      _households.add(household);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e, st) {
      debugPrint('createHousehold error: $e\n$st');
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateHousehold(String id, String name) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final updated = await _service.updateHousehold(id, name);
      final index = _households.indexWhere((h) => h.id == id);
      if (index != -1) _households[index] = updated;
      if (_currentHousehold?.id == id) _currentHousehold = updated;
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = 'Failed to update household.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteHousehold(String id) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await _service.deleteHousehold(id);
      _households.removeWhere((h) => h.id == id);
      if (_currentHousehold?.id == id) {
        _currentHousehold = null;
        _members = [];
        _invitations = [];
      }
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = 'Failed to delete household.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // ── Members ────────────────────────────────────────────────────────

  Future<void> loadMembers() async {
    if (_currentHousehold == null) return;
    try {
      _members = await _service.getMembers(_currentHousehold!.id);
      notifyListeners();
    } catch (e) {
      _error = 'Failed to load members.';
      notifyListeners();
    }
  }

  Future<bool> removeMember(String householdId, String userId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await _service.removeMember(householdId, userId);
      _members.removeWhere((m) => m.userId == userId);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = 'Failed to remove member.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // ── Invitations ────────────────────────────────────────────────────

  Future<bool> inviteMember(String householdId, String email) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final invitation = await _service.inviteMember(householdId, email);
      _invitations.add(invitation);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> loadInvitationsForHousehold() async {
    if (_currentHousehold == null) return;
    try {
      _invitations =
          await _service.getInvitationsForHousehold(_currentHousehold!.id);
      notifyListeners();
    } catch (e) {
      _error = 'Failed to load invitations.';
      notifyListeners();
    }
  }

  Future<void> loadMyInvitations() async {
    try {
      _myInvitations = await _service.getMyInvitations();
      notifyListeners();
    } catch (_) {
      // Silently fail for invitation polling.
    }
  }

  Future<bool> acceptInvitation(String invitationId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await _service.acceptInvitation(invitationId);
      _myInvitations.removeWhere((i) => i.id == invitationId);
      _isLoading = false;
      notifyListeners();
      await loadHouseholds();
      return true;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> revokeInvitation(String invitationId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await _service.revokeInvitation(invitationId);
      _invitations.removeWhere((i) => i.id == invitationId);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> leaveHousehold(String householdId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await _service.leaveHousehold(householdId);
      _households.removeWhere((h) => h.id == householdId);
      if (_currentHousehold?.id == householdId) {
        _currentHousehold = null;
        _members = [];
        _invitations = [];
      }
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> declineInvitation(String invitationId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await _service.declineInvitation(invitationId);
      _myInvitations.removeWhere((i) => i.id == invitationId);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = 'Failed to decline invitation.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // ── Utility ────────────────────────────────────────────────────────

  void clearError() {
    _error = null;
    notifyListeners();
  }

  void clearCurrentHousehold() {
    _currentHousehold = null;
    _members = [];
    _invitations = [];
    notifyListeners();
  }
}
