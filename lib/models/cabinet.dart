class Cabinet {
  final String id;
  final String householdId;
  final String containerNumber;
  final String title;
  final String description;
  final String location;
  final String qrCodeData;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Category names (from cabinet_categories junction → categories).
  final List<String> categories;

  const Cabinet({
    required this.id,
    required this.householdId,
    required this.containerNumber,
    required this.title,
    this.description = '',
    this.location = '',
    this.qrCodeData = '',
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
    this.categories = const [],
  });

  factory Cabinet.fromJson(Map<String, dynamic> json) {
    // Parse categories from junction table if embedded
    final catsRaw = json['cabinet_categories'];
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

    return Cabinet(
      id: json['id'] as String,
      householdId: json['household_id'] as String,
      containerNumber: json['container_number'].toString(),
      title: json['title'] as String,
      description: (json['description'] as String?) ?? '',
      location: (json['location'] as String?) ?? '',
      qrCodeData: (json['qr_code_data'] as String?) ?? '',
      createdBy: json['created_by'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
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
      'location': location,
      'qr_code_data': qrCodeData,
      'created_by': createdBy,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  Cabinet copyWith({
    String? id,
    String? householdId,
    String? containerNumber,
    String? title,
    String? description,
    String? location,
    String? qrCodeData,
    String? createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<String>? categories,
  }) {
    return Cabinet(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      containerNumber: containerNumber ?? this.containerNumber,
      title: title ?? this.title,
      description: description ?? this.description,
      location: location ?? this.location,
      qrCodeData: qrCodeData ?? this.qrCodeData,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      categories: categories ?? this.categories,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Cabinet && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Cabinet(id: $id, title: $title, #$containerNumber)';
}
