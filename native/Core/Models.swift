import Foundation

// What the server knows, as the app uses it. Ids of things are uuids as text.

// MARK: - Households

struct Account: Codable, Hashable, Sendable {
    let id: Int
    let name: String
    let email: String
}

struct Household: Codable, Identifiable, Hashable, Sendable {
    let id: String
    var name: String
    /// What the signed-in person is in this household: owner, admin or member.
    let role: String?
    /// What new items start with: whether they leave the lists once they are used up.
    var hideEmptyItems: Bool

    var isManaged: Bool { role == "owner" || role == "admin" }
}

struct HouseholdMember: Decodable, Identifiable, Hashable, Sendable {
    let householdId: String
    let userId: Int
    let role: String
    let email: String?
    let displayName: String?

    var id: Int { userId }
    var isAdmin: Bool { role == "admin" || role == "owner" }

    private enum CodingKeys: String, CodingKey {
        case householdId, userId, role, email
        case displayName = "name"
    }
}

struct Invitation: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let householdId: String
    let householdName: String?
    let invitedEmail: String
    let status: String
    let createdAt: Date

    private enum CodingKeys: String, CodingKey {
        case id, householdId, householdName, status, createdAt
        case invitedEmail = "email"
    }
}

// MARK: - Places

struct Cabinet: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let householdId: String
    /// The number on the label; cabinets, boxes and items of a household share one counter.
    let number: Int
    var title: String
    var description: String
    var location: String
    var categories: [String]

    /// The number as a label's code carries it.
    var containerNumber: String { String(number) }
    var code: String { ShortCode.encode(number) }
    var entityCode: EntityCode { EntityCode(kind: .cabinet, number: containerNumber) }

    /// What the cabinet is called in lists and in the search: its room in front of its title,
    /// so every bedroom can have a "Kleiderschrank". A title that names the room already
    /// stands alone.
    var name: String {
        let room = location.trimmingCharacters(in: .whitespaces)
        return room.isEmpty || title.localizedCaseInsensitiveContains(room) ? title : "\(room) \(title)"
    }
}

struct Box: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let householdId: String
    let number: Int
    var title: String
    var description: String
    var categories: [String]
    /// The cabinet the box stands in, or nil.
    var cabinetId: String?
    /// The box this box sits in, or nil.
    var parentBoxId: String?

    /// The number as a label's code carries it.
    var containerNumber: String { String(number) }
    var code: String { ShortCode.encode(number) }
    var entityCode: EntityCode { EntityCode(kind: .box, number: containerNumber) }
    var isLoose: Bool { cabinetId == nil && parentBoxId == nil }
}

// MARK: - Items

struct Item: Codable, Identifiable, Hashable, Sendable {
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
    /// Whether the item leaves the lists once its last piece is gone, instead of staying as empty.
    var hideWhenEmpty: Bool

    /// Used up and no longer in the lists.
    var hasLeftTheLists: Bool { hideWhenEmpty && quantity == 0 }

    var code: String { ShortCode.encode(itemNumber) }
    var entityCode: EntityCode { EntityCode(kind: .item, number: String(itemNumber)) }

    private enum CodingKeys: String, CodingKey {
        case id, householdId, title, description, externalBarcode, categories, tags, quantity
        case cabinetId, boxId, placeQuantity, hideWhenEmpty
        case itemNumber = "number"
    }
}

/// One place an item lies at, with the number of pieces there.
struct ItemLocation: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let itemId: String
    var quantity: Int
    var cabinetId: String?
    var boxId: String?
    let placeTitle: String?
    let placeNumber: Int?

    var isLoose: Bool { cabinetId == nil && boxId == nil }
    var placeCode: String? { placeNumber.map(ShortCode.encode) }

    func isAt(cabinetId: String?, boxId: String?) -> Bool {
        self.cabinetId == cabinetId && self.boxId == boxId
    }
}

struct ItemPhoto: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let itemId: String
    /// A link that shows the photo for a few hours without signing in.
    let url: URL?
}

struct LabelEntry: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let householdId: String
    let name: String
}

// MARK: - Taking out and putting back

/// Pieces of an item that are out right now and expected back.
struct ActiveRemoval: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let itemId: String
    let householdId: String
    var quantityOut: Int
    /// The stock of the item, of which these pieces are a part.
    let itemQuantity: Int?
    var fromCabinetId: String?
    var fromBoxId: String?
    let note: String?
    let removedAt: Date
    let itemTitle: String?
    let fromCabinetTitle: String?
    let fromBoxTitle: String?

    /// The name of the place the pieces belong to.
    var originTitle: String? { fromBoxTitle ?? fromCabinetTitle }
}

/// A whole box that is out right now.
struct BoxRemoval: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let boxId: String
    let removedAt: Date
    let boxTitle: String?
}

/// Why something left the inventory for good.
enum RemovalReason: String, Codable, CaseIterable, Sendable {
    case consumed, gifted, sold, disposed, lost
}

/// What happened to an item at one point in time.
struct HistoryEntry: Codable, Identifiable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable {
        case takenOut = "taken_out"
        case returned
        case gone
    }

    let id = UUID()
    let kind: Kind
    let at: Date
    let quantity: Int
    /// Why the pieces left, for `gone`.
    let reason: RemovalReason?
    let note: String

    private enum CodingKeys: String, CodingKey {
        case kind, at, quantity, reason, note
    }

    init(kind: Kind, at: Date, quantity: Int, reason: RemovalReason? = nil, note: String = "") {
        self.kind = kind
        self.at = at
        self.quantity = quantity
        self.reason = reason
        self.note = note
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kind = try c.decode(Kind.self, forKey: .kind)
        at = try c.decode(Date.self, forKey: .at)
        quantity = try c.decode(Int.self, forKey: .quantity)
        // A reason this version does not know yet is shown without one.
        reason = (try? c.decodeIfPresent(RemovalReason.self, forKey: .reason)) ?? nil
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
    }
}

// MARK: - Properties

enum FieldKind: String, Codable, CaseIterable, Sendable {
    case text, number, date, boolean
}

/// A property a household defined once, such as "Volumen" or "Haltbar bis".
struct FieldDefinition: Codable, Identifiable, Hashable, Sendable {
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

    /// The value to store, or nil when the input is not a valid value.
    var value: JSON? {
        switch self {
        case .text(let text):
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : .string(trimmed)
        case .number(let text):
            let normalized = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
            guard let number = Double(normalized), number.isFinite else { return nil }
            return .double(number)
        case .date(let date):
            return .string(Timestamps.dayText(date))
        case .boolean(let flag):
            return .bool(flag)
        }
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
        case field, text, number, date, boolean
    }

    init(field: FieldDefinition, text: String? = nil, number: Double? = nil, date: Date? = nil, boolean: Bool? = nil) {
        self.field = field
        self.text = text
        self.number = number
        self.date = date
        self.boolean = boolean
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        field = try c.decode(FieldDefinition.self, forKey: .field)
        text = try c.decodeIfPresent(String.self, forKey: .text)
        number = try c.decodeIfPresent(Double.self, forKey: .number)
        date = try c.decodeIfPresent(String.self, forKey: .date).flatMap(Timestamps.day)
        boolean = try c.decodeIfPresent(Bool.self, forKey: .boolean)
    }

    /// The number without a needless decimal.
    var numberText: String {
        guard let number else { return "" }
        return number.formatted(.number.precision(.fractionLength(0...3)))
    }
}

/// An item whose expiry date is near or past.
struct ExpiringItem: Decodable, Identifiable, Hashable, Sendable {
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

enum SearchHit: Decodable, Identifiable, Hashable, Sendable {
    case cabinet(Cabinet)
    case box(Box)
    case item(Item)

    private enum CodingKeys: String, CodingKey {
        case kind, cabinet, box, item
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        switch try c.decode(String.self, forKey: .kind) {
        case "cabinet": self = .cabinet(try c.decode(Cabinet.self, forKey: .cabinet))
        case "box": self = .box(try c.decode(Box.self, forKey: .box))
        default: self = .item(try c.decode(Item.self, forKey: .item))
        }
    }

    var id: String {
        switch self {
        case .cabinet(let c): c.id
        case .box(let b): b.id
        case .item(let i): i.id
        }
    }

    /// The number on the thing's label.
    var number: Int {
        switch self {
        case .cabinet(let c): c.number
        case .box(let b): b.number
        case .item(let i): i.itemNumber
        }
    }

    var title: String {
        switch self {
        case .cabinet(let c): c.name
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
    case usedUp
}
