import 'package:flutter_test/flutter_test.dart';
import 'package:organizer/models/box.dart';
import 'package:organizer/models/item.dart';

const _base = {
  'id': 'item-1',
  'household_id': 'hh-1',
  'item_number': 6,
  'title': 'Akkuschrauber',
  'created_by': 'user-1',
  'created_at': '2026-03-26T10:00:00Z',
  'updated_at': '2026-03-26T10:00:00Z',
};

void main() {
  group('Item.fromJson', () {
    test('sums quantities over all locations and takes the first as primary',
        () {
      final item = Item.fromJson({
        ..._base,
        'item_locations': [
          {
            'id': 'loc-1',
            'quantity': 2,
            'item_location_box': {'box_id': 'box-1'},
            'item_location_cabinet': null,
          },
          {
            'id': 'loc-2',
            'quantity': 3,
            'item_location_box': null,
            'item_location_cabinet': {'cabinet_id': 'cab-1'},
          },
        ],
      });

      expect(item.quantity, 5);
      expect(item.boxId, 'box-1');
      expect(item.cabinetId, isNull);
    });

    test('reads categories and tags from the junction tables', () {
      final item = Item.fromJson({
        ..._base,
        'item_categories': [
          {
            'categories': {'name': 'Werkzeug'},
          },
          {'categories': null},
        ],
        'item_tags': [
          {
            'tags': {'name': 'verliehen'},
          },
        ],
      });

      expect(item.categories, ['Werkzeug']);
      expect(item.tags, ['verliehen']);
    });

    test('parses a bare row without any joined tables', () {
      final item = Item.fromJson(_base);

      expect(item.title, 'Akkuschrauber');
      expect(item.quantity, 0);
      expect(item.description, '');
      expect(item.boxId, isNull);
      expect(item.cabinetId, isNull);
      expect(item.categories, isEmpty);
    });
  });

  group('ItemBox.fromJson', () {
    const box = {
      'id': 'box-1',
      'household_id': 'hh-1',
      'container_number': 3,
      'title': 'Werkzeugkiste',
      'created_by': 'user-1',
      'created_at': '2026-03-26T10:00:00Z',
      'updated_at': '2026-03-26T10:00:00Z',
    };

    test('is a free box without placement rows', () {
      final parsed = ItemBox.fromJson(box);

      expect(parsed.containerNumber, '3');
      expect(parsed.cabinetId, isNull);
      expect(parsed.parentBoxId, isNull);
    });

    test('reads the cabinet placement whether it arrives as list or object',
        () {
      expect(
        ItemBox.fromJson({
          ...box,
          'box_in_cabinet': [
            {'cabinet_id': 'cab-1'},
          ],
        }).cabinetId,
        'cab-1',
      );
      expect(
        ItemBox.fromJson({
          ...box,
          'box_in_cabinet': {'cabinet_id': 'cab-1'},
        }).cabinetId,
        'cab-1',
      );
    });

    test('reads the parent box', () {
      final parsed = ItemBox.fromJson({
        ...box,
        'box_in_box': {'parent_box_id': 'box-0'},
      });

      expect(parsed.parentBoxId, 'box-0');
    });
  });
}
