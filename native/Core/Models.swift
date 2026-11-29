import Foundation

// The rows of the database as the app uses them. Ids are the uuids as text.

/// A related row that the server returns as one object or as a list of them.
struct Embedded<Value: Decodable & Sendable>: Decodable, Sendable {
    let values: [Value]

    var first: Value? { values.first }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            values = []
        } else if let list = try? container.decode([Value].self) {
            values = list
        } else {
            values = [try container.decode(Value.self)]
        }
    }
}

struct NameOnly: Decodable, Sendable {
    let name: String
}

struct CategoryLink: Decodable, Sendable {
    let categories: NameOnly?
}

struct TagLink: Decodable, Sendable {
    let tags: NameOnly?
}

struct TitleAndNumber: Decodable, Sendable {
    let title: String
    let containerNumber: String
}

// MARK: - Households

struct Household: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    var name: String
    let createdBy: String
}

struct HouseholdMember: Decodable, Identifiable, Hashable, Sendable {
    let householdId: String
    let userId: String
    let role: String
    var email: String?
    var displayName: String?

    var id: String { userId }
    var isAdmin: Bool { role == "admin" || role == "owner" }
}

struct MemberContact: Decodable, Sendable {
    let userId: String
    let email: String?
    let displayName: String?
}

struct Invitation: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let householdId: String
    let invitedEmail: String
    let status: String
    let createdAt: Date
    private let households: NameOnlyBox?

    /// The name of the household, when the person may already read it.
    var householdName: String? { households?.name }

    private struct NameOnlyBox: Decodable, Hashable, Sendable {
        let name: String
    }
}

// MARK: - Places

struct Cabinet: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let householdId: String
    let containerNumber: String
    var title: String
    var description: String
    var location: String
    var categories: [String]

    var code: String { ShortCode.container(containerNumber) }
    var entityCode: EntityCode { EntityCode(kind: .cabinet, number: containerNumber) }

    private enum CodingKeys: String, CodingKey {
        case id, householdId, containerNumber, title, description, location, cabinetCategories
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        householdId = try c.decode(String.self, forKey: .householdId)
        containerNumber = try c.decode(String.self, forKey: .containerNumber)
        title = try c.decode(String.self, forKey: .title)
        description = try c.decodeIfPresent(String.self, forKey: .description) ?? ""
        location = try c.decodeIfPresent(String.self, forKey: .location) ?? ""
        categories = (try c.decodeIfPresent([CategoryLink].self, forKey: .cabinetCategories) ?? [])
            .compactMap { $0.categories?.name }.sorted()
    }

    static let select = "*, cabinet_categories(categories(name))"
}

struct Box: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let householdId: String
    let containerNumber: String
    var title: String
    var description: String
    var categories: [String]
    /// The cabinet the box stands in, or nil.
    var cabinetId: String?
    /// The box this box sits in, or nil.
    var parentBoxId: String?

    var code: String { ShortCode.container(containerNumber) }
    var entityCode: EntityCode { EntityCode(kind: .box, number: containerNumber) }
    var isLoose: Bool { cabinetId == nil && parentBoxId == nil }

    private struct CabinetRef: Decodable, Sendable { let cabinetId: String }
    private struct ParentRef: Decodable, Sendable { let parentBoxId: String }

    private enum CodingKeys: String, CodingKey {
        case id, householdId, containerNumber, title, description, boxInCabinet, boxInBox, boxCategories
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        householdId = try c.decode(String.self, forKey: .householdId)
        containerNumber = try c.decode(String.self, forKey: .containerNumber)
        title = try c.decode(String.self, forKey: .title)
        description = try c.decodeIfPresent(String.self, forKey: .description) ?? ""
        cabinetId = try c.decodeIfPresent(Embedded<CabinetRef>.self, forKey: .boxInCabinet)?.first?.cabinetId
        parentBoxId = try c.decodeIfPresent(Embedded<ParentRef>.self, forKey: .boxInBox)?.first?.parentBoxId
        categories = (try c.decodeIfPresent([CategoryLink].self, forKey: .boxCategories) ?? [])
            .compactMap { $0.categories?.name }.sorted()
    }

    static let select =
        "*, box_in_cabinet(cabinet_id), box_in_box!box_in_box_box_id_fkey(parent_box_id), box_categories(categories(name))"
}

// MARK: - Items

struct Item: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let householdId: String
    let itemNumber: Int
    var title: String
    var description: String
    var externalBarcode: String
    var categories: [String]
    var tags: [String]
    /// The stock: the sum of what lies at each of the item's places.
    var quantity: Int
    /// The item's main place: the first one it was put in.
    var cabinetId: String?
    var boxId: String?
    /// The number of pieces at the place the item is listed under; nil outside such a list.
    var placeQuantity: Int?

    var code: String { ShortCode.encode(itemNumber) }
    var entityCode: EntityCode { EntityCode(kind: .item, number: String(itemNumber)) }

    private struct CabinetRef: Decodable, Sendable { let cabinetId: String }
    private struct BoxRef: Decodable, Sendable { let boxId: String }
    private struct LocationStub: Decodable, Sendable {
        let quantity: Int
        let itemLocationCabinet: Embedded<CabinetRef>?
        let itemLocationBox: Embedded<BoxRef>?
    }

    private enum CodingKeys: String, CodingKey {
        case id, householdId, itemNumber, title, description, externalBarcode
        case itemLocations, itemCategories, itemTags
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        householdId = try c.decode(String.self, forKey: .householdId)
        itemNumber = try c.decode(Int.self, forKey: .itemNumber)
        title = try c.decode(String.self, forKey: .title)
        description = try c.decodeIfPresent(String.self, forKey: .description) ?? ""
        externalBarcode = try c.decodeIfPresent(String.self, forKey: .externalBarcode) ?? ""
        categories = (try c.decodeIfPresent([CategoryLink].self, forKey: .itemCategories) ?? [])
            .compactMap { $0.categories?.name }.sorted()
        tags = (try c.decodeIfPresent([TagLink].self, forKey: .itemTags) ?? [])
            .compactMap { $0.tags?.name }.sorted()
        let locations = try c.decodeIfPresent([LocationStub].self, forKey: .itemLocations) ?? []
        quantity = locations.reduce(0) { $0 + $1.quantity }
        cabinetId = locations.first?.itemLocationCabinet?.first?.cabinetId
        boxId = locations.first?.itemLocationBox?.first?.boxId
        placeQuantity = nil
    }

    static let select = """
        *, item_locations(id, quantity, item_location_cabinet(cabinet_id), item_location_box(box_id)), \
        item_categories(categories(name)), item_tags(tags(name))
        """
}

/// One place an item lies at, with the number of pieces there.
struct ItemLocation: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let itemId: String
    var quantity: Int
    let cabinetId: String?
    let boxId: String?
    let placeTitle: String?
    let placeNumber: String?

    var isLoose: Bool { cabinetId == nil && boxId == nil }
    var placeCode: String? { placeNumber.map(ShortCode.container) }

    func isAt(cabinetId: String?, boxId: String?) -> Bool {
        self.cabinetId == cabinetId && self.boxId == boxId
    }

    private struct InCabinet: Decodable, Sendable {
        let cabinetId: String
        let cabinets: TitleAndNumber?
    }
    private struct InBox: Decodable, Sendable {
        let boxId: String
        let boxes: TitleAndNumber?
    }

    private enum CodingKeys: String, CodingKey {
        case id, itemId, quantity, itemLocationCabinet, itemLocationBox
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        itemId = try c.decode(String.self, forKey: .itemId)
        quantity = try c.decode(Int.self, forKey: .quantity)
        let cabinet = try c.decodeIfPresent(Embedded<InCabinet>.self, forKey: .itemLocationCabinet)?.first
        let box = try c.decodeIfPresent(Embedded<InBox>.self, forKey: .itemLocationBox)?.first
        cabinetId = cabinet?.cabinetId
        boxId = box?.boxId
        placeTitle = box?.boxes?.title ?? cabinet?.cabinets?.title
        placeNumber = box?.boxes?.containerNumber ?? cabinet?.cabinets?.containerNumber
    }

    static let select = """
        *, item_location_cabinet(cabinet_id, cabinets(title, container_number)), \
        item_location_box(box_id, boxes(title, container_number))
        """
}

struct ItemPhoto: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let itemId: String
    let storagePath: String
    let fileName: String
}

struct LabelEntry: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let householdId: String
    let name: String
}

// MARK: - Taking out and putting back

/// Pieces of an item that are out right now and expected back.
struct ActiveRemoval: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let itemId: String
    let householdId: String
    let quantityOut: Int
    let fromCabinetId: String?
    let fromBoxId: String?
    let reason: String?
    let removedAt: Date
    let itemTitle: String?
    let fromCabinetTitle: String?
    let fromBoxTitle: String?

    /// The name of the place the pieces belong to.
    var originTitle: String? { fromBoxTitle ?? fromCabinetTitle }
}

/// A whole box that is out right now.
struct BoxRemoval: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let boxId: String
    let householdId: String
    let removedAt: Date
    let boxTitle: String?
}

/// Why something left the inventory for good.
///
/// Stored inside the removal's free-text `reason` as `key:note`, so new reasons can be added
/// without a schema change and older free-text reasons stay readable.
enum RemovalReason: String, CaseIterable, Sendable {
    case consumed, gifted, sold, disposed, lost

    /// The text stored for this reason with an optional note (who got it, where it went).
    func encode(note: String = "") -> String {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? rawValue : "\(rawValue):\(trimmed)"
    }

    /// Reads a stored reason. Text that does not start with a known key is a plain note.
    static func parse(_ stored: String) -> (reason: RemovalReason?, note: String) {
        let key = stored.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? stored
        guard let reason = RemovalReason(rawValue: key) else {
            return (nil, stored.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        let note = stored.dropFirst(key.count).drop { $0 == ":" }
        return (reason, note.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}

/// What happened to an item at one point in time.
struct HistoryEntry: Identifiable, Hashable, Sendable {
    enum Kind: Sendable { case takenOut, returned, gone }

    let id = UUID()
    let kind: Kind
    let at: Date
    let quantity: Int
    /// Why the pieces left, for `gone`.
    let reason: RemovalReason?
    let note: String

    struct Row: Decodable, Sendable {
        let removalType: String
        let quantityRemoved: Int
        let reason: String?
        let removedAt: Date
        let itemReturns: [Return]?

        struct Return: Decodable, Sendable {
            let quantityReturned: Int
            let returnedAt: Date
        }
    }

    /// Builds the history from removals with their returns, newest first.
    static func from(_ rows: [Row]) -> [HistoryEntry] {
        var entries: [HistoryEntry] = []
        for row in rows {
            let permanent = row.removalType == "permanent"
            let parsed = RemovalReason.parse(row.reason ?? "")
            entries.append(HistoryEntry(
                kind: permanent ? .gone : .takenOut, at: row.removedAt, quantity: row.quantityRemoved,
                reason: permanent ? parsed.reason : nil, note: parsed.note))
            for back in row.itemReturns ?? [] {
                entries.append(HistoryEntry(
                    kind: .returned, at: back.returnedAt, quantity: back.quantityReturned, reason: nil, note: ""))
            }
        }
        return entries.sorted { $0.at > $1.at }
    }
}

// MARK: - Properties

enum FieldKind: String, Decodable, CaseIterable, Sendable {
    case text, number, date, boolean
}

/// A property a household defined once, such as "Volumen" or "Haltbar bis".
struct FieldDefinition: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let householdId: String
    let name: String
    let kind: FieldKind
    let unit: String
    /// Meaning the app attaches to the field. `expiry` feeds "expires soon".
    let role: String?

    static let expiryRole = "expiry"
    var isExpiry: Bool { role == Self.expiryRole }
}

/// A value a person entered for a property.
enum FieldInput: Sendable {
    case text(String)
    case number(String)
    case date(Date)
    case boolean(Bool)

    /// The columns to store, or nil when the input is not a valid value.
    var columns: Row? {
        var row: Row = ["value_text": .null, "value_number": .null, "value_date": .null, "value_bool": .null]
        switch self {
        case .text(let text):
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            row["value_text"] = .string(trimmed)
        case .number(let text):
            let normalized = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
            guard let number = Double(normalized), number.isFinite else { return nil }
            row["value_number"] = .double(number)
        case .date(let date):
            row["value_date"] = .string(Timestamps.dayText(date))
        case .boolean(let flag):
            row["value_bool"] = .bool(flag)
        }
        return row
    }
}

/// The value one item has for one property.
struct ItemFieldValue: Decodable, Identifiable, Hashable, Sendable {
    let field: FieldDefinition
    let text: String?
    let number: Double?
    let date: Date?
    let boolean: Bool?

    var id: String { field.id }

    private enum CodingKeys: String, CodingKey {
        case fieldDefinitions, valueText, valueNumber, valueDate, valueBool
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        field = try c.decode(FieldDefinition.self, forKey: .fieldDefinitions)
        text = try c.decodeIfPresent(String.self, forKey: .valueText)
        number = try c.decodeIfPresent(Double.self, forKey: .valueNumber)
        date = try c.decodeIfPresent(String.self, forKey: .valueDate).flatMap(Timestamps.day)
        boolean = try c.decodeIfPresent(Bool.self, forKey: .valueBool)
    }

    /// The number without a needless decimal.
    var numberText: String {
        guard let number else { return "" }
        return number.formatted(.number.precision(.fractionLength(0...3)))
    }
}

/// An item whose expiry date is near or past.
struct ExpiringItem: Identifiable, Hashable, Sendable {
    let itemId: String
    let title: String
    let date: Date

    var id: String { itemId }

    /// Whole days from today until the date; negative once it has passed.
    func days(from today: Date = .now) -> Int {
        let calendar = Calendar.current
        return calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: today), to: calendar.startOfDay(for: date)).day ?? 0
    }
}

// MARK: - Search

enum SearchHit: Identifiable, Hashable, Sendable {
    case cabinet(Cabinet)
    case box(Box)
    case item(Item)

    var id: String {
        switch self {
        case .cabinet(let c): c.id
        case .box(let b): b.id
        case .item(let i): i.id
        }
    }

    var title: String {
        switch self {
        case .cabinet(let c): c.title
        case .box(let b): b.title
        case .item(let i): i.title
        }
    }

    var code: String {
        switch self {
        case .cabinet(let c): c.code
        case .box(let b): b.code
        case .item(let i): i.code
        }
    }

    var route: Route {
        switch self {
        case .cabinet(let c): .cabinet(c.id)
        case .box(let b): .box(b.id)
        case .item(let i): .item(i.id)
        }
    }
}

/// A screen that can be pushed.
enum Route: Hashable, Sendable {
    case cabinet(String)
    case box(String)
    case item(String)
    case out
    case householdSettings
    case households
    case invitations
    case categories
}
