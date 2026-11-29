import Foundation
import Supabase

/// Free properties of items: the fields a household defined and the values items carry.
enum FieldsAPI {
    private static var db: SupabaseClient { Backend.client }

    static func definitions(household: String) async throws -> [FieldDefinition] {
        try await db.from("field_definitions").select().eq("household_id", value: household).order("name").execute().value
    }

    static func createDefinition(
        household: String, name: String, kind: FieldKind, unit: String = "", role: String? = nil
    ) async throws -> FieldDefinition {
        try await db.from("field_definitions").insert([
            "household_id": .string(household), "name": .string(name.trimmingCharacters(in: .whitespaces)),
            "kind": .string(kind.rawValue), "unit": .string(unit.trimmingCharacters(in: .whitespaces)),
            "role": .optional(role),
        ] as Row).select().single().execute().value
    }

    static func values(item id: String) async throws -> [ItemFieldValue] {
        let rows: [ItemFieldValue] = try await db.from("item_field_values")
            .select("*, field_definitions(*)").eq("item_id", value: id).execute().value
        return rows.sorted { $0.field.name.localizedCaseInsensitiveCompare($1.field.name) == .orderedAscending }
    }

    static func set(item id: String, field: String, to columns: Row) async throws {
        var row = columns
        row["item_id"] = .string(id)
        row["field_id"] = .string(field)
        try await db.from("item_field_values").upsert(row, onConflict: "item_id,field_id").execute()
    }

    static func remove(item id: String, field: String) async throws {
        try await db.from("item_field_values").delete().eq("item_id", value: id).eq("field_id", value: field).execute()
    }

    /// Asks for a field on every item of the named categories.
    static func link(field id: String, household: String, toCategories names: [String]) async throws {
        guard !names.isEmpty else { return }
        let found: [InventoryAPI.IDRow] = try await db.from("categories").select("id")
            .eq("household_id", value: household).in("name", values: names).execute().value
        guard !found.isEmpty else { return }
        let rows: [Row] = found.map { ["category_id": .string($0.id), "field_id": .string(id)] }
        try await db.from("category_fields").upsert(rows, onConflict: "category_id,field_id").execute()
    }

    /// Fields the item's categories ask for.
    static func categoryFields(item id: String) async throws -> [FieldDefinition] {
        struct Link: Decodable, Sendable { let categoryId: String }
        struct Wanted: Decodable, Sendable { let fieldDefinitions: FieldDefinition }
        let links: [Link] = try await db.from("item_categories").select("category_id").eq("item_id", value: id).execute().value
        guard !links.isEmpty else { return [] }
        let wanted: [Wanted] = try await db.from("category_fields").select("field_definitions(*)")
            .in("category_id", values: links.map(\.categoryId)).execute().value
        var seen = Set<String>()
        return wanted.map(\.fieldDefinitions).filter { seen.insert($0.id).inserted }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Stores a best-before date for an item, defining the household's expiry field on first use.
    static func setBestBefore(item id: String, household: String, date: Date, fieldName: String) async throws {
        let existing = try await definitions(household: household).first(where: \.isExpiry)
        let field = if let existing { existing } else {
            try await createDefinition(household: household, name: fieldName, kind: .date, role: FieldDefinition.expiryRole)
        }
        guard let columns = FieldInput.date(date).columns else { return }
        try await set(item: id, field: field.id, to: columns)
    }

    /// Items whose expiry date lies before today plus `days`, soonest first.
    static func expiring(household: String, withinDays days: Int = 30) async throws -> [ExpiringItem] {
        struct Row: Decodable, Sendable {
            struct ItemRef: Decodable, Sendable {
                let id: String
                let title: String
            }
            let valueDate: String
            let items: ItemRef
        }
        let limit = Calendar.current.date(byAdding: .day, value: days, to: .now) ?? .now
        let rows: [Row] = try await db.from("item_field_values")
            .select("value_date, items!inner(id, title), field_definitions!inner(role, household_id)")
            .eq("field_definitions.role", value: FieldDefinition.expiryRole)
            .eq("field_definitions.household_id", value: household)
            .lte("value_date", value: Timestamps.dayText(limit))
            .order("value_date").execute().value
        return rows.compactMap { row in
            Timestamps.day(row.valueDate).map { ExpiringItem(itemId: row.items.id, title: row.items.title, date: $0) }
        }
    }
}
