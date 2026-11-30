import Foundation

/// Households, their members and invitations.
enum HouseholdAPI {
    static func mine() async throws -> [Household] {
        let rows: [Household] = try await Backend.get("households")
        return rows.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    static func create(name: String) async throws -> Household {
        try await Backend.send("POST", "households", ["name": .string(name)])
    }

    static func rename(_ id: String, to name: String) async throws {
        try await Backend.run("PATCH", "households/\(id)", ["name": .string(name)])
    }

    /// Sets what new items start with: leaving the lists once they are used up, or staying as empty.
    static func setHideEmptyItems(_ id: String, to hide: Bool) async throws {
        try await Backend.run("PATCH", "households/\(id)", ["hide_empty_items": .bool(hide)])
    }

    static func delete(_ id: String) async throws {
        try await Backend.run("DELETE", "households/\(id)")
    }

    static func leave(_ id: String) async throws {
        try await Backend.run("POST", "households/\(id)/leave")
    }

    static func members(household: String) async throws -> [HouseholdMember] {
        try await Backend.get("households/\(household)/members")
    }

    static func removeMember(household: String, user: Int) async throws {
        try await Backend.run("DELETE", "households/\(household)/members/\(user)")
    }

    static func invite(household: String, email: String) async throws {
        try await Backend.run("POST", "households/\(household)/invitations", ["email": .string(email)])
    }

    static func pendingInvitations(household: String) async throws -> [Invitation] {
        try await Backend.get("households/\(household)/invitations")
    }

    static func revoke(invitation id: String) async throws {
        try await Backend.run("DELETE", "invitations/\(id)")
    }

    /// Invitations addressed to the signed-in person.
    static func myInvitations() async throws -> [Invitation] {
        try await Backend.get("invitations")
    }

    static func accept(invitation id: String) async throws {
        try await Backend.run("POST", "invitations/\(id)/accept")
    }

    static func decline(invitation id: String) async throws {
        try await Backend.run("POST", "invitations/\(id)/decline")
    }
}
