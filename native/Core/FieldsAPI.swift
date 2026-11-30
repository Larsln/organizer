import Foundation

/// Free properties of items: the fields a household defined and the values items carry.
enum FieldsAPI {
    static func definitions(household: String) async throws -> [FieldDefinition] {
        try await Backend.get("households/\(household)/fields")
    }

    /// Defines a property. A name the household already uses gives that property back.
    static func createDefinition(
        household: String, name: String, kind: FieldKind, unit: String = "", role: String? = nil
    ) async throws -> FieldDefinition {
        try await Backend.send("POST", "households/\(household)/fields", [
            "name": .string(name), "kind": .string(kind.rawValue), "unit": .string(unit), "role": .optional(role),
        ])
    }

    static func values(item id: String) async throws -> [ItemFieldValue] {
        try await fields(item: id).values
    }

    static func set(item id: String, field: String, to value: JSON) async throws {
        try await Backend.run("PUT", "items/\(id)/fields/\(field)", ["value": value])
    }

    static func remove(item id: String, field: String) async throws {
        try await Backend.run("DELETE", "items/\(id)/fields/\(field)")
    }

    /// Asks for a field on every item of the named categories.
    static func link(field id: String, toCategories names: [String]) async throws {
        guard !names.isEmpty else { return }
        try await Backend.run("POST", "fields/\(id)/categories", ["categories": .strings(names)])
    }

    /// Fields the item's categories ask for.
    static func categoryFields(item id: String) async throws -> [FieldDefinition] {
        try await fields(item: id).wanted
    }

    /// Stores a best-before date for an item; the server defines the household's expiry field on
    /// first use, under `fieldName`.
    static func setBestBefore(item id: String, date: Date, fieldName: String) async throws {
        try await Backend.run("PUT", "items/\(id)/best-before", [
            "date": .string(Timestamps.dayText(date)), "field_name": .string(fieldName),
        ])
    }

    /// Items whose expiry date lies before today plus `days`, soonest first.
    static func expiring(household: String, withinDays days: Int = 30) async throws -> [ExpiringItem] {
        try await Backend.get("households/\(household)/expiring", query: ["days": String(days)])
    }

    private static func fields(item id: String) async throws -> ItemFields {
        try await Backend.getPlain("items/\(id)/fields")
    }

    private struct ItemFields: Decodable, Sendable {
        let values: [ItemFieldValue]
        let wanted: [FieldDefinition]
    }
}
