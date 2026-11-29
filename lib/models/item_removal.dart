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
  final String reason;
  final String removedBy;
  final DateTime removedAt;

  /// Populated from the active_removals view (joined data).
  final String? fromBoxId;
  final String? fromCabinetId;
  final int quantityReturned;
  final String? itemTitle;
  final int? itemNumber;
  final String? fromCabinetTitle;
  final String? fromCabinetContainerNumber;
  final String? fromBoxTitle;
  final String? fromBoxContainerNumber;

  const ItemRemoval({
    required this.id,
    required this.itemId,
    required this.householdId,
    required this.removalType,
    required this.quantityRemoved,
    this.reason = '',
    required this.removedBy,
    required this.removedAt,
    this.fromBoxId,
    this.fromCabinetId,
    this.quantityReturned = 0,
    this.itemTitle,
    this.itemNumber,
    this.fromCabinetTitle,
    this.fromCabinetContainerNumber,
    this.fromBoxTitle,
    this.fromBoxContainerNumber,
  });

  factory ItemRemoval.fromJson(Map<String, dynamic> json) {
    return ItemRemoval(
      id: json['id'] as String,
      itemId: json['item_id'] as String,
      householdId: json['household_id'] as String,
      removalType: RemovalType.fromString(json['removal_type'] as String),
      quantityRemoved: (json['quantity_removed'] as num).toInt(),
      reason: (json['reason'] as String?) ?? '',
      removedBy: json['removed_by'] as String,
      removedAt: DateTime.parse(json['removed_at'] as String),
      fromBoxId: json['from_box_id'] as String?,
      fromCabinetId: json['from_cabinet_id'] as String?,
      quantityReturned: (json['quantity_returned'] as num?)?.toInt() ?? 0,
      itemTitle: json['item_title'] as String?,
      itemNumber: (json['item_number'] as num?)?.toInt(),
      fromCabinetTitle: json['from_cabinet_title'] as String?,
      fromCabinetContainerNumber:
          json['from_cabinet_container_number'] as String?,
      fromBoxTitle: json['from_box_title'] as String?,
      fromBoxContainerNumber: json['from_box_container_number'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'item_id': itemId,
      'household_id': householdId,
      'removal_type': removalType.name,
      'quantity_removed': quantityRemoved,
      'reason': reason,
      'removed_by': removedBy,
      'removed_at': removedAt.toIso8601String(),
    };
  }

  ItemRemoval copyWith({
    String? id,
    String? itemId,
    String? householdId,
    RemovalType? removalType,
    int? quantityRemoved,
    String? reason,
    String? removedBy,
    DateTime? removedAt,
    String? fromBoxId,
    String? fromCabinetId,
    int? quantityReturned,
    String? itemTitle,
    int? itemNumber,
    String? fromCabinetTitle,
    String? fromCabinetContainerNumber,
    String? fromBoxTitle,
    String? fromBoxContainerNumber,
  }) {
    return ItemRemoval(
      id: id ?? this.id,
      itemId: itemId ?? this.itemId,
      householdId: householdId ?? this.householdId,
      removalType: removalType ?? this.removalType,
      quantityRemoved: quantityRemoved ?? this.quantityRemoved,
      reason: reason ?? this.reason,
      removedBy: removedBy ?? this.removedBy,
      removedAt: removedAt ?? this.removedAt,
      fromBoxId: fromBoxId ?? this.fromBoxId,
      fromCabinetId: fromCabinetId ?? this.fromCabinetId,
      quantityReturned: quantityReturned ?? this.quantityReturned,
      itemTitle: itemTitle ?? this.itemTitle,
      itemNumber: itemNumber ?? this.itemNumber,
      fromCabinetTitle: fromCabinetTitle ?? this.fromCabinetTitle,
      fromCabinetContainerNumber:
          fromCabinetContainerNumber ?? this.fromCabinetContainerNumber,
      fromBoxTitle: fromBoxTitle ?? this.fromBoxTitle,
      fromBoxContainerNumber:
          fromBoxContainerNumber ?? this.fromBoxContainerNumber,
    );
  }

  int get quantityOut => quantityRemoved - quantityReturned;

  bool get isFullyReturned => quantityReturned >= quantityRemoved;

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

/// Why something left the inventory for good.
///
/// Stored inside the removal's free-text `reason` as `key:note`, so new
/// reasons can be added without a schema change and older free-text reasons
/// stay readable.
enum RemovalReason {
  consumed,
  gifted,
  sold,
  disposed,
  lost;

  /// The text stored for this reason with an optional [note]
  /// (who got it, where it went).
  String encode([String note = '']) {
    final trimmed = note.trim();
    return trimmed.isEmpty ? name : '$name:$trimmed';
  }

  /// Reads a stored reason. Text that does not start with a known key is
  /// returned as a plain note without a reason.
  static ({RemovalReason? reason, String note}) parse(String stored) {
    final separator = stored.indexOf(':');
    final key = separator < 0 ? stored : stored.substring(0, separator);
    for (final reason in values) {
      if (reason.name == key) {
        return (
          reason: reason,
          note: separator < 0 ? '' : stored.substring(separator + 1).trim(),
        );
      }
    }
    return (reason: null, note: stored.trim());
  }
}
