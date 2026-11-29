import 'package:flutter_test/flutter_test.dart';
import 'package:organizer/models/item_field.dart';

void main() {
  test('a typed value is stored in the column of its kind only', () {
    expect(ItemFieldValue.columnsFor(FieldKind.text, '  Espresso '), {
      'value_text': 'Espresso',
      'value_number': null,
      'value_date': null,
      'value_bool': null,
    });
    expect(
      ItemFieldValue.columnsFor(FieldKind.number, '2,5')!['value_number'],
      2.5,
    );
    expect(
      ItemFieldValue.columnsFor(FieldKind.date, DateTime(2027, 3, 4))![
          'value_date'],
      '2027-03-04',
    );
    expect(
      ItemFieldValue.columnsFor(FieldKind.boolean, false)!['value_bool'],
      false,
    );
  });

  test('empty or malformed input is rejected', () {
    expect(ItemFieldValue.columnsFor(FieldKind.text, '   '), isNull);
    expect(ItemFieldValue.columnsFor(FieldKind.number, 'viel'), isNull);
    expect(ItemFieldValue.columnsFor(FieldKind.date, '2027-03-04'), isNull);
    expect(ItemFieldValue.columnsFor(FieldKind.boolean, null), isNull);
  });

  test('numbers are shown without a needless decimal, with their unit', () {
    FieldDefinition field(String unit) => FieldDefinition(
        id: 'f', householdId: 'h', name: 'Volumen', kind: FieldKind.number, unit: unit);
    expect(ItemFieldValue(field: field('ml'), number: 250.0).numberText, '250 ml');
    expect(ItemFieldValue(field: field('l'), number: 1.5).numberText, '1,5 l');
    expect(ItemFieldValue(field: field(''), number: 3).numberText, '3');
  });

  test('days until expiry ignore the time of day', () {
    final item = ExpiringItem(
        itemId: 'i', title: 'Hafermilch', date: DateTime(2026, 12, 8));
    expect(item.daysFrom(DateTime(2026, 11, 29, 23, 59)), 9);
    expect(item.daysFrom(DateTime(2026, 12, 9, 0, 1)), -1);
  });
}
