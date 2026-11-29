import Foundation
import Supabase

/// Taking things out, putting them back, and booking them as gone.
enum StockAPI {
    private static var db: SupabaseClient { Backend.client }

    // MARK: What is out

    static func activeRemovals(household: String) async throws -> [ActiveRemoval] {
        try await db.from("active_removals").select()
            .eq("household_id", value: household).order("removed_at", ascending: false).execute().value
    }

    static func activeRemovals(item id: String) async throws -> [ActiveRemoval] {
        try await db.from("active_removals").select()
            .eq("item_id", value: id).order("removed_at", ascending: false).execute().value
    }

    static func activeBoxRemovals(household: String) async throws -> [BoxRemoval] {
        try await db.from("active_box_removals").select()
            .eq("household_id", value: household).order("removed_at", ascending: false).execute().value
    }

    static func activeBoxRemoval(box id: String) async throws -> BoxRemoval? {
        let rows: [BoxRemoval] = try await db.from("active_box_removals").select()
            .eq("box_id", value: id).limit(1).execute().value
        return rows.first
    }

    static func history(item id: String) async throws -> [HistoryEntry] {
        let rows: [HistoryEntry.Row] = try await db.from("item_removals")
            .select("removal_type, quantity_removed, reason, removed_at, item_returns(quantity_returned, returned_at)")
            .eq("item_id", value: id).execute().value
        return HistoryEntry.from(rows)
    }

    // MARK: Items

    /// Takes pieces out that are expected back; the stock stays.
    static func takeOut(item: Item, quantity: Int, from place: Place, note: String) async throws {
        try await recordRemoval(item: item, quantity: quantity, type: "temporary", from: place,
                                reason: note.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// Books pieces as gone for good: records why, then lowers the stock at their place.
    static func takeForGood(
        item: Item, quantity: Int, at location: ItemLocation?, reason: RemovalReason, note: String
    ) async throws {
        let place = location.map { Place(cabinetId: $0.cabinetId, boxId: $0.boxId) }
            ?? Place(cabinetId: item.cabinetId, boxId: item.boxId)
        try await recordRemoval(item: item, quantity: quantity, type: "permanent", from: place,
                                reason: reason.encode(note: note))
        if let location {
            if try await !InventoryAPI.reduce(location: location, by: quantity) {
                try await InventoryAPI.deleteItem(item.id)
            }
        } else {
            try await InventoryAPI.addStock(item: item.id, by: -quantity)
        }
    }

    private static func recordRemoval(
        item: Item, quantity: Int, type: String, from place: Place, reason: String
    ) async throws {
        let created: InventoryAPI.IDRow = try await db.from("item_removals").insert([
            "item_id": .string(item.id), "household_id": .string(item.householdId),
            "quantity_removed": .integer(quantity), "removal_type": .string(type),
            "reason": .string(reason), "removed_by": try Backend.requireUserID(),
        ] as Row).select("id").single().execute().value
        if let cabinetId = place.cabinetId {
            try await db.from("removal_source_cabinet")
                .insert(["removal_id": .string(created.id), "cabinet_id": .string(cabinetId)] as Row).execute()
        } else if let boxId = place.boxId {
            try await db.from("removal_source_box")
                .insert(["removal_id": .string(created.id), "box_id": .string(boxId)] as Row).execute()
        }
    }

    /// Puts pieces back where they were taken from, oldest removal first.
    static func putBack(_ removals: [ActiveRemoval], quantity: Int) async throws {
        try await close(removals, quantity: quantity) { _, _ in }
    }

    /// Pieces that were taken out and will not come back: closes their removals and books them
    /// as gone.
    static func writeOff(
        item: Item, removals: [ActiveRemoval], quantity: Int, reason: RemovalReason, note: String
    ) async throws {
        let locations = try await InventoryAPI.locations(item: item.id)
        try await close(removals, quantity: quantity) { removal, amount in
            let location = locations.first { $0.isAt(cabinetId: removal.fromCabinetId, boxId: removal.fromBoxId) }
            try await takeForGood(item: item, quantity: amount, at: location, reason: reason, note: note)
        }
    }

    private static func close(
        _ removals: [ActiveRemoval], quantity: Int,
        then: (ActiveRemoval, Int) async throws -> Void
    ) async throws {
        var remaining = quantity
        for removal in removals.sorted(by: { $0.removedAt < $1.removedAt }) where remaining > 0 {
            let amount = min(remaining, removal.quantityOut)
            guard amount > 0 else { continue }
            try await db.from("item_returns").insert([
                "removal_id": .string(removal.id), "quantity_returned": .integer(amount),
                "returned_by": try Backend.requireUserID(),
            ] as Row).execute()
            try await then(removal, amount)
            remaining -= amount
        }
    }

    // MARK: Boxes

    static func takeOut(box: Box, note: String) async throws {
        let created: InventoryAPI.IDRow = try await db.from("box_removals").insert([
            "box_id": .string(box.id), "household_id": .string(box.householdId),
            "reason": .string(note.trimmingCharacters(in: .whitespacesAndNewlines)),
            "removed_by": try Backend.requireUserID(),
        ] as Row).select("id").single().execute().value
        if let cabinetId = box.cabinetId {
            try await db.from("box_removal_source_cabinet")
                .insert(["removal_id": .string(created.id), "cabinet_id": .string(cabinetId)] as Row).execute()
        } else if let parentId = box.parentBoxId {
            try await db.from("box_removal_source_box")
                .insert(["removal_id": .string(created.id), "parent_box_id": .string(parentId)] as Row).execute()
        }
    }

    static func putBack(box removal: BoxRemoval) async throws {
        try await db.from("box_returns").insert([
            "removal_id": .string(removal.id), "returned_by": try Backend.requireUserID(),
        ] as Row).execute()
    }
}

/// What is out in a household, read once for a whole screen.
///
/// Every row of a list wants to know whether its item or box is out; this answers all of them
/// from two requests.
struct OutSnapshot: Sendable {
    let removals: [ActiveRemoval]
    let boxes: [String: BoxRemoval]

    static let empty = OutSnapshot(removals: [], boxRemovals: [])

    init(removals: [ActiveRemoval], boxRemovals: [BoxRemoval]) {
        self.removals = removals
        boxes = Dictionary(boxRemovals.map { ($0.boxId, $0) }, uniquingKeysWith: { first, _ in first })
    }

    static func load(household: String) async throws -> OutSnapshot {
        async let removals = StockAPI.activeRemovals(household: household)
        async let boxes = StockAPI.activeBoxRemovals(household: household)
        return try await OutSnapshot(removals: removals, boxRemovals: boxes)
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
