import Foundation

/// Taking things out, putting them back, and booking them as gone.
enum StockAPI {
    // MARK: What is out

    static func activeRemovals(item id: String) async throws -> [ActiveRemoval] {
        try await Backend.get("items/\(id)/removals")
    }

    static func history(item id: String) async throws -> [HistoryEntry] {
        try await Backend.get("items/\(id)/history")
    }

    // MARK: Items

    /// Takes pieces out that are expected back; the stock stays.
    static func takeOut(item: Item, quantity: Int, from place: Place, note: String) async throws {
        var body = place.row
        body["quantity"] = .integer(quantity)
        body["note"] = .string(note)
        try await Backend.run("POST", "items/\(item.id)/take-out", body)
    }

    /// Books pieces as gone for good: records why and lowers the stock at their place.
    /// `hideWhenEmpty` decides along the way whether the item leaves the lists once nothing is
    /// left; nil keeps what the item is set to.
    static func takeForGood(
        item: Item, quantity: Int, at location: ItemLocation?, reason: RemovalReason, note: String,
        hideWhenEmpty: Bool? = nil
    ) async throws {
        var body: Row = [
            "quantity": .integer(quantity), "location_id": .optional(location?.id),
            "reason": .string(reason.rawValue), "note": .string(note),
        ]
        if let hideWhenEmpty { body["hide_when_empty"] = .bool(hideWhenEmpty) }
        try await Backend.run("POST", "items/\(item.id)/take-out", body)
    }

    /// Puts pieces back, oldest removal first: where they were taken from, or at `place`.
    static func putBack(_ removals: [ActiveRemoval], quantity: Int, to place: Place? = nil) async throws {
        guard let item = removals.first?.itemId else { return }
        var body: Row = ["quantity": .integer(quantity), "removal_ids": .strings(removals.map(\.id))]
        if let place { body["to"] = .object(place.row) }
        try await Backend.run("POST", "items/\(item)/put-back", body)
    }

    /// Pieces that were taken out and will not come back: closes their removals and books them
    /// as gone.
    static func writeOff(
        item: Item, removals: [ActiveRemoval], quantity: Int, reason: RemovalReason, note: String
    ) async throws {
        try await Backend.run("POST", "items/\(item.id)/put-back", [
            "quantity": .integer(quantity), "removal_ids": .strings(removals.map(\.id)),
            "reason": .string(reason.rawValue), "note": .string(note),
        ])
    }

    // MARK: Boxes

    static func takeOut(box: Box, note: String) async throws {
        try await Backend.run("POST", "boxes/\(box.id)/take-out", ["note": .string(note)])
    }

    static func putBack(box removal: BoxRemoval) async throws {
        try await Backend.run("POST", "boxes/\(removal.boxId)/put-back")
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
        try await Backend.getPlain("households/\(household)/out")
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
