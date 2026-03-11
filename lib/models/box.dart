class ItemBox {
  final String id;
  final String householdId;
  final int containerNumber;
  final String? cabinetId;
  final String? parentBoxId;
  final String title;
  final String? category;
  final String? description;
  final String? color;
  final String? qrCodeData;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ItemBox({
    required this.id,
    required this.householdId,
    required this.containerNumber,
    this.cabinetId,
    this.parentBoxId,
    required this.title,
    this.category,
    this.description,
    this.color,
    this.qrCodeData,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ItemBox.fromJson(Map<String, dynamic> json) {
    return ItemBox(
      id: json['id'] as String,
      householdId: json['household_id'] as String,
      containerNumber: json['container_number'] as int,
      cabinetId: json['cabinet_id'] as String?,
      parentBoxId: json['parent_box_id'] as String?,
      title: json['title'] as String,
      category: json['category'] as String?,
      description: json['description'] as String?,
      color: json['color'] as String?,
      qrCodeData: json['qr_code_data'] as String?,
      createdBy: json['created_by'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'household_id': householdId,
      'container_number': containerNumber,
      'cabinet_id': cabinetId,
      'parent_box_id': parentBoxId,
      'title': title,
      'category': category,
      'description': description,
      'color': color,
      'qr_code_data': qrCodeData,
      'created_by': createdBy,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  ItemBox copyWith({
    String? id,
    String? householdId,
    int? containerNumber,
    String? cabinetId,
    String? parentBoxId,
    String? title,
    String? category,
    String? description,
    String? color,
    String? qrCodeData,
    String? createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ItemBox(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      containerNumber: containerNumber ?? this.containerNumber,
      cabinetId: cabinetId ?? this.cabinetId,
      parentBoxId: parentBoxId ?? this.parentBoxId,
      title: title ?? this.title,
      category: category ?? this.category,
      description: description ?? this.description,
      color: color ?? this.color,
      qrCodeData: qrCodeData ?? this.qrCodeData,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ItemBox && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'ItemBox(id: $id, title: $title, #$containerNumber)';
}
