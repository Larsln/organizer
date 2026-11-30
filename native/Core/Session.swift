import Foundation
import Observation

/// Who is signed in and which household is open.
@MainActor
@Observable
final class Session {
    enum Phase { case starting, signedOut, signedIn }

    private(set) var phase: Phase = .starting
    private(set) var account: Account?
    private(set) var households: [Household] = []
    private(set) var household: Household?
    private(set) var categories: [LabelEntry] = []
    /// False until the households of the signed-in person have been read once.
    private(set) var householdsLoaded = false

    /// Goes up whenever something in the inventory changed; screens reload when it does.
    private(set) var revision = 0

    private static let lastHouseholdKey = "last_household_id"
    private static let emailKey = "account_email"

    /// The address of the signed-in person; remembered so it shows before the server answered.
    var email: String? { account?.email ?? UserDefaults.standard.string(forKey: Self.emailKey) }

    /// Screens call this after they changed something, so the others reload.
    func touch() { revision += 1 }

    /// Finds out whether the device is still signed in, then follows the sign-in state for the
    /// lifetime of the app.
    func start() async {
        // UI tests start from a signed-out app, whatever the last run left behind.
        if ProcessInfo.processInfo.arguments.contains("--reset-session") {
            Backend.token = nil
            Backend.server = Backend.defaultServer
            UserDefaults.standard.removeObject(forKey: Self.lastHouseholdKey)
        }

        if Backend.token == nil {
            reset()
        } else {
            do {
                let account: Account = try await Backend.get("auth/user")
                await enter(account)
            } catch BackendError.notSignedIn {
                reset()
            } catch {
                // The server cannot be reached right now; the token may still be good.
                phase = .signedIn
                await loadHouseholds(restoring: true)
            }
        }

        for await _ in NotificationCenter.default.notifications(named: Backend.signedOutNotification) {
            reset()
        }
    }

    private func enter(_ account: Account) async {
        self.account = account
        Backend.userID = account.id
        UserDefaults.standard.set(account.email, forKey: Self.emailKey)
        phase = .signedIn
        await loadHouseholds(restoring: true)
    }

    private func reset() {
        Backend.token = nil
        Backend.userID = nil
        phase = .signedOut
        account = nil
        households = []
        household = nil
        categories = []
        householdsLoaded = false
    }

    // MARK: Account

    private struct Granted: Decodable, Sendable {
        let token: String
        let user: Account
    }

    /// The name the server lists this device under.
    private var deviceName: String {
        #if targetEnvironment(simulator)
        "iOS Simulator"
        #else
        "iPhone"
        #endif
    }

    /// Checks that an Organizer server answers at the address and remembers it.
    func useServer(_ address: String) async throws {
        var text = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.contains("://") { text = "https://\(text)" }
        while text.hasSuffix("/") { text.removeLast() }
        guard let url = URL(string: text), url.host() != nil else { throw BackendError.unreachable }
        struct Server: Decodable, Sendable { let name: String }
        let _: Server = try await Backend.sendPlain("GET", "server", server: url)
        Backend.server = url
    }

    func signIn(email: String, password: String) async throws {
        let granted: Granted = try await Backend.sendPlain("POST", "auth/login", [
            "email": .string(email), "password": .string(password), "device_name": .string(deviceName),
        ])
        Backend.token = granted.token
        await enter(granted.user)
    }

    func signUp(email: String, password: String) async throws {
        let granted: Granted = try await Backend.sendPlain("POST", "auth/register", [
            "email": .string(email), "password": .string(password), "device_name": .string(deviceName),
        ])
        Backend.token = granted.token
        await enter(granted.user)
    }

    func sendPasswordReset(to email: String) async throws {
        try await Backend.run("POST", "auth/forgot-password", ["email": .string(email)])
    }

    func signOut() async {
        try? await Backend.run("POST", "auth/logout")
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
        categories = (try? await InventoryAPI.categories(household: household.id)) ?? []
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
