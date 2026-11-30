import SwiftUI

/// The start screen and the place "back" always ends.
///
/// One list instead of tabs: what is out, what expires soon, the cabinets, then whatever has no
/// fixed place. The three things people do all the time sit in the bar under the thumb: add,
/// search, scan. Searching happens in place: the field stays in the bar and the hits take over
/// the list above it. What is rarely needed sits behind the household button at the top.
struct HomeView: View {
    @Environment(Session.self) private var session
    @Environment(Navigator.self) private var navigator

    @State private var cabinets: [Cabinet] = []
    @State private var looseBoxes: [Box] = []
    @State private var looseItems: [Item] = []
    @State private var snapshot = OutSnapshot.empty
    @State private var expiring: [ExpiringItem] = []
    @State private var invitations = 0
    @State private var isLoading = true
    @State private var loadFailed = false

    @State private var query = ""
    @State private var hits: [SearchHit] = []
    @State private var isSearching = false
    @State private var isSearchPresented = false

    @State private var isScanning = false
    @State private var isQuickAdding = false
    @State private var form: PlaceForm.Mode?
    @State private var stockSheet: StockSheet?
    @State private var showsSyncProblems = false

    private var searchActive: Bool { isSearchPresented || !query.isEmpty }
    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespaces) }
    private var isEmpty: Bool { cabinets.isEmpty && looseBoxes.isEmpty && looseItems.isEmpty }

    private var outTitles: [String] {
        var titles: [String] = []
        for title in snapshot.removals.compactMap(\.itemTitle) + snapshot.boxes.values.compactMap(\.boxTitle)
        where !titles.contains(title) {
            titles.append(title)
        }
        return titles
    }

    var body: some View {
        // One list for both states: the search field belongs to it, so it keeps its focus when
        // the rows above switch to the hits.
        List {
            if searchActive {
                searchRows
            } else {
                overviewRows
            }
        }
        .listStyle(.insetGrouped)
        .paperBackground()
        .overlay { placeholder }
        .scrollDismissesKeyboard(.interactively)
        .refreshable {
            await session.refresh()
            await load()
        }
        // The name still is the title of the screen, for the way back and for VoiceOver; what
        // shows is the button with the name at the leading edge of the bar.
        .navigationTitle(session.household?.name ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, isPresented: $isSearchPresented, prompt: "Suchen")
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .onSubmit(of: .search, submitSearch)
        .toolbar { bars }
        .task(id: session.revision) { await load() }
        .task(id: query) { await search() }
        .stockSheets($stockSheet, session: session) { Task { await load() } }
        .sheet(isPresented: $isScanning) {
            ScanSheet(title: String(localized: "Scannen")) { text in
                guard let household = session.household,
                      let route = await CodeResolver.route(for: text, household: household.id) else { return false }
                navigator.open(route)
                return true
            }
        }
        .sheet(isPresented: $isQuickAdding) {
            QuickAddSheet { Task { await load() } }
        }
        .sheet(item: $form) { PlaceForm(mode: $0) { Task { await load() } } }
        .alert("Nicht übernommen", isPresented: $showsSyncProblems) {
            Button("OK", role: .cancel) { session.clearSyncProblems() }
        } message: {
            Text(session.sync.problems.joined(separator: "\n"))
        }
    }

    // MARK: Overview

    @ViewBuilder private var overviewRows: some View {
        if SyncNotice.isNeeded(session.sync) || !session.sync.problems.isEmpty {
            Section {
                if SyncNotice.isNeeded(session.sync) {
                    SyncNotice(status: session.sync)
                }
                if !session.sync.problems.isEmpty {
                    // What was changed offline and did not fit what the server had by then.
                    Button { showsSyncProblems = true } label: {
                        notice(symbol: "exclamationmark.triangle", color: .danger,
                               title: session.sync.problems.count == 1
                                   ? String(localized: "1 Änderung wurde nicht übernommen")
                                   : String(localized: "\(session.sync.problems.count) Änderungen wurden nicht übernommen"),
                               subtitle: String(localized: "Tippen, um zu sehen, welche"))
                    }
                    .accessibilityIdentifier("sync-problems")
                }
            }
            .surfaceRows()
        }

        if invitations > 0 || !outTitles.isEmpty {
            Section {
                if invitations > 0 {
                    NavigationLink(value: Route.invitations) {
                        notice(symbol: "envelope", color: .accent,
                               title: invitations == 1
                                   ? String(localized: "1 Einladung wartet auf dich")
                                   : String(localized: "\(invitations) Einladungen warten auf dich"),
                               subtitle: nil)
                    }
                }
                if !outTitles.isEmpty {
                    NavigationLink(value: Route.out) {
                        notice(symbol: Symbol.out, color: .out,
                               title: String(localized: "\(outTitles.count) unterwegs"),
                               subtitle: outTitles.count > 2
                                   ? String(localized: "\(outTitles.prefix(2).joined(separator: ", ")) und \(outTitles.count - 2) weitere")
                                   : outTitles.joined(separator: ", "))
                    }
                    .accessibilityIdentifier("home-out")
                }
            }
            .surfaceRows()
        }

        if !expiring.isEmpty {
            Section {
                ForEach(expiring.prefix(5)) { entry in
                    NavigationLink(value: Route.item(entry.itemId)) {
                        LabeledContent {
                            Text(Self.expiryText(entry.days()))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(entry.days() <= 7 ? Color.out : Color.inkMuted)
                        } label: {
                            Text(entry.title).foregroundStyle(.ink).lineLimit(1)
                        }
                    }
                }
            } header: {
                SectionTitle("Läuft bald ab")
            }
            .surfaceRows()
        }

        if !cabinets.isEmpty {
            Section {
                ForEach(cabinets) { cabinet in
                    NavigationLink(value: Route.cabinet(cabinet.id)) {
                        EntityRow(symbol: Symbol.cabinet, title: cabinet.name, subtitle: nil, code: cabinet.code)
                    }
                    .accessibilityIdentifier("cabinet-row-\(cabinet.title)")
                }
            } header: {
                SectionTitle("Schränke")
            }
            .surfaceRows()
        }
        if !looseBoxes.isEmpty {
            Section {
                ForEach(looseBoxes) { box in
                    NavigationLink(value: Route.box(box.id)) { BoxRow(box: box, snapshot: snapshot) }
                        .boxActions(box) { stockSheet = $0 }
                }
            } header: {
                SectionTitle("Kisten ohne festen Ort")
            }
            .surfaceRows()
        }
        if !looseItems.isEmpty {
            Section {
                ForEach(looseItems) { item in
                    NavigationLink(value: Route.item(item.id)) {
                        ItemRow(item: item, place: .loose, snapshot: snapshot) { stockSheet = $0 }
                    }
                    .itemActions(item, place: .loose, snapshot: snapshot) { stockSheet = $0 }
                }
            } header: {
                SectionTitle("Gegenstände ohne festen Ort")
            }
            .surfaceRows()
        }
    }

    /// What the list says while it has no rows.
    @ViewBuilder private var placeholder: some View {
        if searchActive {
            if trimmedQuery.isEmpty {
                ContentUnavailableView(
                    "Suchen", systemImage: "magnifyingglass",
                    description: Text("Tippe einen Namen oder den Code vom Etikett."))
                    .allowsHitTesting(false)
            } else if hits.isEmpty {
                if isSearching {
                    ProgressView()
                } else {
                    ContentUnavailableView.search(text: query).allowsHitTesting(false)
                }
            }
        } else if isLoading, isEmpty {
            ProgressView()
        } else if loadFailed, isEmpty {
            ContentUnavailableView {
                Label("Die Übersicht konnte nicht geladen werden", systemImage: "wifi.exclamationmark")
            } actions: {
                Button("Erneut versuchen") { Task { await load() } }
            }
        } else if isEmpty {
            ContentUnavailableView(
                "Noch keine Schränke", systemImage: Symbol.cabinet,
                description: Text("Lege unten über das Plus deinen ersten Schrank an."))
                .allowsHitTesting(false)
        }
    }

    private func notice(symbol: String, color: Color, title: String, subtitle: String?) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(color)
                .frame(width: 40, height: 40)
                .background(color.opacity(0.14), in: .tile)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(color)
                if let subtitle {
                    Text(subtitle).font(.subheadline).foregroundStyle(.inkMuted).lineLimit(1)
                }
            }
        }
        .padding(.vertical, 2)
    }

    static func expiryText(_ days: Int) -> String {
        switch days {
        case 0: String(localized: "heute")
        case 1: String(localized: "morgen")
        case ..<0: String(localized: "seit \(-days) Tagen abgelaufen")
        default: String(localized: "in \(days) Tagen")
        }
    }

    // MARK: Search

    @ViewBuilder private var searchRows: some View {
        if !trimmedQuery.isEmpty, !hits.isEmpty {
            Section {
                ForEach(hits) { hit in
                    NavigationLink(value: hit.route) {
                        EntityRow(symbol: Self.symbol(for: hit), title: hit.title, subtitle: Self.kind(of: hit), code: hit.code)
                    }
                    .accessibilityIdentifier("search-hit-\(hit.title)")
                }
            }
            .surfaceRows()
        }
    }

    private static func symbol(for hit: SearchHit) -> String {
        switch hit {
        case .cabinet: Symbol.cabinet
        case .box: Symbol.box
        case .item: Symbol.item
        }
    }

    private static func kind(of hit: SearchHit) -> String {
        switch hit {
        case .cabinet: String(localized: "Schrank")
        case .box: String(localized: "Kiste")
        case .item: String(localized: "Gegenstand")
        }
    }

    private func search() async {
        let text = trimmedQuery
        guard !text.isEmpty, let household = session.household else {
            hits = []
            isSearching = false
            return
        }
        isSearching = true
        // Wait for a pause in typing; a new keystroke cancels this task.
        try? await Task.sleep(for: .milliseconds(300))
        guard !Task.isCancelled else { return }
        let found = (try? await InventoryAPI.search(household: household.id, query: text))?.hits ?? []
        guard !Task.isCancelled else { return }
        hits = found
        isSearching = false
    }

    /// Enter on a code that stands for exactly one thing opens it directly.
    private func submitSearch() {
        guard let household = session.household else { return }
        let text = query
        Task {
            if let direct = (try? await InventoryAPI.search(household: household.id, query: text))?.direct {
                navigator.open(direct.route)
            }
        }
    }

    // MARK: Bars

    @ToolbarContentBuilder private var bars: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) { householdTitle }
            .sharedBackgroundVisibility(.hidden)
        ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1).accessibilityHidden(true) }
        ToolbarItem(placement: .topBarTrailing) { householdMenu }

        ToolbarItem(placement: .bottomBar) {
            AddMenu(entries: [
                MenuEntry("add-item", String(localized: "Gegenstand anlegen"), symbol: Symbol.item) { isQuickAdding = true },
                MenuEntry("add-box", String(localized: "Kiste anlegen"), symbol: Symbol.box) { form = .newBox(.loose) },
                MenuEntry("add-cabinet", String(localized: "Schrank anlegen"), symbol: Symbol.cabinet) { form = .newCabinet },
            ])
        }
        ToolbarSpacer(.flexible, placement: .bottomBar)
        DefaultToolbarItem(kind: .search, placement: .bottomBar)
        ToolbarSpacer(.flexible, placement: .bottomBar)
        ToolbarItem(placement: .bottomBar) {
            Button("Scannen", systemImage: "qrcode.viewfinder") { isScanning = true }
                .buttonStyle(.glassProminent)
                .accessibilityIdentifier("home-scan")
        }
    }

    /// The name of the open household, in line with the buttons of the bar. A tap on it switches
    /// to another household.
    private var householdTitle: some View {
        Menu {
            Picker("Haushalt", selection: Binding(
                get: { session.household?.id ?? "" },
                set: { id in
                    guard let household = session.households.first(where: { $0.id == id }) else { return }
                    Task { await session.open(household) }
                }
            )) {
                ForEach(session.households) { household in
                    Text(household.name).tag(household.id)
                }
            }
            .pickerStyle(.inline)
            Section {
                Button("Haushalte verwalten", systemImage: "house") { navigator.open(.households) }
            }
        } label: {
            HStack(spacing: 6) {
                Text(session.household?.name ?? "")
                    .brandFont(size: 28, relativeTo: .title).foregroundStyle(.ink).lineLimit(1)
                Image(systemName: "chevron.down").font(.footnote.weight(.bold)).foregroundStyle(.inkMuted)
            }
            .padding(.leading, 4)
        }
        .accessibilityIdentifier("home-title")
    }

    /// The other households one tap away, and what is rarely needed.
    private var householdMenu: some View {
        Menu {
            if session.households.count > 1 {
                Picker("Haushalt", selection: Binding(
                    get: { session.household?.id ?? "" },
                    set: { id in
                        guard let household = session.households.first(where: { $0.id == id }) else { return }
                        Task { await session.open(household) }
                    }
                )) {
                    ForEach(session.households) { household in
                        Text(household.name).tag(household.id)
                    }
                }
                .pickerStyle(.inline)
            }
            Section {
                // Also reachable while nothing is out, when the start screen does not mention it.
                Button("Unterwegs", systemImage: Symbol.out) { navigator.open(.out) }
                    .accessibilityIdentifier("menu-out")
            }
            Section {
                Button("Haushaltseinstellungen", systemImage: "person.2") { navigator.open(.householdSettings) }
                    .accessibilityIdentifier("menu-household-settings")
            }
        } label: {
            Label("Haushalt", systemImage: "house")
        }
        .accessibilityIdentifier("home-household")
    }

    private func load() async {
        guard let household = session.household else { return }
        do {
            async let cabinets = InventoryAPI.cabinets(household: household.id)
            async let boxes = InventoryAPI.boxes(household: household.id)
            async let items = InventoryAPI.looseItems(household: household.id)
            async let snapshot = OutSnapshot.load(household: household.id)
            self.cabinets = try await cabinets
            looseBoxes = try await boxes.filter(\.isLoose)
            looseItems = try await items
            self.snapshot = try await snapshot
            loadFailed = false
        } catch {
            loadFailed = true
        }
        isLoading = false
        // Extras: the page works without them.
        expiring = (try? await FieldsAPI.expiring(household: household.id)) ?? []
        // The one thing here that asks the server; not worth waiting for while it is out of reach.
        if session.sync.isOnline {
            invitations = ((try? await HouseholdAPI.myInvitations()) ?? []).count
        }
    }
}

/// Finds what a scanned or typed code stands for.
enum CodeResolver {
    static func route(for text: String, household: String) async -> Route? {
        if let code = EntityCode(text) {
            switch code.kind {
            case .cabinet:
                return (try? await InventoryAPI.cabinet(household: household, number: code.number)).flatMap { $0 }.map { .cabinet($0.id) }
            case .box:
                return (try? await InventoryAPI.box(household: household, number: code.number)).flatMap { $0 }.map { .box($0.id) }
            case .item:
                guard let number = Int(code.number) else { return nil }
                return (try? await InventoryAPI.item(household: household, number: number)).flatMap { $0 }.map { .item($0.id) }
            }
        }
        // A product barcode that an item carries.
        if let item = (try? await InventoryAPI.item(household: household, externalBarcode: text))?.first {
            return .item(item.id)
        }
        // A short code typed by hand.
        return (try? await InventoryAPI.search(household: household, query: text))?.direct?.route
    }
}

/// Everything that is currently not where it belongs.
///
/// Items and boxes share one list and one row layout: what it is, how much of it is out, where
/// it belongs, and one button to put it back. Grouped by how long things have been out.
struct OutListView: View {
    @Environment(Session.self) private var session
    @Environment(Navigator.self) private var navigator

    private struct Entry: Identifiable {
        let id: String
        let isBox: Bool
        let title: String
        let route: Route
        let since: Date
        var out = 0
        var total: Int?
        var origin: String?
        var removals: [ActiveRemoval] = []
        var boxRemoval: BoxRemoval?

        var days: Int {
            let calendar = Calendar.current
            return calendar.dateComponents([.day], from: calendar.startOfDay(for: since), to: calendar.startOfDay(for: .now)).day ?? 0
        }
    }

    private enum Age: Int, CaseIterable {
        case today, week, month, older

        init(days: Int) {
            self = days <= 0 ? .today : days <= 7 ? .week : days <= 30 ? .month : .older
        }

        var title: LocalizedStringKey {
            switch self {
            case .today: "Heute"
            case .week: "Diese Woche"
            case .month: "Diesen Monat"
            case .older: "Länger als 30 Tage"
            }
        }
    }

    @State private var entries: [Entry] = []
    @State private var isLoading = true
    @State private var stockSheet: StockSheet?
    @State private var failure: String?

    var body: some View {
        List {
            ForEach(Age.allCases, id: \.self) { age in
                let group = entries.filter { Age(days: $0.days) == age }
                if !group.isEmpty {
                    Section {
                        ForEach(group) { entry in row(entry) }
                    } header: {
                        Text(age.title)
                    }
                    .surfaceRows()
                }
            }
        }
        .listStyle(.insetGrouped)
        .paperBackground()
        .overlay {
            if isLoading, entries.isEmpty {
                ProgressView()
            } else if entries.isEmpty {
                ContentUnavailableView("Alles ist an seinem Platz", systemImage: "checkmark.circle")
                    .allowsHitTesting(false)
            }
        }
        .navigationTitle("Unterwegs")
        .navigationSubtitle(entries.isEmpty ? "" : entries.count == 1
            ? String(localized: "1 Sache fehlt gerade an ihrem Platz.")
            : String(localized: "\(entries.count) Dinge fehlen gerade an ihrem Platz."))
        .refreshable {
            await session.refresh()
            await load()
        }
        .task(id: session.revision) { await load() }
        .stockSheets($stockSheet, session: session) { Task { await load() } }
        .failureAlert($failure)
    }

    private func row(_ entry: Entry) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                // The row opens the thing; the button next to it is the everyday action. A link
                // would put its arrow between the two.
                Button {
                    navigator.open(entry.route)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: entry.isBox ? Symbol.box : Symbol.item)
                            .font(.body.weight(.medium))
                            .foregroundStyle(.out)
                            .frame(width: 40, height: 40)
                            .background(.outSoft, in: .tile)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.title).font(.body.weight(.semibold)).foregroundStyle(.ink).lineLimit(1)
                            Text(amount(entry)).font(.subheadline.weight(.semibold)).foregroundStyle(.out)
                            Text(detail(entry)).font(.caption).foregroundStyle(.inkMuted).lineLimit(2)
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                Button("Zurück") { putBack(entry) }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .accessibilityIdentifier("out-back-\(entry.title)")
            }
            if entry.days > 30, !entry.isBox {
                HStack {
                    Text("Kommt es noch zurück?").font(.caption).foregroundStyle(.inkMuted)
                    Spacer()
                    Button("Als weg verbuchen") { putBack(entry, writeOff: true) }
                        .font(.caption.weight(.semibold))
                        .buttonStyle(.borderless)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private func amount(_ entry: Entry) -> String {
        if entry.isBox { return String(localized: "ganze Kiste") }
        if let total = entry.total { return String(localized: "\(entry.out) von \(total) Stück") }
        return String(localized: "\(entry.out) Stück")
    }

    private func detail(_ entry: Entry) -> String {
        let since = entry.days <= 0 ? String(localized: "seit heute")
            : entry.days == 1 ? String(localized: "seit gestern") : String(localized: "seit \(entry.days) Tagen")
        return entry.origin.map { String(localized: "gehört in \($0)") + " · " + since } ?? since
    }

    private func putBack(_ entry: Entry, writeOff: Bool = false) {
        if let boxRemoval = entry.boxRemoval {
            Task {
                do {
                    try await StockAPI.putBack(box: boxRemoval)
                    session.touch()
                    await load()
                } catch {
                    failure = String(localized: "Die Kiste konnte nicht zurückgestellt werden.")
                }
            }
            return
        }
        guard let first = entry.removals.first else { return }
        Task {
            do {
                let item = try await InventoryAPI.item(first.itemId)
                stockSheet = .putBack(item, entry.removals, writeOff: writeOff)
            } catch {
                failure = String(localized: "Der Gegenstand konnte nicht geladen werden.")
            }
        }
    }

    private func load() async {
        guard let household = session.household else { return }
        do {
            let snapshot = try await OutSnapshot.load(household: household.id)
            // One row per item and source place.
            let groups = Dictionary(grouping: snapshot.removals) {
                "\($0.itemId)|\($0.fromCabinetId ?? "")|\($0.fromBoxId ?? "")"
            }
            var all: [Entry] = groups.map { key, removals in
                Entry(
                    id: key, isBox: false, title: removals[0].itemTitle ?? "", route: .item(removals[0].itemId),
                    since: removals.map(\.removedAt).min() ?? .now, out: removals.reduce(0) { $0 + $1.quantityOut },
                    total: removals[0].itemQuantity, origin: removals[0].originTitle, removals: removals)
            }
            all += snapshot.boxes.values.map { removal in
                Entry(id: removal.id, isBox: true, title: removal.boxTitle ?? "", route: .box(removal.boxId),
                      since: removal.removedAt, boxRemoval: removal)
            }
            entries = all.sorted { $0.since > $1.since }
        } catch {
            if entries.isEmpty { failure = String(localized: "Die Liste konnte nicht geladen werden.") }
        }
        isLoading = false
    }
}
