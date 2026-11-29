import Foundation
import Supabase

/// Where something is put: a cabinet, a box, or no fixed place.
struct Place: Hashable, Sendable {
    var cabinetId: String?
    var boxId: String?

    static let loose = Place()

    var isLoose: Bool { cabinetId == nil && boxId == nil }
}

/// Cabinets, boxes, items and where the items lie.
enum InventoryAPI {
    private static var db: SupabaseClient { Backend.client }

    // MARK: Cabinets

    static func cabinets(household: String) async throws -> [Cabinet] {
        try await db.from("cabinets").select(Cabinet.select)
            .eq("household_id", value: household).order("title").execute().value
    }

    static func cabinet(_ id: String) async throws -> Cabinet {
        try await db.from("cabinets").select(Cabinet.select).eq("id", value: id).single().execute().value
    }

    static func createCabinet(
        household: String, title: String, description: String, location: String, categories: [String]
    ) async throws -> Cabinet {
        let created: IDRow = try await db.from("cabinets").insert([
            "household_id": .string(household), "title": .string(title), "description": .string(description),
            "location": .string(location), "created_by": try Backend.requireUserID(),
        ] as Row).select("id").single().execute().value
        try await setCategories(categories, household: household, table: "cabinet_categories", column: "cabinet_id", id: created.id)
        return try await cabinet(created.id)
    }

    static func updateCabinet(
        _ cabinet: Cabinet, title: String, description: String, location: String, categories: [String]
    ) async throws {
        try await db.from("cabinets").update([
            "title": .string(title), "description": .string(description), "location": .string(location),
        ] as Row).eq("id", value: cabinet.id).execute()
        try await setCategories(categories, household: cabinet.householdId, table: "cabinet_categories", column: "cabinet_id", id: cabinet.id)
    }

    /// Deletes a cabinet. Its contents are deleted with it or stay in the household without a place.
    static func deleteCabinet(_ id: String, withContents: Bool) async throws {
        if withContents {
            for box in try await boxes(inCabinet: id) {
                try await deleteBox(box.id, withContents: true)
            }
            try await deleteItems(ids: itemIDs(table: "item_location_cabinet", column: "cabinet_id", value: id))
        } else {
            try await db.from("box_in_cabinet").delete().eq("cabinet_id", value: id).execute()
            try await db.from("item_location_cabinet").delete().eq("cabinet_id", value: id).execute()
        }
        try await db.from("cabinets").delete().eq("id", value: id).execute()
    }

    // MARK: Boxes

    static func boxes(household: String) async throws -> [Box] {
        try await db.from("boxes").select(Box.select)
            .eq("household_id", value: household).order("title").execute().value
    }

    static func box(_ id: String) async throws -> Box {
        try await db.from("boxes").select(Box.select).eq("id", value: id).single().execute().value
    }

    static func boxes(inCabinet cabinetId: String) async throws -> [Box] {
        let links: [BoxLink] = try await db.from("box_in_cabinet").select("box_id")
            .eq("cabinet_id", value: cabinetId).execute().value
        return try await boxes(ids: links.map(\.boxId))
    }

    static func boxes(inBox parentId: String) async throws -> [Box] {
        let links: [BoxLink] = try await db.from("box_in_box").select("box_id")
            .eq("parent_box_id", value: parentId).execute().value
        return try await boxes(ids: links.map(\.boxId))
    }

    private static func boxes(ids: [String]) async throws -> [Box] {
        guard !ids.isEmpty else { return [] }
        return try await db.from("boxes").select(Box.select).in("id", values: ids).order("title").execute().value
    }

    static func createBox(
        household: String, title: String, description: String, categories: [String], place: Place
    ) async throws -> Box {
        let created: IDRow = try await db.from("boxes").insert([
            "household_id": .string(household), "title": .string(title), "description": .string(description),
            "color": .string(""), "created_by": try Backend.requireUserID(),
        ] as Row).select("id").single().execute().value
        try await placeBox(created.id, at: place)
        try await setCategories(categories, household: household, table: "box_categories", column: "box_id", id: created.id)
        return try await box(created.id)
    }

    static func updateBox(_ box: Box, title: String, description: String, categories: [String]) async throws {
        try await db.from("boxes").update([
            "title": .string(title), "description": .string(description),
        ] as Row).eq("id", value: box.id).execute()
        try await setCategories(categories, household: box.householdId, table: "box_categories", column: "box_id", id: box.id)
    }

    /// Moves a box, with everything inside, to another place.
    static func moveBox(_ id: String, to place: Place) async throws {
        try await db.from("box_in_cabinet").delete().eq("box_id", value: id).execute()
        try await db.from("box_in_box").delete().eq("box_id", value: id).execute()
        try await placeBox(id, at: place)
    }

    private static func placeBox(_ id: String, at place: Place) async throws {
        if let cabinetId = place.cabinetId {
            try await db.from("box_in_cabinet").insert(["box_id": .string(id), "cabinet_id": .string(cabinetId)] as Row).execute()
        } else if let parentId = place.boxId {
            try await db.from("box_in_box").insert(["box_id": .string(id), "parent_box_id": .string(parentId)] as Row).execute()
        }
    }

    /// Deletes a box. Its contents are deleted with it or stay in the household without a place.
    static func deleteBox(_ id: String, withContents: Bool) async throws {
        if withContents {
            for child in try await boxes(inBox: id) {
                try await deleteBox(child.id, withContents: true)
            }
            try await deleteItems(ids: itemIDs(table: "item_location_box", column: "box_id", value: id))
        } else {
            try await db.from("box_in_box").delete().eq("parent_box_id", value: id).execute()
            try await db.from("item_location_box").delete().eq("box_id", value: id).execute()
        }
        try await db.from("boxes").delete().eq("id", value: id).execute()
    }

    /// The boxes a box may be moved into: not itself and nothing that sits inside it.
    static func targets(for movingBoxId: String?, among all: [Box]) -> [Box] {
        guard let movingBoxId else { return all }
        var blocked: Set<String> = [movingBoxId]
        var grew = true
        while grew {
            grew = false
            for box in all {
                if let parent = box.parentBoxId, blocked.contains(parent), blocked.insert(box.id).inserted {
                    grew = true
                }
            }
        }
        return all.filter { !blocked.contains($0.id) }
    }

    // MARK: Items

    static func item(_ id: String) async throws -> Item {
        try await db.from("items").select(Item.select).eq("id", value: id).single().execute().value
    }

    /// The items lying in a box, each with the number of pieces there.
    static func items(inBox boxId: String) async throws -> [Item] {
        let rows: [PlacedItem] = try await db.from("item_locations")
            .select("quantity, items!inner(\(Item.select)), item_location_box!inner(box_id)")
            .eq("item_location_box.box_id", value: boxId).execute().value
        return rows.map(\.placed).sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    /// The items lying directly in a cabinet, each with the number of pieces there.
    static func items(inCabinet cabinetId: String) async throws -> [Item] {
        let rows: [PlacedItem] = try await db.from("item_locations")
            .select("quantity, items!inner(\(Item.select)), item_location_cabinet!inner(cabinet_id)")
            .eq("item_location_cabinet.cabinet_id", value: cabinetId).execute().value
        return rows.map(\.placed).sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    /// The items of a household that lie nowhere in particular.
    static func looseItems(household: String) async throws -> [Item] {
        let rows: [LooseItem] = try await db.from("item_locations")
            .select("quantity, items!inner(\(Item.select)), item_location_cabinet(cabinet_id), item_location_box(box_id)")
            .eq("items.household_id", value: household).execute().value
        return rows.filter(\.isLoose).map(\.placed)
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    static func createItem(
        household: String, title: String, quantity: Int, place: Place, description: String = "",
        categories: [String] = [], externalBarcode: String = ""
    ) async throws -> Item {
        let created: IDRow = try await db.from("items").insert([
            "household_id": .string(household), "title": .string(title), "description": .string(description),
            "color": .string(""), "notes": .string(""), "external_barcode": .string(externalBarcode),
            "created_by": try Backend.requireUserID(),
        ] as Row).select("id").single().execute().value
        try await addLocation(item: created.id, place: place, quantity: quantity)
        try await setCategories(categories, household: household, table: "item_categories", column: "item_id", id: created.id)
        return try await item(created.id)
    }

    static func updateItem(
        _ item: Item, title: String, description: String, categories: [String], externalBarcode: String
    ) async throws {
        try await db.from("items").update([
            "title": .string(title), "description": .string(description), "external_barcode": .string(externalBarcode),
        ] as Row).eq("id", value: item.id).execute()
        try await setCategories(categories, household: item.householdId, table: "item_categories", column: "item_id", id: item.id)
    }

    static func deleteItem(_ id: String) async throws {
        try await db.from("items").delete().eq("id", value: id).execute()
    }

    private static func deleteItems(ids: [String]) async throws {
        guard !ids.isEmpty else { return }
        try await db.from("items").delete().in("id", values: ids).execute()
    }

    static func item(household: String, externalBarcode: String) async throws -> [Item] {
        try await db.from("items").select(Item.select)
            .eq("household_id", value: household).eq("external_barcode", value: externalBarcode).execute().value
    }

    static func item(household: String, number: Int) async throws -> Item? {
        let rows: [Item] = try await db.from("items").select(Item.select)
            .eq("household_id", value: household).eq("item_number", value: number).limit(1).execute().value
        return rows.first
    }

    static func cabinet(household: String, number: String) async throws -> Cabinet? {
        let rows: [Cabinet] = try await db.from("cabinets").select(Cabinet.select)
            .eq("household_id", value: household).eq("container_number", value: number).limit(1).execute().value
        return rows.first
    }

    static func box(household: String, number: String) async throws -> Box? {
        let rows: [Box] = try await db.from("boxes").select(Box.select)
            .eq("household_id", value: household).eq("container_number", value: number).limit(1).execute().value
        return rows.first
    }

    /// The stock of each item: the sum of what lies at its places.
    static func quantities(items ids: [String]) async throws -> [String: Int] {
        guard !ids.isEmpty else { return [:] }
        let rows: [QuantityRow] = try await db.from("item_locations").select("item_id, quantity")
            .in("item_id", values: ids).execute().value
        return rows.reduce(into: [:]) { $0[$1.itemId, default: 0] += $1.quantity }
    }

    // MARK: Places of an item

    static func locations(item id: String) async throws -> [ItemLocation] {
        try await db.from("item_locations").select(ItemLocation.select)
            .eq("item_id", value: id).order("created_at").execute().value
    }

    static func addLocation(item id: String, place: Place, quantity: Int) async throws {
        let created: IDRow = try await db.from("item_locations")
            .insert(["item_id": .string(id), "quantity": .integer(quantity)] as Row)
            .select("id").single().execute().value
        if let cabinetId = place.cabinetId {
            try await db.from("item_location_cabinet")
                .insert(["location_id": .string(created.id), "cabinet_id": .string(cabinetId)] as Row).execute()
        } else if let boxId = place.boxId {
            try await db.from("item_location_box")
                .insert(["location_id": .string(created.id), "box_id": .string(boxId)] as Row).execute()
        }
    }

    static func setQuantity(location id: String, to quantity: Int) async throws {
        try await db.from("item_locations").update(["quantity": .integer(quantity)] as Row).eq("id", value: id).execute()
    }

    static func deleteLocation(_ id: String) async throws {
        try await db.from("item_locations").delete().eq("id", value: id).execute()
    }

    /// Adds pieces to the place an item was first put in.
    static func addStock(item id: String, by amount: Int) async throws {
        let all = try await locations(item: id)
        if let first = all.first {
            try await setQuantity(location: first.id, to: max(0, first.quantity + amount))
        } else if amount > 0 {
            try await addLocation(item: id, place: .loose, quantity: amount)
        }
    }

    /// Lowers the stock at a place. An emptied place is kept with a stock of zero, so the item
    /// stays where it belongs; databases that do not allow that yet (before migration 023) get
    /// the place removed. Returns false when the item has no place left.
    static func reduce(location: ItemLocation, by amount: Int) async throws -> Bool {
        let remaining = location.quantity - amount
        if remaining > 0 {
            try await setQuantity(location: location.id, to: remaining)
            return true
        }
        do {
            try await setQuantity(location: location.id, to: 0)
            return true
        } catch is PostgrestError {
            try await deleteLocation(location.id)
        }
        return try await !locations(item: location.itemId).isEmpty
    }

    /// Moves pieces of an item from one of its places to another place.
    static func move(item: Item, quantity: Int, from source: Place, to target: Place) async throws {
        let all = try await locations(item: item.id)
        let total = all.reduce(0) { $0 + $1.quantity }
        if quantity >= total {
            // Everything moves: one single place at the destination.
            try await db.from("item_locations").delete().eq("item_id", value: item.id).execute()
            try await addLocation(item: item.id, place: target, quantity: total)
            return
        }
        if let from = all.first(where: { $0.isAt(cabinetId: source.cabinetId, boxId: source.boxId) }) {
            let rest = from.quantity - quantity
            if rest > 0 {
                try await setQuantity(location: from.id, to: rest)
            } else {
                try await deleteLocation(from.id)
            }
        }
        if let to = all.first(where: { $0.isAt(cabinetId: target.cabinetId, boxId: target.boxId) }) {
            try await setQuantity(location: to.id, to: to.quantity + quantity)
        } else {
            try await addLocation(item: item.id, place: target, quantity: quantity)
        }
    }

    // MARK: Categories and tags

    static func categories(household: String) async throws -> [LabelEntry] {
        try await db.from("categories").select().eq("household_id", value: household).order("name").execute().value
    }

    /// The categories of a household; a new household gets a starter set.
    static func categoriesSeedingDefaults(household: String) async throws -> [LabelEntry] {
        let existing = try await categories(household: household)
        guard existing.isEmpty else { return existing }
        let rows: [Row] = defaultCategories.map { ["household_id": .string(household), "name": .string($0)] }
        try await db.from("categories").upsert(rows, onConflict: "household_id,name").execute()
        return try await categories(household: household)
    }

    static let defaultCategories = [
        "Auto", "Bad", "Bücher", "Büro", "Dekoration", "Dokumente", "Elektronik", "Garten", "Haushalt",
        "Kleidung", "Küche", "Medizin", "Sport", "Spielzeug", "Werkzeug",
    ]

    static func createCategory(household: String, name: String) async throws {
        try await db.from("categories").insert([
            "household_id": .string(household), "name": .string(name.trimmingCharacters(in: .whitespaces)),
        ] as Row).execute()
    }

    static func deleteCategory(_ id: String) async throws {
        try await db.rpc("delete_category_cascade_by_id", params: ["p_id": id]).execute()
    }

    static func tags(household: String) async throws -> [LabelEntry] {
        try await db.from("tags").select().eq("household_id", value: household).order("name").execute().value
    }

    static func createTag(household: String, name: String) async throws {
        try await db.from("tags").insert([
            "household_id": .string(household), "name": .string(name.trimmingCharacters(in: .whitespaces)),
        ] as Row).execute()
    }

    static func deleteTag(_ id: String) async throws {
        try await db.from("tags").delete().eq("id", value: id).execute()
    }

    private static func setCategories(
        _ names: [String], household: String, table: String, column: String, id: String
    ) async throws {
        try await db.from(table).delete().eq(column, value: id).execute()
        guard !names.isEmpty else { return }
        let found: [IDRow] = try await db.from("categories").select("id")
            .eq("household_id", value: household).in("name", values: names).execute().value
        guard !found.isEmpty else { return }
        let rows: [Row] = found.map { [column: .string(id), "category_id": .string($0.id)] }
        try await db.from(table).insert(rows).execute()
    }

    // MARK: Photos

    static let photoBucket = "item-photos"

    static func photos(item id: String) async throws -> [ItemPhoto] {
        try await db.from("item_photos").select().eq("item_id", value: id).order("created_at").execute().value
    }

    /// Signed links for photos; photos are private to their household.
    static func photoURLs(_ photos: [ItemPhoto]) async throws -> [String: URL] {
        guard !photos.isEmpty else { return [:] }
        let signed = try await db.storage.from(photoBucket)
            .createSignedURLs(paths: photos.map(\.storagePath), expiresIn: 6 * 3600, download: nil as DownloadBehavior?)
        var urls: [String: URL] = [:]
        for result in signed {
            if case .success(let path, let url) = result { urls[path] = url }
        }
        return urls
    }

    static func addPhoto(item id: String, household: String, jpeg: Data) async throws {
        let fileName = "\(UUID().uuidString.lowercased()).jpg"
        let path = "\(household)/\(id)/\(fileName)"
        try await db.storage.from(photoBucket)
            .upload(path, data: jpeg, options: FileOptions(contentType: "image/jpeg", upsert: true))
        try await db.from("item_photos").insert([
            "item_id": .string(id), "storage_path": .string(path), "file_name": .string(fileName),
        ] as Row).execute()
    }

    static func deletePhoto(_ photo: ItemPhoto) async throws {
        _ = try await db.storage.from(photoBucket).remove(paths: [photo.storagePath])
        try await db.from("item_photos").delete().eq("id", value: photo.id).execute()
    }

    // MARK: Search

    /// Searches cabinets, boxes and items by code and by title. `direct` is the one thing a typed
    /// code stands for when the search is unambiguous.
    static func search(household: String, query: String) async throws -> (hits: [SearchHit], direct: SearchHit?) {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return ([], nil) }
        var hits: [SearchHit] = []

        if let number = ShortCode.decode(text) {
            if let c = try await cabinet(household: household, number: String(number)) { hits.append(.cabinet(c)) }
            if let b = try await box(household: household, number: String(number)) { hits.append(.box(b)) }
            if let i = try await item(household: household, number: number) { hits.append(.item(i)) }
        }
        let codeHits = hits

        // The pattern is quoted, so characters that are filter syntax cannot break the request.
        let pattern = "%\(text)%"
        let cabinets: [Cabinet] = try await db.from("cabinets").select(Cabinet.select)
            .eq("household_id", value: household).ilike("title", pattern: pattern).limit(8).execute().value
        let boxes: [Box] = try await db.from("boxes").select(Box.select)
            .eq("household_id", value: household).ilike("title", pattern: pattern).limit(8).execute().value
        let items: [Item] = try await db.from("items").select(Item.select)
            .eq("household_id", value: household).ilike("title", pattern: pattern).limit(12).execute().value
        for hit in cabinets.map(SearchHit.cabinet) + boxes.map(SearchHit.box) + items.map(SearchHit.item)
        where !hits.contains(where: { $0.id == hit.id }) {
            hits.append(hit)
        }
        return (hits, codeHits.count == 1 && hits.count == 1 ? codeHits.first : nil)
    }

    // MARK: Helpers

    private static func itemIDs(table: String, column: String, value: String) async throws -> [String] {
        let rows: [LocationItem] = try await db.from(table).select("item_locations(item_id)")
            .eq(column, value: value).execute().value
        return Array(Set(rows.compactMap { $0.itemLocations?.first?.itemId }))
    }

    struct IDRow: Decodable, Sendable { let id: String }
    private struct BoxLink: Decodable, Sendable { let boxId: String }
    private struct QuantityRow: Decodable, Sendable {
        let itemId: String
        let quantity: Int
    }
    private struct LocationItem: Decodable, Sendable {
        struct Ref: Decodable, Sendable { let itemId: String }
        let itemLocations: Embedded<Ref>?
    }
    private struct PlacedItem: Decodable, Sendable {
        let quantity: Int
        let items: Item

        var placed: Item {
            var item = items
            item.placeQuantity = quantity
            return item
        }
    }
    private struct LooseItem: Decodable, Sendable {
        struct CabinetRef: Decodable, Sendable { let cabinetId: String }
        struct BoxRef: Decodable, Sendable { let boxId: String }
        let quantity: Int
        let items: Item
        let itemLocationCabinet: Embedded<CabinetRef>?
        let itemLocationBox: Embedded<BoxRef>?

        var isLoose: Bool {
            (itemLocationCabinet?.values.isEmpty ?? true) && (itemLocationBox?.values.isEmpty ?? true)
        }
        var placed: Item {
            var item = items
            item.placeQuantity = quantity
            return item
        }
    }
}
