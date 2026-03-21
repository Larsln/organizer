class BoxRemoval {
  final String id;
  final String boxId;
  final String householdId;
  final String? fromCabinetId;
  final String? fromParentBoxId;
  final String? reason;
  final String removedBy;
  final DateTime removedAt;
  final DateTime? returnedAt;
  final String? returnedBy;
  final String? boxTitle;
  final String? boxNumber;

  const BoxRemoval({
    required this.id,
    required this.boxId,
    required this.householdId,
    this.fromCabinetId,
    this.fromParentBoxId,
    this.reason,
    required this.removedBy,
    required this.removedAt,
    this.returnedAt,
    this.returnedBy,
    this.boxTitle,
    this.boxNumber,
  });

  bool get isReturned => returnedAt != null;

  factory BoxRemoval.fromJson(Map<String, dynamic> json) {
    return BoxRemoval(
      id: json['id'] as String,
      boxId: json['box_id'] as String,
      householdId: json['household_id'] as String,
      fromCabinetId: json['from_cabinet_id'] as String?,
      fromParentBoxId: json['from_parent_box_id'] as String?,
      reason: json['reason'] as String?,
      removedBy: json['removed_by'] as String,
      removedAt: DateTime.parse(json['removed_at'] as String),
      returnedAt: json['returned_at'] != null
          ? DateTime.parse(json['returned_at'] as String)
          : null,
      returnedBy: json['returned_by'] as String?,
      boxTitle: json['box_title'] as String?,
      boxNumber: json['box_number']?.toString(),
    );
  }
}
