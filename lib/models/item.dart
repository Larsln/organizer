class Item {
  final String id;
  final String householdId;
  final int itemNumber;
  final String? boxId;
  final String? cabinetId;
  final String title;
  final String? description;
  final String? category;
  final List<String> tags;
  final int quantity;
  final String? color;
  final DateTime? purchaseDate;
  final double? purchasePrice;
  final String? purchaseCurrency;
  final DateTime? warrantyUntil;
  final String? notes;
  final String? matrixCodeData;
  final String? externalBarcode;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Item({
    required this.id,
    required this.householdId,
    required this.itemNumber,
    this.boxId,
    this.cabinetId,
    required this.title,
    this.description,
    this.category,
    this.tags = const [],
    this.quantity = 1,
    this.color,
    this.purchaseDate,
    this.purchasePrice,
    this.purchaseCurrency,
    this.warrantyUntil,
    this.notes,
    this.matrixCodeData,
    this.externalBarcode,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Item.fromJson(Map<String, dynamic> json) {
    return Item(
      id: json['id'] as String,
      householdId: json['household_id'] as String,
      itemNumber: json['item_number'] as int,
      boxId: json['box_id'] as String?,
      cabinetId: json['cabinet_id'] as String?,
      title: json['title'] as String,
      description: json['description'] as String?,
      category: json['category'] as String?,
      tags: (json['tags'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      color: json['color'] as String?,
      purchaseDate: json['purchase_date'] != null
          ? DateTime.parse(json['purchase_date'] as String)
          : null,
      purchasePrice: (json['purchase_price'] as num?)?.toDouble(),
      purchaseCurrency: json['purchase_currency'] as String?,
      warrantyUntil: json['warranty_until'] != null
          ? DateTime.parse(json['warranty_until'] as String)
          : null,
      notes: json['notes'] as String?,
      matrixCodeData: json['matrix_code_data'] as String?,
      externalBarcode: json['external_barcode'] as String?,
      createdBy: json['created_by'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'household_id': householdId,
      'item_number': itemNumber,
      'box_id': boxId,
      'cabinet_id': cabinetId,
      'title': title,
      'description': description,
      'category': category,
      'tags': tags,
      'quantity': quantity,
      'color': color,
      'purchase_date': purchaseDate?.toIso8601String(),
      'purchase_price': purchasePrice,
      'purchase_currency': purchaseCurrency,
      'warranty_until': warrantyUntil?.toIso8601String(),
      'notes': notes,
      'matrix_code_data': matrixCodeData,
      'external_barcode': externalBarcode,
      'created_by': createdBy,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  Item copyWith({
    String? id,
    String? householdId,
    int? itemNumber,
    String? boxId,
    String? cabinetId,
    String? title,
    String? description,
    String? category,
    List<String>? tags,
    int? quantity,
    String? color,
    DateTime? purchaseDate,
    double? purchasePrice,
    String? purchaseCurrency,
    DateTime? warrantyUntil,
    String? notes,
    String? matrixCodeData,
    String? externalBarcode,
    String? createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Item(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      itemNumber: itemNumber ?? this.itemNumber,
      boxId: boxId ?? this.boxId,
      cabinetId: cabinetId ?? this.cabinetId,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      tags: tags ?? this.tags,
      quantity: quantity ?? this.quantity,
      color: color ?? this.color,
      purchaseDate: purchaseDate ?? this.purchaseDate,
      purchasePrice: purchasePrice ?? this.purchasePrice,
      purchaseCurrency: purchaseCurrency ?? this.purchaseCurrency,
      warrantyUntil: warrantyUntil ?? this.warrantyUntil,
      notes: notes ?? this.notes,
      matrixCodeData: matrixCodeData ?? this.matrixCodeData,
      externalBarcode: externalBarcode ?? this.externalBarcode,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Item && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Item(id: $id, title: $title, #$itemNumber)';
}
