import SwiftUI

@main
struct OrganizerApp: App {
    @State private var session = Session()

    init() {
        BrandFont.applyToNavigationTitles()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
                .tint(.accent)
                // Lets tests and screenshots show the dark look where the simulator does not
                // follow its own appearance setting.
                .preferredColorScheme(ProcessInfo.processInfo.arguments.contains("--dark") ? .dark : nil)
                .task { await session.start() }
        }
    }
}

/// Decides between signing in, choosing a household and the inventory.
struct RootView: View {
    @Environment(Session.self) private var session
    @State private var navigator = Navigator()

    var body: some View {
        switch session.phase {
        case .starting:
            ProgressView().paperScreen()
        case .signedOut:
            AuthView()
        case .signedIn:
            if !session.householdsLoaded {
                ProgressView().paperScreen()
            } else {
                NavigationStack(path: $navigator.path) {
                    Group {
                        // The inventory of the open household is the root; the list of
                        // households shows only when there is nothing to open.
                        if session.household != nil {
                            HomeView()
                        } else {
                            HouseholdListView()
                        }
                    }
                    .navigationDestination(for: Route.self) { route in
                        switch route {
                        case .cabinet(let id): CabinetView(cabinetId: id)
                        case .box(let id): BoxView(boxId: id)
                        case .item(let id): ItemView(itemId: id)
                        case .out: OutListView()
                        case .householdSettings: HouseholdSettingsView()
                        case .households: HouseholdListView()
                        case .invitations: InvitationsView()
                        case .categories: CategoriesView()
                        case .usedUp: UsedUpView()
                        }
                    }
                }
                .environment(navigator)
            }
        }
    }
}
