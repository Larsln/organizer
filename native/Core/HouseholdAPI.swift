import Foundation
import Supabase

/// Households, their members and invitations.
enum HouseholdAPI {
    private static var db: SupabaseClient { Backend.client }

    static func mine() async throws -> [Household] {
        guard let user = Backend.userID else { return [] }
        let rows: [Household] = try await db.from("households").select("*, household_members!inner(user_id)")
            .eq("household_members.user_id", value: user.uuidString.lowercased()).execute().value
        return rows.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    static func create(name: String) async throws -> Household {
        try await db.from("households")
            .insert(["name": .string(name), "created_by": try Backend.requireUserID()] as Row)
            .select().single().execute().value
    }

    static func rename(_ id: String, to name: String) async throws {
        try await db.from("households").update(["name": .string(name)] as Row).eq("id", value: id).execute()
    }

    static func delete(_ id: String) async throws {
        try await db.from("households").delete().eq("id", value: id).execute()
    }

    static func leave(_ id: String) async throws {
        try await db.rpc("leave_household", params: ["p_household_id": id]).execute()
    }

    static func members(household: String) async throws -> [HouseholdMember] {
        var members: [HouseholdMember] = try await db.from("household_members").select()
            .eq("household_id", value: household).execute().value
        // Names and addresses are extra; the list works without them.
        if let contacts: [MemberContact] = try? await db
            .rpc("get_household_member_emails", params: ["p_household_id": household]).execute().value {
            let byUser = Dictionary(contacts.map { ($0.userId, $0) }, uniquingKeysWith: { first, _ in first })
            for index in members.indices {
                members[index].email = byUser[members[index].userId]?.email
                members[index].displayName = byUser[members[index].userId]?.displayName
            }
        }
        return members
    }

    static func removeMember(household: String, user: String) async throws {
        try await db.from("household_members").delete()
            .eq("household_id", value: household).eq("user_id", value: user).execute()
    }

    static func invite(household: String, email: String) async throws {
        try await db.from("household_invitations").insert([
            "household_id": .string(household), "invited_email": .string(email),
            "invited_by": try Backend.requireUserID(),
        ] as Row).execute()
    }

    static func pendingInvitations(household: String) async throws -> [Invitation] {
        try await db.from("household_invitations").select()
            .eq("household_id", value: household).eq("status", value: "pending")
            .order("created_at", ascending: false).execute().value
    }

    static func revoke(invitation id: String) async throws {
        try await db.from("household_invitations").delete().eq("id", value: id).execute()
    }

    /// Invitations addressed to the signed-in person.
    static func myInvitations() async throws -> [Invitation] {
        guard let email = Backend.client.auth.currentUser?.email else { return [] }
        return try await db.from("household_invitations").select("*, households(name)")
            .eq("invited_email", value: email).eq("status", value: "pending")
            .order("created_at", ascending: false).execute().value
    }

    static func accept(invitation id: String) async throws {
        try await db.rpc("accept_invitation", params: ["p_invitation_id": id]).execute()
    }

    static func decline(invitation id: String) async throws {
        try await db.from("household_invitations").update(["status": .string("declined")] as Row)
            .eq("id", value: id).execute()
        try await db.from("invitation_responses").insert(["invitation_id": .string(id)] as Row).execute()
    }
}
