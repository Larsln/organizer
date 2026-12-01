import Foundation

/// The value an item has for a property, as the device keeps it.
struct StoredValue: Codable, Equatable, Sendable {
    let itemId: String
    let fieldId: String
    var text: String?
    var number: Double?
    /// A calendar day as the server writes it, such as `2027-03-14`.
    var date: String?
    var boolean: Bool?
}

/// A property that every item of a category is asked for.
struct CategoryField: Codable, Equatable, Sendable {
    let category: String
    let fieldId: String
}

/// A photo of an item. The picture itself lies in the photo cache under the id.
struct PhotoRef: Codable, Equatable, Sendable {
    let id: String
    let itemId: String
}

/// A whole household as the server sends it in one answer.
struct HouseholdSnapshot: Decodable, Sendable {
    var household: Household
    var cabinets: [Cabinet] = []
    var boxes: [Box] = []
    var items: [Item] = []
    var locations: [ItemLocation] = []
    var removals: [ActiveRemoval] = []
    var boxRemovals: [BoxRemoval] = []
    var categories: [LabelEntry] = []
    var tags: [LabelEntry] = []
    var fields: [FieldDefinition] = []
    var values: [StoredValue] = []
    var categoryFields: [CategoryField] = []
    var photos: [ItemPhoto] = []
}

/// Everything the device knows about one household.
///
/// It starts as a copy of what the server has. The app reads from it, so lists, search and the
/// scanner work without a connection. Every change the app can make is carried out here too, by
/// the rules the server follows (`StockKeeper` and the controllers in the backend), so the copy
/// shows the change right away and stays right until the server has heard of it.
///
/// A rule that refuses a change throws `BackendError.invalid`, something that does not exist
/// `BackendError.notFound`: the same answers the server gives.
struct Inventory: Codable, Equatable, Sendable {
    var householdId: String
    /// What new items start with: leaving the lists once they are used up.
    var hideEmptyItems = false
    var cabinets: [Cabinet] = []
    var boxes: [Box] = []
    /// The stock and main place of each item are kept in step with `locations`.
    var items: [Item] = []
    /// Per item in the order its places were created; the first one is the item's main place.
    var locations: [ItemLocation] = []
    /// Pieces that are out and expected back.
    var removals: [ActiveRemoval] = []
    var boxRemovals: [BoxRemoval] = []
    var categories: [LabelEntry] = []
    var tags: [LabelEntry] = []
    var fields: [FieldDefinition] = []
    var values: [StoredValue] = []
    var categoryFields: [CategoryField] = []
    var photos: [PhotoRef] = []
    /// What happened to items, as far as the device has seen it. The server does not send this
    /// with the household; it is kept from the last time an item was looked at.
    var histories: [String: [HistoryEntry]] = [:]

    init(householdId: String) {
        self.householdId = householdId
    }

    /// The copy of what the server has. Names that follow from other things (the title of a place,
    /// the stock next to a removal) are left out and looked up when they are read.
    init(_ snapshot: HouseholdSnapshot, histories: [String: [HistoryEntry]] = [:]) {
        householdId = snapshot.household.id
        hideEmptyItems = snapshot.household.hideEmptyItems
        cabinets = snapshot.cabinets
        boxes = snapshot.boxes
        items = snapshot.items
        locations = snapshot.locations.map {
            ItemLocation(id: $0.id, itemId: $0.itemId, quantity: $0.quantity, cabinetId: $0.cabinetId, boxId: $0.boxId,
                         placeTitle: nil, placeNumber: nil)
        }
        removals = snapshot.removals.map {
            ActiveRemoval(id: $0.id, itemId: $0.itemId, householdId: $0.householdId, quantityOut: $0.quantityOut,
                          itemQuantity: nil, fromCabinetId: $0.fromCabinetId, fromBoxId: $0.fromBoxId, note: $0.note,
                          removedAt: $0.removedAt, itemTitle: nil, fromCabinetTitle: nil, fromBoxTitle: nil)
        }
        boxRemovals = snapshot.boxRemovals.map {
            BoxRemoval(id: $0.id, boxId: $0.boxId, removedAt: $0.removedAt, boxTitle: nil)
        }
        categories = snapshot.categories
        tags = snapshot.tags
        fields = snapshot.fields
        values = snapshot.values
        categoryFields = snapshot.categoryFields
        photos = snapshot.photos.map { PhotoRef(id: $0.id, itemId: $0.itemId) }
        let known = Set(items.map(\.id))
        self.histories = histories.filter { known.contains($0.key) }
    }
}

extension Inventory {
    /// The inventory without what differs between the device and the server although nothing
    /// changed: the order things are listed in, the ids of places and of boxes that are out
    /// (each side makes its own), the moment something was taken out (each side has its own
    /// clock), and the history the device collected.
    ///
    /// Two inventories with the same essence show the same on every screen. After a change went
    /// through, what the server sends back differs from the device's copy only in these; the
    /// screens then have no reason to load again.
    var essence: Inventory {
        var plain = self
        plain.cabinets.sort { $0.id < $1.id }
        plain.boxes.sort { $0.id < $1.id }
        plain.items.sort { $0.id < $1.id }
        // Within an item the order of its places means something: the first is its main place.
        let places = Dictionary(grouping: locations, by: \.itemId)
        plain.locations = places.keys.sorted().flatMap { itemId in
            (places[itemId] ?? []).map {
                ItemLocation(id: "", itemId: $0.itemId, quantity: $0.quantity, cabinetId: $0.place.cabinetId,
                             boxId: $0.boxId, placeTitle: nil, placeNumber: nil)
            }
        }
        plain.removals = removals.sorted { $0.id < $1.id }.map {
            ActiveRemoval(id: $0.id, itemId: $0.itemId, householdId: $0.householdId, quantityOut: $0.quantityOut,
                          itemQuantity: nil, fromCabinetId: $0.origin.cabinetId, fromBoxId: $0.origin.boxId,
                          note: $0.note ?? "", removedAt: .distantPast, itemTitle: nil, fromCabinetTitle: nil,
                          fromBoxTitle: nil)
        }
        plain.boxRemovals = boxRemovals.sorted { $0.boxId < $1.boxId }.map {
            BoxRemoval(id: "", boxId: $0.boxId, removedAt: .distantPast, boxTitle: nil)
        }
        plain.categories.sort { $0.id < $1.id }
        plain.tags.sort { $0.id < $1.id }
        plain.fields.sort { $0.id < $1.id }
        plain.values.sort { ($0.itemId, $0.fieldId) < ($1.itemId, $1.fieldId) }
        plain.categoryFields.sort { ($0.category, $0.fieldId) < ($1.category, $1.fieldId) }
        // Item by item, in the order the photos of each item have.
        plain.photos = plain.photos.enumerated()
            .sorted { ($0.element.itemId, $0.offset) < ($1.element.itemId, $1.offset) }
            .map(\.element)
        plain.histories = [:]
        return plain
    }
}

private extension ItemLocation {
    var place: Place { Place(cabinetId: boxId == nil ? cabinetId : nil, boxId: boxId) }
}

private extension ActiveRemoval {
    var origin: Place { Place(cabinetId: fromBoxId == nil ? fromCabinetId : nil, boxId: fromBoxId) }
}

extension Place {
    /// A thing in a box is not also directly in a cabinet: the box wins.
    var settled: Place { boxId == nil ? self : Place(boxId: boxId) }
}

private extension SearchHit {
    /// Whether the thing is an item with a tag that contains the text.
    func carries(tag text: String) -> Bool {
        guard case .item(let item) = self else { return false }
        return item.tags.contains { $0.localizedCaseInsensitiveContains(text) }
    }
}

private func inTitleOrder(_ a: String, _ b: String) -> Bool {
    a.localizedStandardCompare(b) == .orderedAscending
}

// MARK: - Reading

extension Inventory {
    func cabinet(_ id: String) throws -> Cabinet {
        guard let cabinet = cabinets.first(where: { $0.id == id }) else { throw BackendError.notFound }
        return cabinet
    }

    func box(_ id: String) throws -> Box {
        guard let box = boxes.first(where: { $0.id == id }) else { throw BackendError.notFound }
        return box
    }

    func item(_ id: String) throws -> Item {
        guard let item = items.first(where: { $0.id == id }) else { throw BackendError.notFound }
        return item
    }

    var cabinetsByTitle: [Cabinet] { cabinets.sorted { inTitleOrder($0.name, $1.name) } }
    var boxesByTitle: [Box] { boxes.sorted { inTitleOrder($0.title, $1.title) } }

    func boxes(inCabinet id: String) -> [Box] { boxesByTitle.filter { $0.cabinetId == id } }
    func boxes(inBox id: String) -> [Box] { boxesByTitle.filter { $0.parentBoxId == id } }

    func cabinet(number: Int) -> Cabinet? { cabinets.first { $0.number == number } }
    func box(number: Int) -> Box? { boxes.first { $0.number == number } }
    func item(number: Int) -> Item? { items.first { $0.itemNumber == number } }

    func items(barcode: String) -> [Item] {
        items.filter { $0.externalBarcode == barcode }.sorted { inTitleOrder($0.title, $1.title) }
    }

    /// The items lying at a place, each with the number of pieces there. Used-up items that
    /// leave the lists are not among them.
    func items(at place: Place) -> [Item] {
        let place = place.settled
        var pieces: [String: Int] = [:]
        for location in locations where location.place == place {
            pieces[location.itemId, default: 0] += location.quantity
        }
        return items
            .filter { pieces[$0.id] != nil && !$0.hasLeftTheLists }
            .map { item in
                var listed = item
                listed.placeQuantity = pieces[item.id]
                return listed
            }
            .sorted { inTitleOrder($0.title, $1.title) }
    }

    /// The used-up items that left the lists.
    var usedUpItems: [Item] {
        items.filter(\.hasLeftTheLists).sorted { inTitleOrder($0.title, $1.title) }
    }

    /// The places an item lies at, each with the name and number of its cabinet or box.
    func locations(of itemId: String) -> [ItemLocation] {
        locations.filter { $0.itemId == itemId }.map { location in
            let box = location.boxId.flatMap { id in boxes.first { $0.id == id } }
            let cabinet = location.cabinetId.flatMap { id in cabinets.first { $0.id == id } }
            return ItemLocation(
                id: location.id, itemId: location.itemId, quantity: location.quantity,
                cabinetId: location.place.cabinetId, boxId: location.boxId,
                placeTitle: box?.title ?? cabinet?.name, placeNumber: box?.number ?? cabinet?.number)
        }
    }

    /// Everything that is out, newest first, with the names a list shows next to it.
    var out: OutSnapshot {
        let itemsById = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let boxTitles = Dictionary(boxes.map { ($0.id, $0.title) }, uniquingKeysWith: { first, _ in first })
        let cabinetTitles = Dictionary(cabinets.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        return OutSnapshot(
            removals: removals.sorted { $0.removedAt > $1.removedAt }.map { removal in
                let item = itemsById[removal.itemId]
                let origin = removal.origin
                return ActiveRemoval(
                    id: removal.id, itemId: removal.itemId, householdId: removal.householdId,
                    quantityOut: removal.quantityOut, itemQuantity: item?.quantity,
                    fromCabinetId: origin.cabinetId, fromBoxId: origin.boxId, note: removal.note,
                    removedAt: removal.removedAt, itemTitle: item?.title,
                    fromCabinetTitle: origin.cabinetId.flatMap { cabinetTitles[$0] },
                    fromBoxTitle: origin.boxId.flatMap { boxTitles[$0] })
            },
            boxRemovals: boxRemovals.sorted { $0.removedAt > $1.removedAt }.map {
                BoxRemoval(id: $0.id, boxId: $0.boxId, removedAt: $0.removedAt, boxTitle: boxTitles[$0.boxId])
            })
    }

    /// The pieces of one item that are out, newest first.
    func removals(of itemId: String) -> [ActiveRemoval] {
        out.removals.filter { $0.itemId == itemId }
    }

    /// Cabinets, boxes and items whose name contains every word of the text, or whose label
    /// carries it as a code; items also by their tags. A cabinet's name starts with its room. Things found by their code come first; `direct` is the
    /// thing when the code names exactly one and nothing else matched.
    func search(_ query: String) -> (hits: [SearchHit], direct: SearchHit?) {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return ([], nil) }
        let number = ShortCode.decode(text)
        let words = text.split(whereSeparator: \.isWhitespace)

        func find(_ all: [SearchHit], limit: Int) -> [SearchHit] {
            all.filter { hit in
                words.allSatisfy { hit.title.localizedCaseInsensitiveContains($0) }
                    || hit.number == number || hit.carries(tag: text)
            }
                .sorted { a, b in
                    let (aByCode, bByCode) = (a.number == number, b.number == number)
                    return aByCode != bByCode ? aByCode : inTitleOrder(a.title, b.title)
                }
                .prefix(limit)
                .map { $0 }
        }

        let found = find(cabinets.map(SearchHit.cabinet), limit: 9)
            + find(boxes.map(SearchHit.box), limit: 9)
            + find(items.filter { !$0.hasLeftTheLists }.map(SearchHit.item), limit: 13)
        let hits = found.filter { $0.number == number } + found.filter { $0.number != number }
        return (hits, hits.count == 1 && hits[0].number == number ? hits[0] : nil)
    }

    /// The values an item has, by the name of their property.
    func fieldValues(of itemId: String) -> [ItemFieldValue] {
        values.filter { $0.itemId == itemId }
            .compactMap { value in
                fields.first { $0.id == value.fieldId }.map {
                    ItemFieldValue(field: $0, text: value.text, number: value.number,
                                   date: value.date.flatMap(Timestamps.day), boolean: value.boolean)
                }
            }
            .sorted { $0.field.name.lowercased() < $1.field.name.lowercased() }
    }

    /// The properties an item's categories ask for.
    func wantedFields(for itemId: String) throws -> [FieldDefinition] {
        let item = try item(itemId)
        let wanted = Set(categoryFields.filter { item.categories.contains($0.category) }.map(\.fieldId))
        return fieldsByName.filter { wanted.contains($0.id) }
    }

    var fieldsByName: [FieldDefinition] { fields.sorted { inTitleOrder($0.name, $1.name) } }

    /// Items with stock whose expiry date is past or within the next `days`, soonest first.
    func expiring(withinDays days: Int, today: Date = .now) -> [ExpiringItem] {
        let last = Timestamps.dayText(Calendar.current.date(byAdding: .day, value: days, to: today) ?? today)
        let expiry = Set(fields.filter(\.isExpiry).map(\.id))
        let itemsById = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return values
            .compactMap { value -> ExpiringItem? in
                guard expiry.contains(value.fieldId), let day = value.date, day <= last, let date = Timestamps.day(day),
                      let item = itemsById[value.itemId], item.quantity > 0 else { return nil }
                return ExpiringItem(itemId: item.id, title: item.title, date: date)
            }
            .sorted { $0.date < $1.date }
    }

    func photos(of itemId: String) -> [PhotoRef] {
        photos.filter { $0.itemId == itemId }
    }

    /// A box and every box that sits somewhere inside it.
    func boxAndContents(_ id: String) -> Set<String> {
        var found: Set<String> = [id]
        var grew = true
        while grew {
            grew = false
            for box in boxes {
                if let parent = box.parentBoxId, found.contains(parent), found.insert(box.id).inserted { grew = true }
            }
        }
        return found
    }

    /// Pieces of an item that are out of a place.
    private func out(item itemId: String, from place: Place) -> Int {
        removals.reduce(0) { $0 + ($1.itemId == itemId && $1.origin == place ? $1.quantityOut : 0) }
    }
}

// MARK: - Changing

extension Inventory {
    private static func newId() -> String { UUID().uuidString.lowercased() }

    /// The names among these that the household has as categories, in order.
    private func knownCategories(_ names: [String]) -> [String] {
        let known = Set(categories.map(\.name))
        return Set(names).filter(known.contains).sorted()
    }

    /// The place, if it exists.
    private func checked(_ place: Place) throws -> Place {
        let place = place.settled
        if let id = place.boxId, !boxes.contains(where: { $0.id == id }) { throw BackendError.invalid("") }
        if let id = place.cabinetId, !cabinets.contains(where: { $0.id == id }) { throw BackendError.invalid("") }
        return place
    }

    private func itemIndex(_ id: String) throws -> Int {
        guard let index = items.firstIndex(where: { $0.id == id }) else { throw BackendError.notFound }
        return index
    }

    /// Brings an item's stock and main place in step with its places.
    private mutating func settle(_ itemId: String) {
        guard let index = items.firstIndex(where: { $0.id == itemId }) else { return }
        let places = locations.filter { $0.itemId == itemId }
        items[index].quantity = places.reduce(0) { $0 + $1.quantity }
        items[index].cabinetId = places.first?.place.cabinetId
        items[index].boxId = places.first?.boxId
    }

    private mutating func record(_ entry: HistoryEntry, for itemId: String) {
        histories[itemId, default: []].insert(entry, at: 0)
    }

    // MARK: Cabinets

    @discardableResult
    mutating func createCabinet(
        id: String, number: Int, title: String, description: String, location: String, categories names: [String]
    ) -> Cabinet {
        let cabinet = Cabinet(
            id: id, householdId: householdId, number: number, title: title, description: description,
            location: location, categories: knownCategories(names))
        cabinets.append(cabinet)
        return cabinet
    }

    mutating func updateCabinet(
        _ id: String, title: String, description: String, location: String, categories names: [String]
    ) throws {
        guard let index = cabinets.firstIndex(where: { $0.id == id }) else { throw BackendError.notFound }
        cabinets[index].title = title
        cabinets[index].description = description
        cabinets[index].location = location
        cabinets[index].categories = knownCategories(names)
    }

    /// Deletes a cabinet. Its contents go with it, or stay in the household without a place.
    mutating func deleteCabinet(_ id: String, withContents: Bool) throws {
        _ = try cabinet(id)
        if withContents {
            for box in boxes where box.cabinetId == id && boxes.contains(where: { $0.id == box.id }) {
                try? deleteBox(box.id, withContents: true)
            }
            for itemId in Set(locations.filter { $0.place.cabinetId == id }.map(\.itemId)) { removeItem(itemId) }
        }
        cabinets.removeAll { $0.id == id }
        for index in boxes.indices where boxes[index].cabinetId == id { boxes[index].cabinetId = nil }
        var moved: Set<String> = []
        for index in locations.indices where locations[index].cabinetId == id {
            locations[index].cabinetId = nil
            moved.insert(locations[index].itemId)
        }
        for index in removals.indices where removals[index].fromCabinetId == id { removals[index].fromCabinetId = nil }
        moved.forEach { settle($0) }
    }

    // MARK: Boxes

    @discardableResult
    mutating func createBox(
        id: String, number: Int, title: String, description: String, categories names: [String], place: Place
    ) throws -> Box {
        let place = try checked(place)
        let box = Box(
            id: id, householdId: householdId, number: number, title: title, description: description,
            categories: knownCategories(names), cabinetId: place.cabinetId, parentBoxId: place.boxId)
        boxes.append(box)
        return box
    }

    mutating func updateBox(_ id: String, title: String, description: String, categories names: [String]) throws {
        guard let index = boxes.firstIndex(where: { $0.id == id }) else { throw BackendError.notFound }
        boxes[index].title = title
        boxes[index].description = description
        boxes[index].categories = knownCategories(names)
    }

    /// Moves a box, with everything inside, to another place. Not into itself or its contents.
    mutating func moveBox(_ id: String, to place: Place) throws {
        guard let index = boxes.firstIndex(where: { $0.id == id }) else { throw BackendError.notFound }
        let place = try checked(place)
        if let target = place.boxId, boxAndContents(id).contains(target) { throw BackendError.invalid("") }
        boxes[index].cabinetId = place.cabinetId
        boxes[index].parentBoxId = place.boxId
    }

    /// Deletes a box. Its contents go with it, or stay in the household without a place.
    mutating func deleteBox(_ id: String, withContents: Bool) throws {
        _ = try box(id)
        let gone: Set<String> = withContents ? boxAndContents(id) : [id]
        if withContents {
            for itemId in Set(locations.filter { $0.boxId.map(gone.contains) ?? false }.map(\.itemId)) {
                removeItem(itemId)
            }
        }
        boxes.removeAll { gone.contains($0.id) }
        boxRemovals.removeAll { gone.contains($0.boxId) }
        for index in boxes.indices where boxes[index].parentBoxId.map(gone.contains) ?? false {
            boxes[index].parentBoxId = nil
        }
        var moved: Set<String> = []
        for index in locations.indices where locations[index].boxId.map(gone.contains) ?? false {
            locations[index].boxId = nil
            moved.insert(locations[index].itemId)
        }
        for index in removals.indices where removals[index].fromBoxId.map(gone.contains) ?? false {
            removals[index].fromBoxId = nil
        }
        moved.forEach { settle($0) }
    }

    /// Takes the whole box out of its place.
    mutating func takeOut(box id: String, at time: Date = .now) throws {
        _ = try box(id)
        guard !boxRemovals.contains(where: { $0.boxId == id }) else { throw BackendError.invalid("") }
        boxRemovals.append(BoxRemoval(id: Self.newId(), boxId: id, removedAt: time, boxTitle: nil))
    }

    mutating func putBack(box id: String) throws {
        _ = try box(id)
        guard boxRemovals.contains(where: { $0.boxId == id }) else { throw BackendError.invalid("") }
        boxRemovals.removeAll { $0.boxId == id }
    }

    // MARK: Items

    /// Creates an item with its first pieces at a place.
    @discardableResult
    mutating func createItem(
        id: String, number: Int, title: String, quantity: Int, place: Place, description: String = "",
        categories names: [String] = [], externalBarcode: String = ""
    ) throws -> Item {
        let place = try checked(place)
        let item = Item(
            id: id, householdId: householdId, itemNumber: number, title: title, description: description,
            externalBarcode: externalBarcode, categories: knownCategories(names), tags: [], quantity: quantity,
            cabinetId: place.cabinetId, boxId: place.boxId, placeQuantity: nil, hideWhenEmpty: hideEmptyItems)
        items.append(item)
        locations.append(ItemLocation(
            id: Self.newId(), itemId: id, quantity: quantity, cabinetId: place.cabinetId, boxId: place.boxId,
            placeTitle: nil, placeNumber: nil))
        return item
    }

    mutating func updateItem(
        _ id: String, title: String, description: String, categories names: [String], tags tagNames: [String],
        externalBarcode: String, hideWhenEmpty: Bool
    ) throws {
        let index = try itemIndex(id)
        let knownTags = Set(tags.map(\.name))
        items[index].title = title
        items[index].description = description
        items[index].categories = knownCategories(names)
        items[index].tags = Set(tagNames).filter(knownTags.contains).sorted()
        items[index].externalBarcode = externalBarcode
        items[index].hideWhenEmpty = hideWhenEmpty
    }

    mutating func deleteItem(_ id: String) throws {
        _ = try item(id)
        removeItem(id)
    }

    private mutating func removeItem(_ id: String) {
        items.removeAll { $0.id == id }
        locations.removeAll { $0.itemId == id }
        removals.removeAll { $0.itemId == id }
        values.removeAll { $0.itemId == id }
        photos.removeAll { $0.itemId == id }
        histories[id] = nil
    }

    // MARK: Stock

    /// Adds pieces to the place an item was first put in; a negative amount corrects it down.
    mutating func changeStock(item id: String, by amount: Int) throws {
        _ = try item(id)
        if let first = locations.firstIndex(where: { $0.itemId == id }) {
            locations[first].quantity = max(0, locations[first].quantity + amount)
        } else {
            locations.append(ItemLocation(
                id: Self.newId(), itemId: id, quantity: max(0, amount), cabinetId: nil, boxId: nil,
                placeTitle: nil, placeNumber: nil))
        }
        settle(id)
    }

    /// Moves pieces of an item from one of its places to another place.
    mutating func move(item id: String, quantity: Int, from source: Place, to target: Place) throws {
        _ = try item(id)
        guard quantity >= 1 else { throw BackendError.invalid("") }
        let source = try checked(source)
        let target = try checked(target)
        let mine = locations.indices.filter { locations[$0].itemId == id }
        let total = mine.reduce(0) { $0 + locations[$1].quantity }

        func place(_ amount: Int) -> ItemLocation {
            ItemLocation(id: Self.newId(), itemId: id, quantity: amount, cabinetId: target.cabinetId,
                         boxId: target.boxId, placeTitle: nil, placeNumber: nil)
        }

        if quantity >= total {
            // Everything moves: one single place at the destination.
            locations.removeAll { $0.itemId == id }
            locations.append(place(total))
        } else {
            let from = mine.first { locations[$0].place == source } ?? mine.first
            let to = mine.first { locations[$0].place == target }
            var emptied: String?
            if let from {
                let rest = locations[from].quantity - quantity
                if rest > 0 { locations[from].quantity = rest } else { emptied = locations[from].id }
            }
            if let to, to != from {
                locations[to].quantity += quantity
            } else {
                locations.append(place(quantity))
            }
            if let emptied { locations.removeAll { $0.id == emptied } }
        }
        settle(id)
    }

    /// Takes pieces out of a place: for a while (the stock stays and `removal` names what is out)
    /// or, with a reason, for good (the stock at the place goes down).
    mutating func takeOut(
        item id: String, quantity: Int, from place: Place, removal: String, reason: RemovalReason? = nil,
        note: String = "", hideWhenEmpty: Bool? = nil, at time: Date = .now
    ) throws {
        let itemIndex = try itemIndex(id)
        guard quantity >= 1 else { throw BackendError.invalid("") }
        let mine = locations.indices.filter { locations[$0].itemId == id }
        let source = mine.first { locations[$0].place == place.settled } ?? mine.first
        let origin = source.map { locations[$0].place } ?? .loose
        let available = (source.map { locations[$0].quantity } ?? 0) - out(item: id, from: origin)
        guard quantity <= available else { throw BackendError.invalid("") }

        let note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if let reason {
            if let source { locations[source].quantity -= quantity }
            record(HistoryEntry(kind: .gone, at: time, quantity: quantity, reason: reason, note: note), for: id)
        } else {
            removals.append(ActiveRemoval(
                id: removal, itemId: id, householdId: householdId, quantityOut: quantity, itemQuantity: nil,
                fromCabinetId: origin.cabinetId, fromBoxId: origin.boxId, note: note, removedAt: time,
                itemTitle: nil, fromCabinetTitle: nil, fromBoxTitle: nil))
            record(HistoryEntry(kind: .takenOut, at: time, quantity: quantity, note: note), for: id)
        }
        if let hideWhenEmpty { items[itemIndex].hideWhenEmpty = hideWhenEmpty }
        settle(id)
    }

    /// Closes open removals for a number of pieces, oldest first.
    ///
    /// Without a reason the pieces are back where they were taken from, or at `target`. With a
    /// reason they did not come back: they are booked as gone and the stock at their place goes
    /// down.
    ///
    /// - Parameter removalIds: only these removals; all open ones of the item when nil.
    mutating func putBack(
        item id: String, quantity: Int, removals removalIds: [String]?, to target: Place? = nil,
        writeOff reason: RemovalReason? = nil, note: String = "", at time: Date = .now
    ) throws {
        _ = try item(id)
        guard quantity >= 1 else { throw BackendError.invalid("") }
        let target = try target.map(checked)
        let open = removals.indices
            .filter { removals[$0].itemId == id && (removalIds?.contains(removals[$0].id) ?? true) }
            .sorted { removals[$0].removedAt < removals[$1].removedAt }
        guard quantity <= open.reduce(0, { $0 + removals[$1].quantityOut }) else { throw BackendError.invalid("") }

        let note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        var remaining = quantity
        for index in open where remaining > 0 {
            let amount = min(remaining, removals[index].quantityOut)
            let origin = removals[index].origin
            removals[index].quantityOut -= amount
            if let reason {
                let mine = locations.indices.filter { locations[$0].itemId == id }
                if let place = mine.first(where: { locations[$0].place == origin }) ?? mine.first {
                    locations[place].quantity = max(0, locations[place].quantity - amount)
                }
                record(HistoryEntry(kind: .gone, at: time, quantity: amount, reason: reason, note: note), for: id)
            } else {
                if let target, target != origin {
                    try move(item: id, quantity: amount, from: origin, to: target)
                }
                record(HistoryEntry(kind: .returned, at: time, quantity: amount), for: id)
            }
            remaining -= amount
        }
        removals.removeAll { $0.itemId == id && $0.quantityOut <= 0 }
        settle(id)
    }

    // MARK: Categories and tags

    mutating func createCategory(id: String, name: String) throws {
        categories.append(try label(id: id, name: name, among: categories))
    }

    /// Deletes a category. Things that carried it simply lose it.
    mutating func deleteCategory(_ id: String) throws {
        guard let name = categories.first(where: { $0.id == id })?.name else { throw BackendError.notFound }
        categories.removeAll { $0.id == id }
        for index in cabinets.indices { cabinets[index].categories.removeAll { $0 == name } }
        for index in boxes.indices { boxes[index].categories.removeAll { $0 == name } }
        for index in items.indices { items[index].categories.removeAll { $0 == name } }
        categoryFields.removeAll { $0.category == name }
    }

    mutating func createTag(id: String, name: String) throws {
        tags.append(try label(id: id, name: name, among: tags))
    }

    mutating func deleteTag(_ id: String) throws {
        guard let name = tags.first(where: { $0.id == id })?.name else { throw BackendError.notFound }
        tags.removeAll { $0.id == id }
        for index in items.indices { items[index].tags.removeAll { $0 == name } }
    }

    /// A new name for a list; a name the list already has, in whatever case, is refused.
    private func label(id: String, name: String, among existing: [LabelEntry]) throws -> LabelEntry {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !existing.contains(where: { $0.name.lowercased() == name.lowercased() }) else {
            throw BackendError.invalid("")
        }
        return LabelEntry(id: id, householdId: householdId, name: name)
    }

    // MARK: Properties

    /// Defines a property. A name the household already uses gives that property back.
    @discardableResult
    mutating func createField(id: String, name: String, kind: FieldKind, unit: String = "", role: String? = nil) -> FieldDefinition {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let existing = fields.first(where: { $0.name.lowercased() == name.lowercased() }) { return existing }
        let field = FieldDefinition(
            id: id, householdId: householdId, name: name, kind: kind,
            unit: unit.trimmingCharacters(in: .whitespacesAndNewlines), role: role)
        fields.append(field)
        return field
    }

    /// Sets the value an item has for a property. The value has to fit the kind of the property.
    mutating func setValue(item itemId: String, field fieldId: String, to value: JSON) throws {
        _ = try item(itemId)
        guard let field = fields.first(where: { $0.id == fieldId }) else { throw BackendError.notFound }
        var stored = StoredValue(itemId: itemId, fieldId: fieldId)
        switch (field.kind, value) {
        case (.text, .string(let text)): stored.text = text
        case (.number, .double(let number)): stored.number = number
        case (.number, .integer(let number)): stored.number = Double(number)
        case (.date, .string(let day)) where Timestamps.day(day) != nil: stored.date = day
        case (.boolean, .bool(let flag)): stored.boolean = flag
        default: throw BackendError.invalid("")
        }
        values.removeAll { $0.itemId == itemId && $0.fieldId == fieldId }
        values.append(stored)
    }

    mutating func removeValue(item itemId: String, field fieldId: String) {
        values.removeAll { $0.itemId == itemId && $0.fieldId == fieldId }
    }

    /// Asks for a property on every item of the named categories.
    mutating func link(field fieldId: String, toCategories names: [String]) throws {
        guard fields.contains(where: { $0.id == fieldId }) else { throw BackendError.notFound }
        for name in knownCategories(names) where !categoryFields.contains(CategoryField(category: name, fieldId: fieldId)) {
            categoryFields.append(CategoryField(category: name, fieldId: fieldId))
        }
    }

    /// Stores a best-before date for an item. The household's expiry property is defined on first
    /// use, under the given name and id.
    mutating func setBestBefore(item itemId: String, day: String, fieldName: String, fieldId: String) throws {
        _ = try item(itemId)
        let field = fields.first(where: \.isExpiry)
            ?? fields.first { $0.name == fieldName }
            ?? createField(id: fieldId, name: fieldName, kind: .date, role: FieldDefinition.expiryRole)
        values.removeAll { $0.itemId == itemId && $0.fieldId == field.id }
        values.append(StoredValue(itemId: itemId, fieldId: field.id, date: day))
    }

    // MARK: Photos

    mutating func addPhoto(id: String, item itemId: String) throws {
        _ = try item(itemId)
        photos.append(PhotoRef(id: id, itemId: itemId))
    }

    mutating func deletePhoto(_ id: String) {
        photos.removeAll { $0.id == id }
    }

    /// Arranges the photos of an item: the named ones in the given order, then any that were
    /// not named, as they were.
    mutating func reorderPhotos(item itemId: String, ids: [String]) throws {
        _ = try item(itemId)
        let own = photos.filter { $0.itemId == itemId }
        var seen = Set<String>()
        let named = ids.filter { seen.insert($0).inserted }.compactMap { id in own.first { $0.id == id } }
        let arranged = named + own.filter { !seen.contains($0.id) }
        photos = photos.filter { $0.itemId != itemId } + arranged
    }
}
