import Foundation

/// Free properties of items: the fields a household defined and the values items carry.
enum FieldsAPI {
    private static var store: LocalStore { .shared }

    static func definitions(household: String) async throws -> [FieldDefinition] {
        try await store.read { $0.fieldsByName }
    }

    /// Defines a property. A name the household already uses gives that property back.
    static func createDefinition(
        household: String, name: String, kind: FieldKind, unit: String = "", role: String? = nil
    ) async throws -> FieldDefinition {
        let id = UUID().uuidString.lowercased()
        return try await store.write(
            PendingChange("POST", "households/\(household)/fields", [
                "id": .string(id), "name": .string(name), "kind": .string(kind.rawValue), "unit": .string(unit),
                "role": .optional(role),
            ]).quiet
        ) { $0.createField(id: id, name: name, kind: kind, unit: unit, role: role) }
    }

    static func values(item id: String) async throws -> [ItemFieldValue] {
        try await store.read { $0.fieldValues(of: id) }
    }

    static func set(item id: String, field: String, to value: JSON) async throws {
        try await store.write(PendingChange("PUT", "items/\(id)/fields/\(field)", ["value": value]), about: .item(id)) {
            try $0.setValue(item: id, field: field, to: value)
        }
    }

    static func remove(item id: String, field: String) async throws {
        try await store.write(PendingChange("DELETE", "items/\(id)/fields/\(field)"), about: .item(id)) {
            $0.removeValue(item: id, field: field)
        }
    }

    /// Asks for a field on every item of the named categories.
    static func link(field id: String, toCategories names: [String]) async throws {
        guard !names.isEmpty else { return }
        try await store.write(
            PendingChange("POST", "fields/\(id)/categories", ["categories": .strings(names)]).quiet
        ) { try $0.link(field: id, toCategories: names) }
    }

    /// Fields the item's categories ask for.
    static func categoryFields(item id: String) async throws -> [FieldDefinition] {
        try await store.read { try $0.wantedFields(for: id) }
    }

    /// Stores a best-before date for an item; the household's expiry field is defined on first
    /// use, under `fieldName`.
    static func setBestBefore(item id: String, date: Date, fieldName: String) async throws {
        let day = Timestamps.dayText(date)
        let field = UUID().uuidString.lowercased()
        try await store.write(
            PendingChange("PUT", "items/\(id)/best-before", [
                "date": .string(day), "field_name": .string(fieldName), "field_id": .string(field),
            ]),
            about: .item(id)
        ) { try $0.setBestBefore(item: id, day: day, fieldName: fieldName, fieldId: field) }
    }

    /// Items whose expiry date lies before today plus `days`, soonest first.
    static func expiring(household: String, withinDays days: Int = 30) async throws -> [ExpiringItem] {
        try await store.read { $0.expiring(withinDays: days) }
    }
}
