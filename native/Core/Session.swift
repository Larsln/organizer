import Foundation
import Observation
import Supabase

/// Who is signed in and which household is open.
@MainActor
@Observable
final class Session {
    enum Phase { case starting, signedOut, signedIn }

    private(set) var phase: Phase = .starting
    private(set) var households: [Household] = []
    private(set) var household: Household?
    private(set) var categories: [LabelEntry] = []
    /// False until the households of the signed-in person have been read once.
    private(set) var householdsLoaded = false

    /// Goes up whenever something in the inventory changed; screens reload when it does.
    private(set) var revision = 0

    private static let lastHouseholdKey = "last_household_id"

    var email: String? { Backend.client.auth.currentUser?.email }

    /// Screens call this after they changed something, so the others reload.
    func touch() { revision += 1 }

    /// Follows the sign-in state for the lifetime of the app.
    func start() async {
        // UI tests start from a signed-out app, whatever the last run left behind.
        if ProcessInfo.processInfo.arguments.contains("--reset-session") {
            try? await Backend.client.auth.signOut(scope: .local)
            UserDefaults.standard.removeObject(forKey: Self.lastHouseholdKey)
        }
        for await (event, session) in Backend.client.auth.authStateChanges {
            switch event {
            case .initialSession, .signedIn, .tokenRefreshed, .userUpdated:
                if session != nil {
                    let wasSignedIn = phase == .signedIn
                    phase = .signedIn
                    if !wasSignedIn { await loadHouseholds(restoring: true) }
                } else {
                    reset()
                }
            case .signedOut, .userDeleted:
                reset()
            default:
                break
            }
        }
    }

    private func reset() {
        phase = .signedOut
        households = []
        household = nil
        categories = []
        householdsLoaded = false
    }

    // MARK: Account

    func signIn(email: String, password: String) async throws {
        try await Backend.client.auth.signIn(email: email, password: password)
    }

    func signUp(email: String, password: String) async throws {
        try await Backend.client.auth.signUp(email: email, password: password)
    }

    func sendPasswordReset(to email: String) async throws {
        try await Backend.client.auth.resetPasswordForEmail(email)
    }

    func signOut() async {
        try? await Backend.client.auth.signOut(scope: .local)
        reset()
    }

    // MARK: Households

    /// Reads the households. With `restoring`, opens the one used last, or the only one.
    func loadHouseholds(restoring: Bool = false) async {
        do {
            households = try await HouseholdAPI.mine()
            householdsLoaded = true
            if let open = household {
                household = households.first { $0.id == open.id }
            }
            if restoring, household == nil {
                let last = UserDefaults.standard.string(forKey: Self.lastHouseholdKey)
                if let match = households.first(where: { $0.id == last }) ?? (households.count == 1 ? households.first : nil) {
                    await open(match)
                }
            }
        } catch {
            householdsLoaded = true
        }
    }

    func open(_ household: Household) async {
        self.household = household
        UserDefaults.standard.set(household.id, forKey: Self.lastHouseholdKey)
        categories = (try? await InventoryAPI.categoriesSeedingDefaults(household: household.id)) ?? []
        touch()
    }

    /// Leaves the open household, e.g. to switch to another.
    func closeHousehold() {
        household = nil
    }

    func reloadCategories() async {
        guard let household else { return }
        categories = (try? await InventoryAPI.categories(household: household.id)) ?? categories
    }
}
