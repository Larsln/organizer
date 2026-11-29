/// The kind of value a property holds.
enum FieldKind {
  text,
  number,
  date,
  boolean;

  static FieldKind fromName(String name) =>
      values.firstWhere((k) => k.name == name, orElse: () => FieldKind.text);
}

/// A property a household defined once, such as "Volumen" or "Haltbar bis".
class FieldDefinition {
  final String id;
  final String householdId;
  final String name;
  final FieldKind kind;
  final String unit;

  /// Meaning the app attaches to the field. `expiry` feeds "expires soon";
  /// null for plain fields.
  final String? role;

  const FieldDefinition({
    required this.id,
    required this.householdId,
    required this.name,
    required this.kind,
    this.unit = '',
    this.role,
  });

  static const roleExpiry = 'expiry';

  bool get isExpiry => role == roleExpiry;

  factory FieldDefinition.fromJson(Map<String, dynamic> json) =>
      FieldDefinition(
        id: json['id'] as String,
        householdId: json['household_id'] as String,
        name: json['name'] as String,
        kind: FieldKind.fromName(json['kind'] as String),
        unit: json['unit'] as String? ?? '',
        role: json['role'] as String?,
      );
}

/// The value one item has for one property.
class ItemFieldValue {
  final FieldDefinition field;
  final String? text;
  final num? number;
  final DateTime? date;
  final bool? boolean;

  const ItemFieldValue({
    required this.field,
    this.text,
    this.number,
    this.date,
    this.boolean,
  });

  factory ItemFieldValue.fromJson(Map<String, dynamic> json) => ItemFieldValue(
        field: FieldDefinition.fromJson(
            json['field_definitions'] as Map<String, dynamic>),
        text: json['value_text'] as String?,
        number: json['value_number'] as num?,
        date: json['value_date'] == null
            ? null
            : DateTime.parse(json['value_date'] as String),
        boolean: json['value_bool'] as bool?,
      );

  /// The columns to store for a value typed in by a person. Returns null if
  /// [input] is not a valid value for [kind].
  static Map<String, dynamic>? columnsFor(FieldKind kind, Object? input) {
    final empty = <String, dynamic>{
      'value_text': null,
      'value_number': null,
      'value_date': null,
      'value_bool': null,
    };
    switch (kind) {
      case FieldKind.text:
        final text = (input as String?)?.trim() ?? '';
        return text.isEmpty ? null : {...empty, 'value_text': text};
      case FieldKind.number:
        final number = input is num
            ? input
            : num.tryParse((input as String? ?? '').trim().replaceAll(',', '.'));
        return number == null ? null : {...empty, 'value_number': number};
      case FieldKind.date:
        if (input is! DateTime) return null;
        final day = '${input.year.toString().padLeft(4, '0')}-'
            '${input.month.toString().padLeft(2, '0')}-'
            '${input.day.toString().padLeft(2, '0')}';
        return {...empty, 'value_date': day};
      case FieldKind.boolean:
        return input is bool ? {...empty, 'value_bool': input} : null;
    }
  }

  /// The number without a trailing ".0", with the unit.
  String get numberText {
    final n = number;
    if (n == null) return '';
    final plain = n == n.roundToDouble()
        ? n.toInt().toString()
        : n.toString().replaceAll('.', ',');
    return field.unit.isEmpty ? plain : '$plain ${field.unit}';
  }
}

/// An item whose expiry date is near or past.
class ExpiringItem {
  final String itemId;
  final String title;
  final DateTime date;

  const ExpiringItem({
    required this.itemId,
    required this.title,
    required this.date,
  });

  /// Whole days from [today] until the date; negative once it has passed.
  int daysFrom(DateTime today) => DateTime(date.year, date.month, date.day)
      .difference(DateTime(today.year, today.month, today.day))
      .inDays;
}
