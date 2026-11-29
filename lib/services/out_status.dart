import '../models/box_removal.dart';
import '../models/item_removal.dart';
import 'box_removal_service.dart';
import 'removal_service.dart';

/// What is out in a household, read once and shared.
///
/// Every card on a screen wants to know whether its item or box is out.
/// Asking the server per card means dozens of requests for one list; this
/// reads all open removals of the household in two requests and answers the
/// cards from that. The answer is reused for a few seconds and thrown away
/// whenever something is taken out or put back.
class OutStatus {
  OutStatus._();
  static final OutStatus instance = OutStatus._();

  static const _freshFor = Duration(seconds: 5);

  final _removals = RemovalService();
  final _boxRemovals = BoxRemovalService();

  String? _householdId;
  DateTime _loadedAt = DateTime.fromMillisecondsSinceEpoch(0);
  Future<_Snapshot>? _snapshot;

  /// Forget what was read; the next question asks the server again.
  void invalidate() => _snapshot = null;

  Future<_Snapshot> _load(String householdId) {
    final fresh = _snapshot != null &&
        _householdId == householdId &&
        DateTime.now().difference(_loadedAt) < _freshFor;
    if (fresh) return _snapshot!;

    _householdId = householdId;
    _loadedAt = DateTime.now();
    final loading = Future.wait([
      _removals.getActiveRemovals(householdId),
      _boxRemovals.getActiveBoxRemovals(householdId),
    ]).then((results) => _Snapshot(
          results[0] as List<ItemRemoval>,
          results[1] as List<BoxRemoval>,
        ));
    _snapshot = loading;
    // A failed read must not be served again.
    loading.catchError((Object _) {
      if (identical(_snapshot, loading)) _snapshot = null;
      return _Snapshot(const [], const []);
    });
    return loading;
  }

  /// Pieces of [itemId] that are out. With a place given, only those taken
  /// from that place.
  Future<int> itemOut(
    String householdId,
    String itemId, {
    String? cabinetId,
    String? boxId,
  }) async {
    final snapshot = await _load(householdId);
    return snapshot.itemOut(itemId, cabinetId: cabinetId, boxId: boxId);
  }

  /// The open removal of [boxId], or null if the box is in place.
  Future<BoxRemoval?> boxRemoval(String householdId, String boxId) async {
    final snapshot = await _load(householdId);
    return snapshot.boxes[boxId];
  }
}

class _Snapshot {
  final List<ItemRemoval> items;
  final Map<String, BoxRemoval> boxes;

  _Snapshot(this.items, List<BoxRemoval> boxRemovals)
      : boxes = {for (final r in boxRemovals) r.boxId: r};

  int itemOut(String itemId, {String? cabinetId, String? boxId}) {
    var out = 0;
    for (final r in items) {
      if (r.itemId != itemId) continue;
      if (boxId != null && r.fromBoxId != boxId) continue;
      if (boxId == null &&
          cabinetId != null &&
          (r.fromCabinetId != cabinetId || r.fromBoxId != null)) {
        continue;
      }
      out += r.quantityOut;
    }
    return out;
  }
}
