class BoxRemoval {
  final String id;
  final String boxId;
  final String householdId;
  final String reason;
  final String removedBy;
  final DateTime removedAt;

  /// Populated from the active_box_removals view (joined data).
  final String? fromCabinetId;
  final String? fromParentBoxId;
  final String? boxTitle;
  final String? boxNumber;

  /// Whether this removal has been returned (from box_returns table).
  final bool isReturned;

  const BoxRemoval({
    required this.id,
    required this.boxId,
    required this.householdId,
    this.reason = '',
    required this.removedBy,
    required this.removedAt,
    this.fromCabinetId,
    this.fromParentBoxId,
    this.boxTitle,
    this.boxNumber,
    this.isReturned = false,
  });

  factory BoxRemoval.fromJson(Map<String, dynamic> json) {
    // Check if box_returns exists (indicates returned)
    final returnsRaw = json['box_returns'];
    bool isReturned = false;
    if (returnsRaw is List && returnsRaw.isNotEmpty) {
      isReturned = true;
    } else if (returnsRaw is Map<String, dynamic>) {
      isReturned = true;
    }

    return BoxRemoval(
      id: json['id'] as String,
      boxId: json['box_id'] as String,
      householdId: json['household_id'] as String,
      reason: (json['reason'] as String?) ?? '',
      removedBy: json['removed_by'] as String,
      removedAt: DateTime.parse(json['removed_at'] as String),
      fromCabinetId: json['from_cabinet_id'] as String?,
      fromParentBoxId: json['from_parent_box_id'] as String?,
      boxTitle: json['box_title'] as String?,
      boxNumber: json['box_number']?.toString(),
      isReturned: isReturned,
    );
  }
}
