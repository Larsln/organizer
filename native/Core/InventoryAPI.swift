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
///
/// Everything is read from the device's copy of the household (`LocalStore`), and every change
/// goes through it: to the server when it can be reached, into the queue otherwise.
enum InventoryAPI {
    private static var store: LocalStore { .shared }
    private static func newId() -> String { UUID().uuidString.lowercased() }

    /// Creates something that carries a label. Its number comes from the device's reserve, so the
    /// label can be printed before the server has heard of the thing; a number whose thing was
    /// not created goes back.
    private static func numbered<Value: Sendable>(
        household: String, _ create: @Sendable (Int) async throws -> Value
    ) async throws -> Value {
        let number = try await store.takeNumber(household: household)
        do {
            return try await create(number)
        } catch {
            await store.giveBack(number, household: household)
            throw error
        }
    }

    // MARK: Cabinets

    static func cabinets(household: String) async throws -> [Cabinet] {
        try await store.read { $0.cabinetsByTitle }
    }

    static func cabinet(_ id: String) async throws -> Cabinet {
        try await store.read { try $0.cabinet(id) }
    }

    static func createCabinet(
        household: String, title: String, description: String, location: String, categories: [String]
    ) async throws -> Cabinet {
        let id = newId()
        return try await numbered(household: household) { number in
            try await store.write(
                PendingChange("POST", "households/\(household)/cabinets", [
                    "id": .string(id), "number": .integer(number), "title": .string(title),
                    "description": .string(description), "location": .string(location),
                    "categories": .strings(categories),
                ]),
                about: .text(title)
            ) {
                $0.createCabinet(
                    id: id, number: number, title: title, description: description, location: location,
                    categories: categories)
            }
        }
    }

    static func updateCabinet(
        _ cabinet: Cabinet, title: String, description: String, location: String, categories: [String]
    ) async throws {
        try await store.write(
            PendingChange("PATCH", "cabinets/\(cabinet.id)", [
                "title": .string(title), "description": .string(description), "location": .string(location),
                "categories": .strings(categories),
            ]),
            about: .text(title)
        ) {
            try $0.updateCabinet(
                cabinet.id, title: title, description: description, location: location, categories: categories)
        }
    }

    /// Deletes a cabinet. Its contents are deleted with it or stay in the household without a place.
    static func deleteCabinet(_ id: String, withContents: Bool) async throws {
        try await store.write(
            PendingChange("DELETE", "cabinets/\(id)", query: ["with_contents": withContents ? "1" : "0"]),
            about: .cabinet(id)
        ) { try $0.deleteCabinet(id, withContents: withContents) }
    }

    // MARK: Boxes

    static func boxes(household: String) async throws -> [Box] {
        try await store.read { $0.boxesByTitle }
    }

    static func box(_ id: String) async throws -> Box {
        try await store.read { try $0.box(id) }
    }

    static func boxes(inCabinet cabinetId: String) async throws -> [Box] {
        try await store.read { $0.boxes(inCabinet: cabinetId) }
    }

    static func boxes(inBox parentId: String) async throws -> [Box] {
        try await store.read { $0.boxes(inBox: parentId) }
    }

    static func createBox(
        household: String, title: String, description: String, categories: [String], place: Place
    ) async throws -> Box {
        let id = newId()
        return try await numbered(household: household) { number in
            let body: Row = [
                "id": .string(id), "number": .integer(number), "title": .string(title),
                "description": .string(description), "categories": .strings(categories),
            ]
            var change = PendingChange("POST", "households/\(household)/boxes", body.merging(place.row) { $1 })
            if !place.isLoose { change.bodyWithoutPlace = body }
            return try await store.write(change, about: .text(title)) {
                try $0.createBox(
                    id: id, number: number, title: title, description: description, categories: categories,
                    place: place)
            }
        }
    }

    static func updateBox(_ box: Box, title: String, description: String, categories: [String]) async throws {
        try await store.write(
            PendingChange("PATCH", "boxes/\(box.id)", [
                "title": .string(title), "description": .string(description), "categories": .strings(categories),
            ]),
            about: .text(title)
        ) { try $0.updateBox(box.id, title: title, description: description, categories: categories) }
    }

    /// Moves a box, with everything inside, to another place.
    static func moveBox(_ id: String, to place: Place) async throws {
        try await store.write(PendingChange("POST", "boxes/\(id)/move", place.row), about: .box(id)) {
            try $0.moveBox(id, to: place)
        }
    }

    /// Deletes a box. Its contents are deleted with it or stay in the household without a place.
    static func deleteBox(_ id: String, withContents: Bool) async throws {
        try await store.write(
            PendingChange("DELETE", "boxes/\(id)", query: ["with_contents": withContents ? "1" : "0"]),
            about: .box(id)
        ) { try $0.deleteBox(id, withContents: withContents) }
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
        try await store.read { try $0.item(id) }
    }

    /// The items lying in a box, each with the number of pieces there.
    static func items(inBox boxId: String) async throws -> [Item] {
        try await store.read { $0.items(at: Place(boxId: boxId)) }
    }

    /// The items lying directly in a cabinet, each with the number of pieces there.
    static func items(inCabinet cabinetId: String) async throws -> [Item] {
        try await store.read { $0.items(at: Place(cabinetId: cabinetId)) }
    }

    /// The items of a household that lie nowhere in particular.
    static func looseItems(household: String) async throws -> [Item] {
        try await store.read { $0.items(at: .loose) }
    }

    static func createItem(
        household: String, title: String, quantity: Int, place: Place, description: String = "",
        categories: [String] = [], externalBarcode: String = ""
    ) async throws -> Item {
        let id = newId()
        return try await numbered(household: household) { number in
            let body: Row = [
                "id": .string(id), "number": .integer(number), "title": .string(title),
                "quantity": .integer(quantity), "description": .string(description),
                "categories": .strings(categories), "external_barcode": .string(externalBarcode),
            ]
            var change = PendingChange("POST", "households/\(household)/items", body.merging(place.row) { $1 })
            if !place.isLoose { change.bodyWithoutPlace = body }
            return try await store.write(change, about: .text(title)) {
                try $0.createItem(
                    id: id, number: number, title: title, quantity: quantity, place: place,
                    description: description, categories: categories, externalBarcode: externalBarcode)
            }
        }
    }

    static func updateItem(
        _ item: Item, title: String, description: String, categories: [String], tags: [String],
        externalBarcode: String, hideWhenEmpty: Bool
    ) async throws {
        try await store.write(
            PendingChange("PATCH", "items/\(item.id)", [
                "title": .string(title), "description": .string(description),
                "categories": .strings(categories), "tags": .strings(tags),
                "external_barcode": .string(externalBarcode), "hide_when_empty": .bool(hideWhenEmpty),
            ]),
            about: .text(title)
        ) {
            try $0.updateItem(
                item.id, title: title, description: description, categories: categories, tags: tags,
                externalBarcode: externalBarcode, hideWhenEmpty: hideWhenEmpty)
        }
    }

    /// The used-up items that left the lists.
    static func usedUpItems(household: String) async throws -> [Item] {
        try await store.read { $0.usedUpItems }
    }

    static func deleteItem(_ id: String) async throws {
        try await store.write(PendingChange("DELETE", "items/\(id)"), about: .item(id)) { try $0.deleteItem(id) }
    }

    static func item(household: String, externalBarcode: String) async throws -> [Item] {
        try await store.read { $0.items(barcode: externalBarcode) }
    }

    static func item(household: String, number: Int) async throws -> Item? {
        try await store.read { $0.item(number: number) }
    }

    /// The cabinet with a label number. A number that is no number names nothing.
    static func cabinet(household: String, number: String) async throws -> Cabinet? {
        guard let value = Int(number), value > 0 else { return nil }
        return try await store.read { $0.cabinet(number: value) }
    }

    static func box(household: String, number: String) async throws -> Box? {
        guard let value = Int(number), value > 0 else { return nil }
        return try await store.read { $0.box(number: value) }
    }

    // MARK: Places of an item

    static func locations(item id: String) async throws -> [ItemLocation] {
        try await store.read { $0.locations(of: id) }
    }

    /// Adds pieces to the place an item was first put in; a negative amount corrects it down.
    static func addStock(item id: String, by amount: Int) async throws {
        try await store.write(PendingChange("POST", "items/\(id)/stock", ["delta": .integer(amount)]), about: .item(id)) {
            try $0.changeStock(item: id, by: amount)
        }
    }

    /// Moves pieces of an item from one of its places to another place.
    static func move(item: Item, quantity: Int, from source: Place, to target: Place) async throws {
        try await store.write(
            PendingChange("POST", "items/\(item.id)/move", [
                "quantity": .integer(quantity), "from": .object(source.row), "to": .object(target.row),
            ]),
            about: .text(item.title)
        ) { try $0.move(item: item.id, quantity: quantity, from: source, to: target) }
    }

    // MARK: Categories and tags

    static func categories(household: String) async throws -> [LabelEntry] {
        try await store.read { $0.categories.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending } }
    }

    static func createCategory(household: String, name: String) async throws {
        let id = newId()
        try await store.write(
            PendingChange("POST", "households/\(household)/categories", ["id": .string(id), "name": .string(name)]).quiet
        ) { try $0.createCategory(id: id, name: name) }
    }

    static func deleteCategory(_ id: String) async throws {
        try await store.write(PendingChange("DELETE", "categories/\(id)").quiet) { try $0.deleteCategory(id) }
    }

    static func tags(household: String) async throws -> [LabelEntry] {
        try await store.read { $0.tags.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending } }
    }

    static func createTag(household: String, name: String) async throws {
        let id = newId()
        try await store.write(
            PendingChange("POST", "households/\(household)/tags", ["id": .string(id), "name": .string(name)]).quiet
        ) { try $0.createTag(id: id, name: name) }
    }

    static func deleteTag(_ id: String) async throws {
        try await store.write(PendingChange("DELETE", "tags/\(id)").quiet) { try $0.deleteTag(id) }
    }

    // MARK: Photos

    static func photos(item id: String) async throws -> [ItemPhoto] {
        try await store.photos(of: id)
    }

    /// Adds a photo. The picture is kept on the device under the id the photo gets on the server,
    /// so it shows right away and without a connection.
    static func addPhoto(item id: String, jpeg: Data) async throws {
        let photo = newId()
        PhotoCache.store(jpeg, as: photo)
        var change = PendingChange("POST", "items/\(id)/photos", ["id": .string(photo)])
        change.photo = photo
        do {
            try await store.write(change, about: .item(id)) { try $0.addPhoto(id: photo, item: id) }
        } catch {
            PhotoCache.remove(photo)
            throw error
        }
    }

    /// Puts the photos of an item into the given order; the first one stands in front.
    static func reorderPhotos(item id: String, ids: [String]) async throws {
        let change = PendingChange("PUT", "items/\(id)/photos/order", ["ids": .array(ids.map(JSON.string))]).quiet
        try await store.write(change, about: .item(id)) { try $0.reorderPhotos(item: id, ids: ids) }
    }

    static func deletePhoto(_ photo: ItemPhoto) async throws {
        // A photo that has not gone up yet is simply taken back.
        if await store.cancelUpload(of: photo.id) { return }
        try await store.write(PendingChange("DELETE", "photos/\(photo.id)"), about: .item(photo.itemId)) {
            $0.deletePhoto(photo.id)
        }
        PhotoCache.remove(photo.id)
    }

    // MARK: Search

    /// Searches cabinets, boxes and items by code and by title. `direct` is the one thing a typed
    /// code stands for when the search is unambiguous.
    static func search(household: String, query: String) async throws -> (hits: [SearchHit], direct: SearchHit?) {
        try await store.read { $0.search(query) }
    }
}
