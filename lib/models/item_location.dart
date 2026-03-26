class ItemLocation {
  final String id;
  final String itemId;
  final int quantity;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Placement (from item_location_cabinet / item_location_box sub-tables).
  final String? cabinetId;
  final String? boxId;

  /// Joined display data from cabinets/boxes tables.
  final String? cabinetTitle;
  final String? cabinetContainerNumber;
  final String? boxTitle;
  final String? boxContainerNumber;

  const ItemLocation({
    required this.id,
    required this.itemId,
    required this.quantity,
    required this.createdAt,
    required this.updatedAt,
    this.cabinetId,
    this.boxId,
    this.cabinetTitle,
    this.cabinetContainerNumber,
    this.boxTitle,
    this.boxContainerNumber,
  });

  factory ItemLocation.fromJson(Map<String, dynamic> json) {
    // Parse placement from sub-tables
    String? cabinetId;
    String? cabinetTitle;
    String? cabinetContainerNumber;
    final ilcRaw = json['item_location_cabinet'];
    if (ilcRaw is List && ilcRaw.isNotEmpty) {
      final ilc = ilcRaw.first as Map<String, dynamic>;
      cabinetId = ilc['cabinet_id'] as String?;
      final cab = ilc['cabinets'] as Map<String, dynamic>?;
      cabinetTitle = cab?['title'] as String?;
      cabinetContainerNumber = cab?['container_number']?.toString();
    } else if (ilcRaw is Map<String, dynamic>) {
      cabinetId = ilcRaw['cabinet_id'] as String?;
      final cab = ilcRaw['cabinets'] as Map<String, dynamic>?;
      cabinetTitle = cab?['title'] as String?;
      cabinetContainerNumber = cab?['container_number']?.toString();
    }

    String? boxId;
    String? boxTitle;
    String? boxContainerNumber;
    final ilbRaw = json['item_location_box'];
    if (ilbRaw is List && ilbRaw.isNotEmpty) {
      final ilb = ilbRaw.first as Map<String, dynamic>;
      boxId = ilb['box_id'] as String?;
      final box = ilb['boxes'] as Map<String, dynamic>?;
      boxTitle = box?['title'] as String?;
      boxContainerNumber = box?['container_number']?.toString();
    } else if (ilbRaw is Map<String, dynamic>) {
      boxId = ilbRaw['box_id'] as String?;
      final box = ilbRaw['boxes'] as Map<String, dynamic>?;
      boxTitle = box?['title'] as String?;
      boxContainerNumber = box?['container_number']?.toString();
    }

    return ItemLocation(
      id: json['id'] as String,
      itemId: json['item_id'] as String,
      quantity: (json['quantity'] as num).toInt(),
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      cabinetId: cabinetId,
      boxId: boxId,
      cabinetTitle: cabinetTitle,
      cabinetContainerNumber: cabinetContainerNumber,
      boxTitle: boxTitle,
      boxContainerNumber: boxContainerNumber,
    );
  }

  bool matchesLocation({String? cabinetId, String? boxId}) =>
      this.cabinetId == cabinetId && this.boxId == boxId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ItemLocation &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'ItemLocation(id: $id, itemId: $itemId, qty: $quantity)';
}
