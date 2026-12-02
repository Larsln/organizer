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

    /// Whether the server is in reach, and what waits for it on the device.
    private(set) var sync = LocalStore.Status()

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
            Backend.forgetServer()
            UserDefaults.standard.removeObject(forKey: Self.lastHouseholdKey)
            await LocalStore.shared.forget()
        }
        Task { await followLocalStore() }

        if Backend.token == nil {
            reset()
        } else if let known = await LocalStore.shared.remembered(server: Backend.server, user: Backend.userID),
                  !known.households.isEmpty {
            // The device knows this person and their households from last time: show the
            // inventory at once, with or without a connection, and ask the server on the side.
            account = known.account
            households = known.households
            phase = .signedIn
            await restoreHousehold()
            householdsLoaded = true
            Task { await confirmAccount() }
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

        // The server no longer accepts the token. What the device holds stays for when the same
        // person signs in again; someone else signing in removes it.
        for await _ in NotificationCenter.default.notifications(named: Backend.signedOutNotification) {
            reset()
        }
    }

    private func enter(_ account: Account) async {
        self.account = account
        Backend.userID = account.id
        UserDefaults.standard.set(account.email, forKey: Self.emailKey)
        await LocalStore.shared.signedIn(account, server: Backend.server)
        phase = .signedIn
        await loadHouseholds(restoring: true)
    }

    /// After a start from what the device remembered: is the token still good, and what are the
    /// households now?
    private func confirmAccount() async {
        guard let account: Account = try? await Backend.get("auth/user"), phase == .signedIn else { return }
        self.account = account
        await LocalStore.shared.signedIn(account, server: Backend.server)
        await loadHouseholds()
    }

    /// Takes over what the local store reports: the state of the connection, and changes to the
    /// inventory that arrived from the server.
    private func followLocalStore() async {
        sync = await LocalStore.shared.status
        for await event in LocalStore.shared.events {
            switch event {
            case .status(let status):
                sync = status
            case .inventoryChanged:
                await reloadCategories()
                touch()
            case .householdGone:
                household = nil
                await loadHouseholds(restoring: true)
            }
        }
    }

    /// Sends what waits and fetches what is new. Screens call this when the person pulls to refresh.
    func refresh() async {
        await LocalStore.shared.refresh()
    }

    /// Lets the person forget what the server refused, once they have read it.
    func clearSyncProblems() {
        Task { await LocalStore.shared.clearProblems() }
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
    @discardableResult
    func useServer(_ address: String) async throws -> ServerInfo {
        var text = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.contains("://") { text = "https://\(text)" }
        while text.hasSuffix("/") { text.removeLast() }
        guard let url = URL(string: text), url.host() != nil else { throw BackendError.unreachable }
        let info: ServerInfo = try await Backend.sendPlain("GET", "server", server: url)
        Backend.server = url
        return info
    }

    /// What the server the app talks to says about itself: how people sign in there.
    func serverInfo() async throws -> ServerInfo {
        try await Backend.getPlain("server")
    }

    /// Signs in with the ID token the identity provider of the server handed out.
    func signIn(idToken: String) async throws {
        let granted: Granted = try await Backend.sendPlain("POST", "auth/oidc", [
            "id_token": .string(idToken), "device_name": .string(deviceName),
        ])
        Backend.token = granted.token
        await enter(granted.user)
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

    /// Signs out and removes everything of this person from the device, including changes that
    /// did not reach the server yet.
    func signOut() async {
        try? await Backend.run("POST", "auth/logout")
        await LocalStore.shared.forget()
        reset()
    }

    // MARK: Households

    /// Reads the households. With `restoring`, opens the one used last, or the only one.
    func loadHouseholds(restoring: Bool = false) async {
        do {
            households = try await HouseholdAPI.mine()
            if let open = household {
                household = households.first { $0.id == open.id }
            }
            // Before the households count as loaded: the list of them must not show for the
            // moment it takes to open one.
            if restoring, household == nil { await restoreHousehold() }
        } catch {}
        householdsLoaded = true
    }

    /// Opens the household used last, or the only one.
    private func restoreHousehold() async {
        let last = UserDefaults.standard.string(forKey: Self.lastHouseholdKey)
        if let match = households.first(where: { $0.id == last }) ?? (households.count == 1 ? households.first : nil) {
            await open(match)
        }
    }

    func open(_ household: Household) async {
        // The device's copy first: screens read from it as soon as the household shows.
        await LocalStore.shared.open(household.id)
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
