class Item {
  // ── Core fields (items table) ──────────────────────────────────
  final String id;
  final String householdId;
  final int itemNumber;
  final String title;
  final String description;
  final String color;
  final String notes;
  final String matrixCodeData;
  final String externalBarcode;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  // ── Computed / joined fields (from related tables) ─────────────
  /// Total quantity across all locations (SUM of item_locations.quantity).
  final int quantity;

  /// Primary location IDs (from oldest item_location).
  final String? cabinetId;
  final String? boxId;

  /// Category names (from item_categories junction → categories).
  final List<String> categories;

  /// Tag names (from item_tags junction → tags).
  final List<String> tags;

  /// Purchase details (from item_purchase_details table).
  final DateTime? purchaseDate;
  final double? purchasePrice;
  final String? purchaseCurrency;

  /// Warranty (from item_warranty table).
  final DateTime? warrantyUntil;

  /// Per-location quantity when displaying items in a container context.
  /// Null means use [quantity] (the item is not distributed).
  final int? locationQuantity;

  const Item({
    required this.id,
    required this.householdId,
    required this.itemNumber,
    required this.title,
    this.description = '',
    this.color = '',
    this.notes = '',
    this.matrixCodeData = '',
    this.externalBarcode = '',
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
    this.quantity = 0,
    this.cabinetId,
    this.boxId,
    this.categories = const [],
    this.tags = const [],
    this.purchaseDate,
    this.purchasePrice,
    this.purchaseCurrency,
    this.warrantyUntil,
    this.locationQuantity,
  });

  /// Parses an item from a PostgREST response that may include embedded
  /// relations (item_locations, item_categories, item_tags, etc.).
  factory Item.fromJson(Map<String, dynamic> json) {
    // ── Categories from junction table ───────────────────────────
    final catsRaw = json['item_categories'];
    final categoriesData = catsRaw is List ? catsRaw : null;
    final categories = categoriesData
            ?.map((e) {
              final cat = e['categories'];
              if (cat is Map<String, dynamic>) return cat['name'] as String? ?? '';
              return '';
            })
            .where((s) => s.isNotEmpty)
            .toList() ??
        const [];

    // ── Tags from junction table ─────────────────────────────────
    final tagsRaw = json['item_tags'];
    final tagsData = tagsRaw is List ? tagsRaw : null;
    final tags = tagsData
            ?.map((e) {
              final tag = e['tags'];
              if (tag is Map<String, dynamic>) return tag['name'] as String? ?? '';
              return '';
            })
            .where((s) => s.isNotEmpty)
            .toList() ??
        const [];

    // ── Purchase details ─────────────────────────────────────────
    final purchaseRaw = json['item_purchase_details'];
    Map<String, dynamic>? purchase;
    if (purchaseRaw is List && purchaseRaw.isNotEmpty) {
      purchase = purchaseRaw.first as Map<String, dynamic>;
    } else if (purchaseRaw is Map<String, dynamic>) {
      purchase = purchaseRaw;
    }

    // ── Warranty ─────────────────────────────────────────────────
    final warrantyRaw = json['item_warranty'];
    Map<String, dynamic>? warranty;
    if (warrantyRaw is List && warrantyRaw.isNotEmpty) {
      warranty = warrantyRaw.first as Map<String, dynamic>;
    } else if (warrantyRaw is Map<String, dynamic>) {
      warranty = warrantyRaw;
    }

    // ── Locations → quantity & primary location ──────────────────
    final locsRaw = json['item_locations'];
    final locationsData = locsRaw is List ? locsRaw : null;
    int totalQuantity = 0;
    String? primaryCabinetId;
    String? primaryBoxId;
    if (locationsData != null && locationsData.isNotEmpty) {
      for (final loc in locationsData) {
        totalQuantity += ((loc as Map<String, dynamic>)['quantity'] as num?)?.toInt() ?? 0;
      }
      final primary = locationsData.first as Map<String, dynamic>;
      primaryCabinetId = _extractId(primary, 'item_location_cabinet', 'cabinet_id');
      primaryBoxId = _extractId(primary, 'item_location_box', 'box_id');
    }

    return Item(
      id: json['id'] as String,
      householdId: json['household_id'] as String,
      itemNumber: json['item_number'] as int,
      title: json['title'] as String,
      description: (json['description'] as String?) ?? '',
      color: (json['color'] as String?) ?? '',
      notes: (json['notes'] as String?) ?? '',
      matrixCodeData: (json['matrix_code_data'] as String?) ?? '',
      externalBarcode: (json['external_barcode'] as String?) ?? '',
      createdBy: json['created_by'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      quantity: totalQuantity,
      cabinetId: primaryCabinetId,
      boxId: primaryBoxId,
      categories: categories,
      tags: tags,
      purchaseDate: purchase?['purchase_date'] != null
          ? DateTime.parse(purchase!['purchase_date'] as String)
          : null,
      purchasePrice: (purchase?['purchase_price'] as num?)?.toDouble(),
      purchaseCurrency: purchase?['purchase_currency'] as String?,
      warrantyUntil: warranty?['warranty_until'] != null
          ? DateTime.parse(warranty!['warranty_until'] as String)
          : null,
    );
  }

  /// Only serialises fields that belong to the items table.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'household_id': householdId,
      'item_number': itemNumber,
      'title': title,
      'description': description,
      'color': color,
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
    String? title,
    String? description,
    String? color,
    String? notes,
    String? matrixCodeData,
    String? externalBarcode,
    String? createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? quantity,
    String? cabinetId,
    String? boxId,
    List<String>? categories,
    List<String>? tags,
    DateTime? purchaseDate,
    double? purchasePrice,
    String? purchaseCurrency,
    DateTime? warrantyUntil,
    int? locationQuantity,
  }) {
    return Item(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      itemNumber: itemNumber ?? this.itemNumber,
      title: title ?? this.title,
      description: description ?? this.description,
      color: color ?? this.color,
      notes: notes ?? this.notes,
      matrixCodeData: matrixCodeData ?? this.matrixCodeData,
      externalBarcode: externalBarcode ?? this.externalBarcode,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      quantity: quantity ?? this.quantity,
      cabinetId: cabinetId ?? this.cabinetId,
      boxId: boxId ?? this.boxId,
      categories: categories ?? this.categories,
      tags: tags ?? this.tags,
      purchaseDate: purchaseDate ?? this.purchaseDate,
      purchasePrice: purchasePrice ?? this.purchasePrice,
      purchaseCurrency: purchaseCurrency ?? this.purchaseCurrency,
      warrantyUntil: warrantyUntil ?? this.warrantyUntil,
      locationQuantity: locationQuantity ?? this.locationQuantity,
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

  // ── Private helpers ────────────────────────────────────────────

  static String? _extractId(
      Map<String, dynamic> parent, String relation, String field) {
    final raw = parent[relation];
    if (raw is Map<String, dynamic>) return raw[field] as String?;
    if (raw is List && raw.isNotEmpty) {
      return (raw.first as Map<String, dynamic>)[field] as String?;
    }
    return null;
  }
}
