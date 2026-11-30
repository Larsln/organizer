import Foundation

/// Taking things out, putting them back, and booking them as gone.
enum StockAPI {
    private static var store: LocalStore { .shared }

    // MARK: What is out

    static func activeRemovals(item id: String) async throws -> [ActiveRemoval] {
        try await store.read { $0.removals(of: id) }
    }

    static func history(item id: String) async throws -> [HistoryEntry] {
        try await store.history(of: id)
    }

    // MARK: Items

    /// Takes pieces out that are expected back; the stock stays.
    static func takeOut(item: Item, quantity: Int, from place: Place, note: String) async throws {
        // The device names the removal, so the pieces can be put back before the server knows it.
        let removal = UUID().uuidString.lowercased()
        var body = place.row
        body["id"] = .string(removal)
        body["quantity"] = .integer(quantity)
        body["note"] = .string(note)
        try await store.write(PendingChange("POST", "items/\(item.id)/take-out", body), about: .text(item.title)) {
            try $0.takeOut(item: item.id, quantity: quantity, from: place, removal: removal, note: note)
        }
    }

    /// Books pieces as gone for good: records why and lowers the stock at their place.
    /// `hideWhenEmpty` decides along the way whether the item leaves the lists once nothing is
    /// left; nil keeps what the item is set to.
    static func takeForGood(
        item: Item, quantity: Int, at location: ItemLocation?, reason: RemovalReason, note: String,
        hideWhenEmpty: Bool? = nil
    ) async throws {
        // Named by its place, not by the id of the location: the device and the server know the
        // same places, but not always under the same ids.
        let place = location.map { Place(cabinetId: $0.cabinetId, boxId: $0.boxId) } ?? .loose
        var body = place.row
        body["quantity"] = .integer(quantity)
        body["reason"] = .string(reason.rawValue)
        body["note"] = .string(note)
        if let hideWhenEmpty { body["hide_when_empty"] = .bool(hideWhenEmpty) }
        try await store.write(PendingChange("POST", "items/\(item.id)/take-out", body), about: .text(item.title)) {
            try $0.takeOut(
                item: item.id, quantity: quantity, from: place, removal: "", reason: reason, note: note,
                hideWhenEmpty: hideWhenEmpty)
        }
    }

    /// Puts pieces back, oldest removal first: where they were taken from, or at `place`.
    static func putBack(_ removals: [ActiveRemoval], quantity: Int, to place: Place? = nil) async throws {
        guard let item = removals.first?.itemId else { return }
        let ids = removals.map(\.id)
        var body: Row = ["quantity": .integer(quantity), "removal_ids": .strings(ids)]
        if let place { body["to"] = .object(place.row) }
        try await store.write(PendingChange("POST", "items/\(item)/put-back", body), about: .item(item)) {
            try $0.putBack(item: item, quantity: quantity, removals: ids, to: place)
        }
    }

    /// Pieces that were taken out and will not come back: closes their removals and books them
    /// as gone.
    static func writeOff(
        item: Item, removals: [ActiveRemoval], quantity: Int, reason: RemovalReason, note: String
    ) async throws {
        let ids = removals.map(\.id)
        try await store.write(
            PendingChange("POST", "items/\(item.id)/put-back", [
                "quantity": .integer(quantity), "removal_ids": .strings(ids),
                "reason": .string(reason.rawValue), "note": .string(note),
            ]),
            about: .text(item.title)
        ) { try $0.putBack(item: item.id, quantity: quantity, removals: ids, writeOff: reason, note: note) }
    }

    // MARK: Boxes

    static func takeOut(box: Box, note: String) async throws {
        try await store.write(PendingChange("POST", "boxes/\(box.id)/take-out", ["note": .string(note)]), about: .text(box.title)) {
            try $0.takeOut(box: box.id)
        }
    }

    static func putBack(box removal: BoxRemoval) async throws {
        try await store.write(PendingChange("POST", "boxes/\(removal.boxId)/put-back"), about: .box(removal.boxId)) {
            try $0.putBack(box: removal.boxId)
        }
    }
}

/// What is out in a household, read once for a whole screen.
///
/// Every row of a list wants to know whether its item or box is out; this answers all of them
/// from one request.
struct OutSnapshot: Decodable, Sendable {
    let removals: [ActiveRemoval]
    let boxes: [String: BoxRemoval]

    static let empty = OutSnapshot(removals: [], boxRemovals: [])

    init(removals: [ActiveRemoval], boxRemovals: [BoxRemoval]) {
        self.removals = removals
        boxes = Dictionary(boxRemovals.map { ($0.boxId, $0) }, uniquingKeysWith: { first, _ in first })
    }

    private enum CodingKeys: String, CodingKey {
        case removals, boxes
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            removals: try c.decode([ActiveRemoval].self, forKey: .removals),
            boxRemovals: try c.decode([BoxRemoval].self, forKey: .boxes))
    }

    static func load(household: String) async throws -> OutSnapshot {
        try await LocalStore.shared.read { $0.out }
    }

    /// Pieces of an item that are out. With a place given, only those taken from that place.
    func out(item id: String, from place: Place? = nil) -> Int {
        removals.reduce(0) { sum, removal in
            guard removal.itemId == id else { return sum }
            if let place, !(removal.fromCabinetId == place.cabinetId && removal.fromBoxId == place.boxId) {
                return sum
            }
            return sum + removal.quantityOut
        }
    }
}
