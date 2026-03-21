enum HouseholdRole {
  admin,
  member;

  static HouseholdRole fromString(String value) {
    return HouseholdRole.values.firstWhere(
      (e) => e.name == value,
      orElse: () => HouseholdRole.member,
    );
  }
}

class HouseholdMember {
  final String householdId;
  final String userId;
  final HouseholdRole role;
  final DateTime joinedAt;

  /// Populated from the get_household_member_emails RPC; null until resolved.
  final String? email;

  /// Display name set by the user during registration; null until resolved.
  final String? displayName;

  const HouseholdMember({
    required this.householdId,
    required this.userId,
    required this.role,
    required this.joinedAt,
    this.email,
    this.displayName,
  });

  factory HouseholdMember.fromJson(Map<String, dynamic> json) {
    return HouseholdMember(
      householdId: json['household_id'] as String,
      userId: json['user_id'] as String,
      role: HouseholdRole.fromString(json['role'] as String),
      joinedAt: DateTime.parse(json['joined_at'] as String),
      email: json['email'] as String?,
      displayName: json['display_name'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'household_id': householdId,
      'user_id': userId,
      'role': role.name,
      'joined_at': joinedAt.toIso8601String(),
    };
  }

  HouseholdMember copyWith({
    String? householdId,
    String? userId,
    HouseholdRole? role,
    DateTime? joinedAt,
    String? email,
    String? displayName,
  }) {
    return HouseholdMember(
      householdId: householdId ?? this.householdId,
      userId: userId ?? this.userId,
      role: role ?? this.role,
      joinedAt: joinedAt ?? this.joinedAt,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HouseholdMember &&
          runtimeType == other.runtimeType &&
          householdId == other.householdId &&
          userId == other.userId;

  @override
  int get hashCode => Object.hash(householdId, userId);

  @override
  String toString() =>
      'HouseholdMember(householdId: $householdId, userId: $userId, role: ${role.name})';
}
