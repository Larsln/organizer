import Foundation

/// Where something is put: a cabinet, a box, or no fixed place.
struct Place: Hashable, Sendable {
    var cabinetId: String?
    var boxId: String?

    static let loose = Place()

    var isLoose: Bool { cabinetId == nil && boxId == nil }

    /// The place as the server reads it.
    var row: Row { ["cabinet_id": .optional(cabinetId), "box_id": .optional(boxId)] }
}

/// Cabinets, boxes, items and where the items lie.
enum InventoryAPI {
    // MARK: Cabinets

    static func cabinets(household: String) async throws -> [Cabinet] {
        try await Backend.get("households/\(household)/cabinets")
    }

    static func cabinet(_ id: String) async throws -> Cabinet {
        try await Backend.get("cabinets/\(id)")
    }

    static func createCabinet(
        household: String, title: String, description: String, location: String, categories: [String]
    ) async throws -> Cabinet {
        try await Backend.send("POST", "households/\(household)/cabinets", [
            "title": .string(title), "description": .string(description), "location": .string(location),
            "categories": .strings(categories),
        ])
    }

    static func updateCabinet(
        _ cabinet: Cabinet, title: String, description: String, location: String, categories: [String]
    ) async throws {
        try await Backend.run("PATCH", "cabinets/\(cabinet.id)", [
            "title": .string(title), "description": .string(description), "location": .string(location),
            "categories": .strings(categories),
        ])
    }

    /// Deletes a cabinet. Its contents are deleted with it or stay in the household without a place.
    static func deleteCabinet(_ id: String, withContents: Bool) async throws {
        try await Backend.run("DELETE", "cabinets/\(id)", query: ["with_contents": withContents ? "1" : "0"])
    }

    // MARK: Boxes

    static func boxes(household: String) async throws -> [Box] {
        try await Backend.get("households/\(household)/boxes")
    }

    static func box(_ id: String) async throws -> Box {
        try await Backend.get("boxes/\(id)")
    }

    static func boxes(inCabinet cabinetId: String) async throws -> [Box] {
        try await Backend.get("cabinets/\(cabinetId)/boxes")
    }

    static func boxes(inBox parentId: String) async throws -> [Box] {
        try await Backend.get("boxes/\(parentId)/boxes")
    }

    static func createBox(
        household: String, title: String, description: String, categories: [String], place: Place
    ) async throws -> Box {
        var body: Row = place.row
        body["title"] = .string(title)
        body["description"] = .string(description)
        body["categories"] = .strings(categories)
        return try await Backend.send("POST", "households/\(household)/boxes", body)
    }

    static func updateBox(_ box: Box, title: String, description: String, categories: [String]) async throws {
        try await Backend.run("PATCH", "boxes/\(box.id)", [
            "title": .string(title), "description": .string(description), "categories": .strings(categories),
        ])
    }

    /// Moves a box, with everything inside, to another place.
    static func moveBox(_ id: String, to place: Place) async throws {
        try await Backend.run("POST", "boxes/\(id)/move", place.row)
    }

    /// Deletes a box. Its contents are deleted with it or stay in the household without a place.
    static func deleteBox(_ id: String, withContents: Bool) async throws {
        try await Backend.run("DELETE", "boxes/\(id)", query: ["with_contents": withContents ? "1" : "0"])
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
        try await Backend.get("items/\(id)")
    }

    /// The items lying in a box, each with the number of pieces there.
    static func items(inBox boxId: String) async throws -> [Item] {
        try await Backend.get("boxes/\(boxId)/items")
    }

    /// The items lying directly in a cabinet, each with the number of pieces there.
    static func items(inCabinet cabinetId: String) async throws -> [Item] {
        try await Backend.get("cabinets/\(cabinetId)/items")
    }

    /// The items of a household that lie nowhere in particular.
    static func looseItems(household: String) async throws -> [Item] {
        try await Backend.get("households/\(household)/items", query: ["loose": "1"])
    }

    static func createItem(
        household: String, title: String, quantity: Int, place: Place, description: String = "",
        categories: [String] = [], externalBarcode: String = ""
    ) async throws -> Item {
        var body: Row = place.row
        body["title"] = .string(title)
        body["quantity"] = .integer(quantity)
        body["description"] = .string(description)
        body["categories"] = .strings(categories)
        body["external_barcode"] = .string(externalBarcode)
        return try await Backend.send("POST", "households/\(household)/items", body)
    }

    static func updateItem(
        _ item: Item, title: String, description: String, categories: [String], externalBarcode: String,
        hideWhenEmpty: Bool
    ) async throws {
        try await Backend.run("PATCH", "items/\(item.id)", [
            "title": .string(title), "description": .string(description),
            "categories": .strings(categories), "external_barcode": .string(externalBarcode),
            "hide_when_empty": .bool(hideWhenEmpty),
        ])
    }

    /// The used-up items that left the lists.
    static func usedUpItems(household: String) async throws -> [Item] {
        try await Backend.get("households/\(household)/items", query: ["used_up": "1"])
    }

    static func deleteItem(_ id: String) async throws {
        try await Backend.run("DELETE", "items/\(id)")
    }

    static func item(household: String, externalBarcode: String) async throws -> [Item] {
        try await Backend.get("households/\(household)/items", query: ["barcode": externalBarcode])
    }

    static func item(household: String, number: Int) async throws -> Item? {
        let found: [Item] = try await Backend.get("households/\(household)/items", query: ["number": String(number)])
        return found.first
    }

    /// The cabinet with a label number. A number that is no number names nothing.
    static func cabinet(household: String, number: String) async throws -> Cabinet? {
        guard let value = Int(number), value > 0 else { return nil }
        let found: [Cabinet] = try await Backend.get("households/\(household)/cabinets", query: ["number": String(value)])
        return found.first
    }

    static func box(household: String, number: String) async throws -> Box? {
        guard let value = Int(number), value > 0 else { return nil }
        let found: [Box] = try await Backend.get("households/\(household)/boxes", query: ["number": String(value)])
        return found.first
    }

    // MARK: Places of an item

    static func locations(item id: String) async throws -> [ItemLocation] {
        try await Backend.get("items/\(id)/locations")
    }

    /// Adds pieces to the place an item was first put in; a negative amount corrects it down.
    static func addStock(item id: String, by amount: Int) async throws {
        try await Backend.run("POST", "items/\(id)/stock", ["delta": .integer(amount)])
    }

    /// Moves pieces of an item from one of its places to another place.
    static func move(item: Item, quantity: Int, from source: Place, to target: Place) async throws {
        try await Backend.run("POST", "items/\(item.id)/move", [
            "quantity": .integer(quantity), "from": .object(source.row), "to": .object(target.row),
        ])
    }

    // MARK: Categories and tags

    static func categories(household: String) async throws -> [LabelEntry] {
        try await Backend.get("households/\(household)/categories")
    }

    static func createCategory(household: String, name: String) async throws {
        try await Backend.run("POST", "households/\(household)/categories", ["name": .string(name)])
    }

    static func deleteCategory(_ id: String) async throws {
        try await Backend.run("DELETE", "categories/\(id)")
    }

    static func tags(household: String) async throws -> [LabelEntry] {
        try await Backend.get("households/\(household)/tags")
    }

    static func createTag(household: String, name: String) async throws {
        try await Backend.run("POST", "households/\(household)/tags", ["name": .string(name)])
    }

    static func deleteTag(_ id: String) async throws {
        try await Backend.run("DELETE", "tags/\(id)")
    }

    // MARK: Photos

    static func photos(item id: String) async throws -> [ItemPhoto] {
        try await Backend.get("items/\(id)/photos")
    }

    static func addPhoto(item id: String, jpeg: Data) async throws {
        try await Backend.upload("items/\(id)/photos", field: "photo", fileName: "photo.jpg", type: "image/jpeg", data: jpeg)
    }

    static func deletePhoto(_ photo: ItemPhoto) async throws {
        try await Backend.run("DELETE", "photos/\(photo.id)")
    }

    // MARK: Search

    /// Searches cabinets, boxes and items by code and by title. `direct` is the one thing a typed
    /// code stands for when the search is unambiguous.
    static func search(household: String, query: String) async throws -> (hits: [SearchHit], direct: SearchHit?) {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return ([], nil) }
        var parameters = ["q": text]
        if let number = ShortCode.decode(text) { parameters["number"] = String(number) }
        let result: SearchResult = try await Backend.getPlain("households/\(household)/search", query: parameters)
        return (result.hits, result.direct ? result.hits.first : nil)
    }

    private struct SearchResult: Decodable, Sendable {
        let hits: [SearchHit]
        let direct: Bool
    }
}
