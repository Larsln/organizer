import 'package:flutter_test/flutter_test.dart';
import 'package:organizer/models/box.dart';
import 'package:organizer/widgets/move_sheet.dart';

ItemBox _box(String id, {String? parent}) => ItemBox.fromJson({
      'id': id,
      'household_id': 'hh-1',
      'container_number': 1,
      'title': id,
      'created_by': 'user-1',
      'created_at': '2026-03-26T10:00:00Z',
      'updated_at': '2026-03-26T10:00:00Z',
      if (parent != null)
        'box_in_box': [
          {'parent_box_id': parent},
        ],
    });

void main() {
  final boxes = [
    _box('crate'),
    _box('tray', parent: 'crate'),
    _box('tin', parent: 'tray'),
    _box('other'),
    _box('other-child', parent: 'other'),
  ];

  List<String> ids(String? moving) =>
      boxesAllowedAsTarget(boxes, moving).map((b) => b.id).toList();

  test('an item may go into any box', () {
    expect(ids(null), ['crate', 'tray', 'tin', 'other', 'other-child']);
  });

  test('a box cannot go into itself or anything inside it', () {
    expect(ids('crate'), ['other', 'other-child']);
    expect(ids('tray'), ['crate', 'other', 'other-child']);
  });

  test('a box without contents only excludes itself', () {
    expect(ids('tin'), ['crate', 'tray', 'other', 'other-child']);
  });
}
