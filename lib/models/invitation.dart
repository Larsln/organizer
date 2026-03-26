import 'household_member.dart';

enum InvitationStatus {
  pending,
  accepted,
  declined,
  expired;

  static InvitationStatus fromString(String value) {
    return InvitationStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => InvitationStatus.pending,
    );
  }
}

class HouseholdInvitation {
  final String id;
  final String householdId;
  final String invitedEmail;
  final String invitedBy;
  final HouseholdRole role;
  final InvitationStatus status;
  final String token;
  final DateTime expiresAt;
  final DateTime createdAt;

  /// From invitation_responses table (if responded).
  final DateTime? respondedAt;

  const HouseholdInvitation({
    required this.id,
    required this.householdId,
    required this.invitedEmail,
    required this.invitedBy,
    required this.role,
    required this.status,
    required this.token,
    required this.expiresAt,
    required this.createdAt,
    this.respondedAt,
  });

  factory HouseholdInvitation.fromJson(Map<String, dynamic> json) {
    // Parse responded_at from invitation_responses sub-table if embedded
    DateTime? respondedAt;
    final respRaw = json['invitation_responses'];
    if (respRaw is List && respRaw.isNotEmpty) {
      respondedAt = DateTime.parse(
          (respRaw.first as Map<String, dynamic>)['responded_at'] as String);
    } else if (respRaw is Map<String, dynamic>) {
      respondedAt = DateTime.parse(respRaw['responded_at'] as String);
    }

    return HouseholdInvitation(
      id: json['id'] as String,
      householdId: json['household_id'] as String,
      invitedEmail: json['invited_email'] as String,
      invitedBy: json['invited_by'] as String,
      role: HouseholdRole.fromString(json['role'] as String),
      status: InvitationStatus.fromString(json['status'] as String),
      token: json['token'] as String,
      expiresAt: DateTime.parse(json['expires_at'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
      respondedAt: respondedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'household_id': householdId,
      'invited_email': invitedEmail,
      'invited_by': invitedBy,
      'role': role.name,
      'status': status.name,
      'token': token,
      'expires_at': expiresAt.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
    };
  }

  HouseholdInvitation copyWith({
    String? id,
    String? householdId,
    String? invitedEmail,
    String? invitedBy,
    HouseholdRole? role,
    InvitationStatus? status,
    String? token,
    DateTime? expiresAt,
    DateTime? createdAt,
    DateTime? respondedAt,
  }) {
    return HouseholdInvitation(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      invitedEmail: invitedEmail ?? this.invitedEmail,
      invitedBy: invitedBy ?? this.invitedBy,
      role: role ?? this.role,
      status: status ?? this.status,
      token: token ?? this.token,
      expiresAt: expiresAt ?? this.expiresAt,
      createdAt: createdAt ?? this.createdAt,
      respondedAt: respondedAt ?? this.respondedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HouseholdInvitation &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'HouseholdInvitation(id: $id, invitedEmail: $invitedEmail, status: ${status.name})';
}
