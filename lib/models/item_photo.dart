class ItemPhoto {
  final String id;
  final String itemId;
  final String storagePath;
  final String fileName;
  final int sortOrder;
  final DateTime createdAt;

  const ItemPhoto({
    required this.id,
    required this.itemId,
    required this.storagePath,
    required this.fileName,
    required this.sortOrder,
    required this.createdAt,
  });

  factory ItemPhoto.fromJson(Map<String, dynamic> json) {
    return ItemPhoto(
      id: json['id'] as String,
      itemId: json['item_id'] as String,
      storagePath: json['storage_path'] as String,
      fileName: json['file_name'] as String,
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'item_id': itemId,
      'storage_path': storagePath,
      'file_name': fileName,
      'sort_order': sortOrder,
      'created_at': createdAt.toIso8601String(),
    };
  }

  ItemPhoto copyWith({
    String? id,
    String? itemId,
    String? storagePath,
    String? fileName,
    int? sortOrder,
    DateTime? createdAt,
  }) {
    return ItemPhoto(
      id: id ?? this.id,
      itemId: itemId ?? this.itemId,
      storagePath: storagePath ?? this.storagePath,
      fileName: fileName ?? this.fileName,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ItemPhoto && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'ItemPhoto(id: $id, fileName: $fileName)';
}
