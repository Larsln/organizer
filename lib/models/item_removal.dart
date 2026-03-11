enum RemovalType {
  temporary,
  permanent;

  static RemovalType fromString(String value) {
    return RemovalType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => RemovalType.temporary,
    );
  }
}

class ItemRemoval {
  final String id;
  final String itemId;
  final String householdId;
  final RemovalType removalType;
  final int quantityRemoved;
  final String? fromBoxId;
  final String? fromCabinetId;
  final String? reason;
  final String removedBy;
  final DateTime removedAt;
  final DateTime? returnedAt;
  final String? returnedBy;
  final int? quantityReturned;

  /// Populated from the view (joined from items table).
  final String? itemTitle;
  final int? itemNumber;

  const ItemRemoval({
    required this.id,
    required this.itemId,
    required this.householdId,
    required this.removalType,
    required this.quantityRemoved,
    this.fromBoxId,
    this.fromCabinetId,
    this.reason,
    required this.removedBy,
    required this.removedAt,
    this.returnedAt,
    this.returnedBy,
    this.quantityReturned,
    this.itemTitle,
    this.itemNumber,
  });

  factory ItemRemoval.fromJson(Map<String, dynamic> json) {
    return ItemRemoval(
      id: json['id'] as String,
      itemId: json['item_id'] as String,
      householdId: json['household_id'] as String,
      removalType: RemovalType.fromString(json['removal_type'] as String),
      quantityRemoved: (json['quantity_removed'] as num).toInt(),
      fromBoxId: json['from_box_id'] as String?,
      fromCabinetId: json['from_cabinet_id'] as String?,
      reason: json['reason'] as String?,
      removedBy: json['removed_by'] as String,
      removedAt: DateTime.parse(json['removed_at'] as String),
      returnedAt: json['returned_at'] != null
          ? DateTime.parse(json['returned_at'] as String)
          : null,
      returnedBy: json['returned_by'] as String?,
      quantityReturned: (json['quantity_returned'] as num?)?.toInt(),
      itemTitle: json['item_title'] as String?,
      itemNumber: (json['item_number'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'item_id': itemId,
      'household_id': householdId,
      'removal_type': removalType.name,
      'quantity_removed': quantityRemoved,
      'from_box_id': fromBoxId,
      'from_cabinet_id': fromCabinetId,
      'reason': reason,
      'removed_by': removedBy,
      'removed_at': removedAt.toIso8601String(),
      'returned_at': returnedAt?.toIso8601String(),
      'returned_by': returnedBy,
      'quantity_returned': quantityReturned,
      'item_title': itemTitle,
      'item_number': itemNumber,
    };
  }

  ItemRemoval copyWith({
    String? id,
    String? itemId,
    String? householdId,
    RemovalType? removalType,
    int? quantityRemoved,
    String? fromBoxId,
    String? fromCabinetId,
    String? reason,
    String? removedBy,
    DateTime? removedAt,
    DateTime? returnedAt,
    String? returnedBy,
    int? quantityReturned,
    String? itemTitle,
    int? itemNumber,
  }) {
    return ItemRemoval(
      id: id ?? this.id,
      itemId: itemId ?? this.itemId,
      householdId: householdId ?? this.householdId,
      removalType: removalType ?? this.removalType,
      quantityRemoved: quantityRemoved ?? this.quantityRemoved,
      fromBoxId: fromBoxId ?? this.fromBoxId,
      fromCabinetId: fromCabinetId ?? this.fromCabinetId,
      reason: reason ?? this.reason,
      removedBy: removedBy ?? this.removedBy,
      removedAt: removedAt ?? this.removedAt,
      returnedAt: returnedAt ?? this.returnedAt,
      returnedBy: returnedBy ?? this.returnedBy,
      quantityReturned: quantityReturned ?? this.quantityReturned,
      itemTitle: itemTitle ?? this.itemTitle,
      itemNumber: itemNumber ?? this.itemNumber,
    );
  }

  int get quantityOut => quantityRemoved - (quantityReturned ?? 0);

  bool get isFullyReturned =>
      quantityReturned != null && quantityReturned! >= quantityRemoved;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ItemRemoval &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'ItemRemoval(id: $id, itemId: $itemId, type: ${removalType.name}, qty: $quantityRemoved)';
}
