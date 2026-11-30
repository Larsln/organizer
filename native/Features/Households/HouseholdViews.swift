import SwiftUI

/// The households of the signed-in person: open one, create one, answer invitations.
struct HouseholdListView: View {
    @Environment(Session.self) private var session
    @Environment(Navigator.self) private var navigator: Navigator?

    @State private var invitations: [Invitation] = []
    @State private var isCreating = false
    @State private var newName = ""
    @State private var failure: String?
    @State private var confirmSignOut = false

    var body: some View {
        List {
            if !invitations.isEmpty {
                Section {
                    NavigationLink(value: Route.invitations) {
                        Label("\(invitations.count) Einladungen warten auf dich", systemImage: "envelope")
                    }
                }
                .surfaceRows()
            }
            Section {
                if session.households.isEmpty {
                    Text("Noch kein Haushalt. Lege einen an, um loszulegen.")
                        .foregroundStyle(.inkMuted)
                }
                ForEach(session.households) { household in
                    Button {
                        Task {
                            await session.open(household)
                            navigator?.popToRoot()
                        }
                    } label: {
                        HStack {
                            Label(household.name, systemImage: "house")
                            Spacer()
                            if household.id == session.household?.id {
                                Image(systemName: "checkmark").foregroundStyle(.accent)
                            }
                        }
                    }
                    .foregroundStyle(.ink)
                    .accessibilityIdentifier("household-\(household.name)")
                }
            }
            .surfaceRows()
            Section {
                Button("Neuer Haushalt", systemImage: "plus") { isCreating = true }
                    .accessibilityIdentifier("household-create")
            }
            .surfaceRows()
            Section {
                Button("Abmelden", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                    confirmSignOut = true
                }
            } footer: {
                if let email = session.email { Text("Angemeldet als \(email)") }
            }
            .surfaceRows()
        }
        .paperBackground()
        .navigationTitle("Haushalte")
        .task {
            await session.loadHouseholds()
            invitations = (try? await HouseholdAPI.myInvitations()) ?? []
        }
        .alert("Neuer Haushalt", isPresented: $isCreating) {
            TextField("Name", text: $newName)
                .accessibilityIdentifier("household-name")
            Button("Anlegen", action: create)
            Button("Abbrechen", role: .cancel) { newName = "" }
        }
        .confirmationDialog("Wirklich abmelden?", isPresented: $confirmSignOut, titleVisibility: .visible) {
            Button("Abmelden", role: .destructive) { Task { await session.signOut() } }
        } message: {
            // Signing out removes the device's copy, and with it what the server has not seen.
            if session.sync.pending == 1 {
                Text("1 Änderung hat den Server noch nicht erreicht und geht beim Abmelden verloren.")
            } else if session.sync.pending > 1 {
                Text("\(session.sync.pending) Änderungen haben den Server noch nicht erreicht und gehen beim Abmelden verloren.")
            }
        }
        .failureAlert($failure)
    }

    private func create() {
        let name = newName.trimmingCharacters(in: .whitespaces)
        newName = ""
        guard !name.isEmpty else { return }
        Task {
            do {
                let household = try await HouseholdAPI.create(name: name)
                await session.loadHouseholds()
                await session.open(household)
                navigator?.popToRoot()
            } catch {
                failure = String(localized: "Der Haushalt konnte nicht angelegt werden.")
            }
        }
    }
}

/// Invitations into other households.
struct InvitationsView: View {
    @Environment(Session.self) private var session

    @State private var invitations: [Invitation] = []
    @State private var isLoading = true
    @State private var failure: String?

    var body: some View {
        List {
            if invitations.isEmpty, !isLoading {
                Text("Keine offenen Einladungen.").foregroundStyle(.inkMuted).surfaceRows()
            }
            ForEach(invitations) { invitation in
                VStack(alignment: .leading, spacing: 10) {
                    Text(invitation.householdName ?? String(localized: "Haushalt")).font(.headline)
                    Text(invitation.createdAt, format: .dateTime.day().month().year())
                        .font(.subheadline).foregroundStyle(.inkMuted)
                    HStack {
                        Button("Annehmen") { answer(invitation, accept: true) }
                            .buttonStyle(.borderedProminent)
                        Button("Ablehnen", role: .destructive) { answer(invitation, accept: false) }
                            .buttonStyle(.bordered)
                    }
                }
                .padding(.vertical, 4)
                .surfaceRows()
            }
        }
        .paperBackground()
        .navigationTitle("Einladungen")
        .task { await load() }
        .failureAlert($failure)
    }

    private func load() async {
        invitations = (try? await HouseholdAPI.myInvitations()) ?? []
        isLoading = false
    }

    private func answer(_ invitation: Invitation, accept: Bool) {
        Task {
            do {
                if accept {
                    try await HouseholdAPI.accept(invitation: invitation.id)
                } else {
                    try await HouseholdAPI.decline(invitation: invitation.id)
                }
                await session.loadHouseholds()
                await load()
            } catch {
                failure = accept
                    ? String(localized: "Die Einladung konnte nicht angenommen werden.")
                    : String(localized: "Die Einladung konnte nicht abgelehnt werden.")
            }
        }
    }
}

/// Name, members and invitations of the open household.
struct HouseholdSettingsView: View {
    @Environment(Session.self) private var session
    @Environment(Navigator.self) private var navigator: Navigator?

    @State private var members: [HouseholdMember] = []
    @State private var invitations: [Invitation] = []
    @State private var name = ""
    @State private var inviteEmail = ""
    @State private var isInviting = false
    @State private var failure: String?
    @State private var confirmLeave = false
    @State private var confirmDelete = false

    private var isAdmin: Bool {
        session.household?.isManaged ?? false
    }

    var body: some View {
        List {
            Section("Name") {
                HStack {
                    TextField("Name", text: $name).disabled(!isAdmin)
                    if isAdmin, name.trimmingCharacters(in: .whitespaces) != session.household?.name,
                       !name.trimmingCharacters(in: .whitespaces).isEmpty {
                        Button("Speichern", action: rename)
                    }
                }
            }
            .surfaceRows()

            Section("Mitglieder") {
                ForEach(members) { member in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(member.displayName ?? member.email ?? String(localized: "Mitglied"))
                            Text(member.isAdmin ? "Verwaltet den Haushalt" : "Mitglied")
                                .font(.caption).foregroundStyle(.inkMuted)
                        }
                        Spacer()
                        if isAdmin, member.userId != Backend.userID, member.role != "owner" {
                            Button("Entfernen", role: .destructive) { remove(member) }
                                .buttonStyle(.borderless)
                        }
                    }
                }
            }
            .surfaceRows()

            if isAdmin {
                Section("Einladungen") {
                    ForEach(invitations) { invitation in
                        HStack {
                            Text(invitation.invitedEmail)
                            Spacer()
                            Button("Zurückziehen", role: .destructive) { revoke(invitation) }
                                .buttonStyle(.borderless)
                        }
                    }
                    Button("Mitglied einladen", systemImage: "person.badge.plus") { isInviting = true }
                }
                .surfaceRows()
            }

            Section {
                NavigationLink(value: Route.categories) {
                    Label("Kategorien und Schlagworte", systemImage: "square.grid.2x2")
                }
            }
            .surfaceRows()

            Section {
                Toggle("Neue Gegenstände ausblenden, wenn sie aufgebraucht sind", isOn: Binding(
                    get: { session.household?.hideEmptyItems ?? false },
                    set: { setHideEmptyItems($0) }
                ))
                .disabled(!isAdmin)
                NavigationLink(value: Route.usedUp) {
                    Label("Aufgebraucht und ausgeblendet", systemImage: "archivebox")
                }
            } header: {
                Text("Aufgebrauchte Gegenstände")
            } footer: {
                Text("Ist das letzte Stück verbraucht, verschenkt oder sonst weg, bleibt ein Gegenstand als leer in der Liste oder verschwindet daraus. Das lässt sich für jeden Gegenstand einzeln ändern.")
            }
            .surfaceRows()

            Section {
                Button("Haushalt verlassen", role: .destructive) { confirmLeave = true }
                if isAdmin {
                    Button("Haushalt löschen", role: .destructive) { confirmDelete = true }
                }
            }
            .surfaceRows()
        }
        .paperBackground()
        .navigationTitle("Haushalt")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .alert("Mitglied einladen", isPresented: $isInviting) {
            TextField("E-Mail", text: $inviteEmail)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
            Button("Einladen", action: invite)
            Button("Abbrechen", role: .cancel) { inviteEmail = "" }
        } message: {
            Text("Die Person sieht die Einladung, sobald sie sich mit dieser Adresse anmeldet.")
        }
        .confirmationDialog("Haushalt verlassen?", isPresented: $confirmLeave, titleVisibility: .visible) {
            Button("Verlassen", role: .destructive) { leave(delete: false) }
        }
        .confirmationDialog(
            "Haushalt mit allen Schränken, Kisten und Gegenständen löschen?",
            isPresented: $confirmDelete, titleVisibility: .visible
        ) {
            Button("Endgültig löschen", role: .destructive) { leave(delete: true) }
        }
        .failureAlert($failure)
    }

    private func load() async {
        guard let household = session.household else { return }
        name = household.name
        members = (try? await HouseholdAPI.members(household: household.id)) ?? []
        invitations = (try? await HouseholdAPI.pendingInvitations(household: household.id)) ?? []
    }

    private func run(_ message: String, _ action: @escaping () async throws -> Void) {
        Task {
            do {
                try await action()
                await load()
            } catch {
                failure = message
            }
        }
    }

    private func rename() {
        guard let household = session.household else { return }
        let newName = name.trimmingCharacters(in: .whitespaces)
        run(String(localized: "Der Name konnte nicht geändert werden.")) {
            try await HouseholdAPI.rename(household.id, to: newName)
            await session.loadHouseholds()
        }
    }

    private func setHideEmptyItems(_ hide: Bool) {
        guard let household = session.household else { return }
        run(String(localized: "Die Einstellung konnte nicht gespeichert werden.")) {
            try await HouseholdAPI.setHideEmptyItems(household.id, to: hide)
            await session.loadHouseholds()
        }
    }

    private func invite() {
        guard let household = session.household else { return }
        let email = inviteEmail.trimmingCharacters(in: .whitespaces).lowercased()
        inviteEmail = ""
        guard !email.isEmpty else { return }
        run(String(localized: "Die Einladung konnte nicht gesendet werden.")) {
            try await HouseholdAPI.invite(household: household.id, email: email)
        }
    }

    private func revoke(_ invitation: Invitation) {
        run(String(localized: "Die Einladung konnte nicht zurückgezogen werden.")) {
            try await HouseholdAPI.revoke(invitation: invitation.id)
        }
    }

    private func remove(_ member: HouseholdMember) {
        guard let household = session.household else { return }
        run(String(localized: "Das Mitglied konnte nicht entfernt werden.")) {
            try await HouseholdAPI.removeMember(household: household.id, user: member.userId)
        }
    }

    private func leave(delete: Bool) {
        guard let household = session.household else { return }
        Task {
            do {
                if delete {
                    try await HouseholdAPI.delete(household.id)
                } else {
                    try await HouseholdAPI.leave(household.id)
                }
                session.closeHousehold()
                await session.loadHouseholds(restoring: true)
                navigator?.popToRoot()
            } catch {
                failure = delete
                    ? String(localized: "Der Haushalt konnte nicht gelöscht werden.")
                    : String(localized: "Du konntest den Haushalt nicht verlassen.")
            }
        }
    }
}

/// The categories and tags of the household.
struct CategoriesView: View {
    @Environment(Session.self) private var session

    @State private var tags: [LabelEntry] = []
    @State private var newCategory = ""
    @State private var newTag = ""
    @State private var failure: String?

    var body: some View {
        List {
            Section("Kategorien") {
                ForEach(session.categories) { category in
                    Text(category.name)
                        .swipeActions {
                            Button("Löschen", role: .destructive) { deleteCategory(category) }
                        }
                }
                HStack {
                    TextField("Neue Kategorie", text: $newCategory).onSubmit(addCategory)
                    Button("Hinzufügen", action: addCategory)
                        .disabled(newCategory.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .surfaceRows()
            Section("Schlagworte") {
                ForEach(tags) { tag in
                    Text(tag.name)
                        .swipeActions {
                            Button("Löschen", role: .destructive) { deleteTag(tag) }
                        }
                }
                HStack {
                    TextField("Neues Schlagwort", text: $newTag).onSubmit(addTag)
                    Button("Hinzufügen", action: addTag)
                        .disabled(newTag.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .surfaceRows()
        }
        .paperBackground()
        .navigationTitle("Kategorien")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .failureAlert($failure)
    }

    private func load() async {
        guard let household = session.household else { return }
        await session.reloadCategories()
        tags = (try? await InventoryAPI.tags(household: household.id)) ?? []
    }

    private func run(_ action: @escaping (String) async throws -> Void) {
        guard let household = session.household else { return }
        Task {
            do {
                try await action(household.id)
                await load()
            } catch {
                failure = String(localized: "Die Änderung konnte nicht gespeichert werden.")
            }
        }
    }

    private func addCategory() {
        let name = newCategory.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        newCategory = ""
        run { try await InventoryAPI.createCategory(household: $0, name: name) }
    }

    private func deleteCategory(_ category: LabelEntry) {
        run { _ in try await InventoryAPI.deleteCategory(category.id) }
    }

    private func addTag() {
        let name = newTag.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        newTag = ""
        run { try await InventoryAPI.createTag(household: $0, name: name) }
    }

    private func deleteTag(_ tag: LabelEntry) {
        run { _ in try await InventoryAPI.deleteTag(tag.id) }
    }
}

/// The used-up items that left the lists: open one to refill it, or delete it for good.
struct UsedUpView: View {
    @Environment(Session.self) private var session

    @State private var items: [Item] = []
    @State private var isLoading = true
    @State private var toDelete: Item?
    @State private var failure: String?

    var body: some View {
        List {
            if !items.isEmpty {
                Section {
                    ForEach(items) { item in
                        NavigationLink(value: Route.item(item.id)) {
                            EntityRow(symbol: Symbol.item, title: item.title,
                                      subtitle: String(localized: "aufgebraucht"), code: item.code)
                        }
                        .accessibilityIdentifier("used-up-\(item.title)")
                        .swipeActions {
                            Button("Löschen", systemImage: "trash", role: .destructive) { toDelete = item }
                        }
                    }
                } footer: {
                    Text("Auffüllen holt einen Gegenstand in die Listen zurück. Löschen entfernt ihn mit seinem Verlauf.")
                }
                .surfaceRows()
            }
        }
        .listStyle(.insetGrouped)
        .paperBackground()
        .overlay {
            if isLoading, items.isEmpty {
                ProgressView()
            } else if items.isEmpty {
                ContentUnavailableView(
                    "Nichts ausgeblendet", systemImage: "archivebox",
                    description: Text("Hier stehen Gegenstände, die aufgebraucht sind und die Listen verlassen haben."))
                    .allowsHitTesting(false)
            }
        }
        .navigationTitle("Aufgebraucht")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: session.revision) { await load() }
        .confirmationDialog(
            "Gegenstand löschen?", isPresented: Binding(get: { toDelete != nil }, set: { if !$0 { toDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("Löschen", role: .destructive) {
                guard let item = toDelete else { return }
                Task {
                    do {
                        try await InventoryAPI.deleteItem(item.id)
                        session.touch()
                    } catch {
                        failure = String(localized: "Der Gegenstand konnte nicht gelöscht werden.")
                    }
                }
            }
        } message: {
            Text("Der Gegenstand verschwindet mit seinem Verlauf und seinen Fotos.")
        }
        .failureAlert($failure)
    }

    private func load() async {
        guard let household = session.household else { return }
        items = (try? await InventoryAPI.usedUpItems(household: household.id)) ?? items
        isLoading = false
    }
}
