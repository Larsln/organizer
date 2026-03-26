class ItemBox {
  final String id;
  final String householdId;
  final String containerNumber;
  final String title;
  final String description;
  final String color;
  final String qrCodeData;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Placement (from box_in_cabinet / box_in_box tables). Null = loose box.
  final String? cabinetId;
  final String? parentBoxId;

  /// Category names (from box_categories junction → categories).
  final List<String> categories;

  const ItemBox({
    required this.id,
    required this.householdId,
    required this.containerNumber,
    required this.title,
    this.description = '',
    this.color = '',
    this.qrCodeData = '',
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
    this.cabinetId,
    this.parentBoxId,
    this.categories = const [],
  });

  factory ItemBox.fromJson(Map<String, dynamic> json) {
    // Parse placement from sub-tables
    String? cabinetId;
    final bicRaw = json['box_in_cabinet'];
    if (bicRaw is List && bicRaw.isNotEmpty) {
      cabinetId = (bicRaw.first as Map<String, dynamic>)['cabinet_id'] as String?;
    } else if (bicRaw is Map<String, dynamic>) {
      cabinetId = bicRaw['cabinet_id'] as String?;
    }

    String? parentBoxId;
    final bibRaw = json['box_in_box'];
    if (bibRaw is List && bibRaw.isNotEmpty) {
      parentBoxId = (bibRaw.first as Map<String, dynamic>)['parent_box_id'] as String?;
    } else if (bibRaw is Map<String, dynamic>) {
      parentBoxId = bibRaw['parent_box_id'] as String?;
    }

    // Parse categories from junction table
    final catsRaw = json['box_categories'];
    final catsData = catsRaw is List ? catsRaw : null;
    final categories = catsData
            ?.map((e) {
              final cat = e['categories'];
              if (cat is Map<String, dynamic>) return cat['name'] as String? ?? '';
              return '';
            })
            .where((s) => s.isNotEmpty)
            .toList() ??
        const [];

    return ItemBox(
      id: json['id'] as String,
      householdId: json['household_id'] as String,
      containerNumber: json['container_number'].toString(),
      title: json['title'] as String,
      description: (json['description'] as String?) ?? '',
      color: (json['color'] as String?) ?? '',
      qrCodeData: (json['qr_code_data'] as String?) ?? '',
      createdBy: json['created_by'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      cabinetId: cabinetId,
      parentBoxId: parentBoxId,
      categories: categories,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'household_id': householdId,
      'container_number': containerNumber,
      'title': title,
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
    String? containerNumber,
    String? title,
    String? description,
    String? color,
    String? qrCodeData,
    String? createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? cabinetId,
    String? parentBoxId,
    List<String>? categories,
  }) {
    return ItemBox(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      containerNumber: containerNumber ?? this.containerNumber,
      title: title ?? this.title,
      description: description ?? this.description,
      color: color ?? this.color,
      qrCodeData: qrCodeData ?? this.qrCodeData,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      cabinetId: cabinetId ?? this.cabinetId,
      parentBoxId: parentBoxId ?? this.parentBoxId,
      categories: categories ?? this.categories,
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
