import SwiftUI

/// The start screen and the place "back" always ends.
///
/// One scrolling page instead of tabs: what is out, what expires soon, the cabinets, then
/// whatever has no fixed place. The three things people do all the time sit in a bar under the
/// thumb: add, search, scan. Searching happens in place: the field stays at the bottom and the
/// hits take over the page above it.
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
    @FocusState private var searchFocused: Bool

    @State private var isScanning = false
    @State private var isQuickAdding = false
    @State private var isHouseholdMenuOpen = false
    @State private var form: PlaceForm.Mode?
    @State private var stockSheet: StockSheet?

    private var searchActive: Bool { searchFocused || !query.isEmpty }

    private var outTitles: [String] {
        var titles: [String] = []
        for title in snapshot.removals.compactMap(\.itemTitle) + snapshot.boxes.values.compactMap(\.boxTitle)
        where !titles.contains(title) {
            titles.append(title)
        }
        return titles
    }

    var body: some View {
        // One container for both states: the bar below is attached to it once, so the search
        // field keeps its focus when the page above switches to the hits.
        ZStack {
            if searchActive {
                searchResults
            } else {
                overview
            }
        }
        .paperScreen()
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .bottom) { bar }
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
    }

    // MARK: Overview

    private var overview: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 10) {
                Button {
                    isHouseholdMenuOpen = true
                } label: {
                    HStack(spacing: 6) {
                        Text(session.household?.name ?? "").brandFont(size: 32, relativeTo: .largeTitle).lineLimit(1)
                        Image(systemName: "chevron.down").font(.subheadline.weight(.semibold)).foregroundStyle(.inkMuted)
                    }
                    .foregroundStyle(.ink)
                    .frame(minHeight: 48)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home-household")
                .padding(.horizontal, 4)
                .menuPopover(isPresented: $isHouseholdMenuOpen, entries: [
                    MenuEntry("menu-household-settings", String(localized: "Haushaltseinstellungen"), symbol: "person.2") {
                        navigator.open(.householdSettings)
                    },
                    MenuEntry("menu-switch-household", String(localized: "Haushalt wechseln"), symbol: "arrow.left.arrow.right") {
                        navigator.open(.households)
                    },
                ])

                if invitations > 0 {
                    NavigationLink(value: Route.invitations) {
                        card(symbol: "envelope", color: .accent,
                             title: invitations == 1
                                 ? String(localized: "1 Einladung wartet auf dich")
                                 : String(localized: "\(invitations) Einladungen warten auf dich"),
                             subtitle: nil)
                    }
                    .buttonStyle(.plain)
                }

                if !outTitles.isEmpty {
                    NavigationLink(value: Route.out) {
                        card(symbol: Symbol.out, color: .out,
                             title: String(localized: "\(outTitles.count) unterwegs"),
                             subtitle: outTitles.count > 2
                                 ? String(localized: "\(outTitles.prefix(2).joined(separator: ", ")) und \(outTitles.count - 2) weitere")
                                 : outTitles.joined(separator: ", "))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("home-out")
                }

                if !expiring.isEmpty {
                    SectionTitle("Läuft bald ab")
                    VStack(spacing: 0) {
                        ForEach(Array(expiring.prefix(5).enumerated()), id: \.element.id) { index, entry in
                            if index > 0 { Divider().padding(.leading, 16) }
                            NavigationLink(value: Route.item(entry.itemId)) {
                                HStack {
                                    Text(entry.title).foregroundStyle(.ink).lineLimit(1)
                                    Spacer()
                                    Text(Self.expiryText(entry.days()))
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(entry.days() <= 7 ? Color.out : Color.inkMuted)
                                }
                                .padding(.horizontal, 16)
                                .frame(minHeight: 48)
                                .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .surface()
                }

                if isLoading, cabinets.isEmpty {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 80)
                } else if loadFailed, cabinets.isEmpty {
                    ContentUnavailableView {
                        Label("Die Übersicht konnte nicht geladen werden", systemImage: "wifi.exclamationmark")
                    } actions: {
                        Button("Erneut versuchen") { Task { await load() } }
                    }
                } else if cabinets.isEmpty, looseBoxes.isEmpty, looseItems.isEmpty {
                    ContentUnavailableView(
                        "Noch keine Schränke", systemImage: Symbol.cabinet,
                        description: Text("Lege unten über das Plus deinen ersten Schrank an."))
                        .padding(.top, 40)
                }

                if !cabinets.isEmpty {
                    SectionTitle("Schränke")
                    ForEach(cabinets) { cabinet in
                        NavigationLink(value: Route.cabinet(cabinet.id)) {
                            EntityRow(symbol: Symbol.cabinet, title: cabinet.title,
                                      subtitle: cabinet.location.isEmpty ? nil : cabinet.location, code: cabinet.code)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("cabinet-row-\(cabinet.title)")
                    }
                }
                if !looseBoxes.isEmpty {
                    SectionTitle("Kisten ohne festen Ort")
                    ForEach(looseBoxes) { box in
                        NavigationLink(value: Route.box(box.id)) { BoxRow(box: box, snapshot: snapshot) }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button("Verschieben", systemImage: "arrow.right") { stockSheet = .moveBox(box) }
                            }
                    }
                }
                if !looseItems.isEmpty {
                    SectionTitle("Gegenstände ohne festen Ort")
                    ForEach(looseItems) { item in
                        NavigationLink(value: Route.item(item.id)) {
                            ItemRow(item: item, place: .loose, snapshot: snapshot) { stockSheet = $0 }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 16)
        }
        .refreshable { await load() }
    }

    private func card(symbol: String, color: Color, title: String, subtitle: String?) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.title3).foregroundStyle(color)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(color)
                if let subtitle {
                    Text(subtitle).font(.subheadline).foregroundStyle(.inkMuted).lineLimit(1)
                }
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.inkMuted)
        }
        .padding(16)
        .surface()
        .contentShape(.rect)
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

    @ViewBuilder private var searchResults: some View {
        if query.trimmingCharacters(in: .whitespaces).isEmpty {
            ContentUnavailableView(
                "Suchen", systemImage: "magnifyingglass",
                description: Text("Tippe einen Namen oder den Code vom Etikett."))
        } else if hits.isEmpty {
            if isSearching {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ContentUnavailableView.search(text: query)
            }
        } else {
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(hits) { hit in
                        NavigationLink(value: hit.route) {
                            EntityRow(symbol: Self.symbol(for: hit), title: hit.title, subtitle: Self.kind(of: hit), code: hit.code)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("search-hit-\(hit.title)")
                    }
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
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
        let text = query.trimmingCharacters(in: .whitespaces)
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
                searchFocused = false
                navigator.open(direct.route)
            }
        }
    }

    // MARK: Bar

    private var bar: some View {
        BottomBar {
            if !searchActive {
                AddMenu(entries: [
                    MenuEntry("add-item", String(localized: "Gegenstand anlegen"), symbol: Symbol.item) { isQuickAdding = true },
                    MenuEntry("add-box", String(localized: "Kiste anlegen"), symbol: Symbol.box) { form = .newBox(.loose) },
                    MenuEntry("add-cabinet", String(localized: "Schrank anlegen"), symbol: Symbol.cabinet) { form = .newCabinet },
                ])
            }
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.inkMuted)
                TextField("Suchen", text: $query)
                    .focused($searchFocused)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .onSubmit(submitSearch)
                    .accessibilityIdentifier("home-search")
                if searchActive {
                    Button("Suche schließen", systemImage: "xmark.circle.fill") {
                        query = ""
                        searchFocused = false
                    }
                    .labelStyle(.iconOnly)
                    .foregroundStyle(.inkMuted)
                    .accessibilityIdentifier("home-search-close")
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 54)
            .background(.sunken, in: .tile)
            .overlay {
                RoundedRectangle.tile
                    .strokeBorder(searchFocused ? Color.accent : Color.line, lineWidth: searchFocused ? 2 : 1)
                    .allowsHitTesting(false)
            }
            // The whole bar is the field, not only the line of text in it.
            .contentShape(.rect)
            .onTapGesture { searchFocused = true }

            Button("Scannen", systemImage: "qrcode.viewfinder") { isScanning = true }
                .buttonStyle(.primary)
                .fixedSize()
                .accessibilityIdentifier("home-scan")
        }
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
        invitations = ((try? await HouseholdAPI.myInvitations()) ?? []).count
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
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 10) {
                if entries.isEmpty, !isLoading {
                    ContentUnavailableView("Alles ist an seinem Platz", systemImage: "checkmark.circle")
                        .padding(.top, 80)
                } else if !entries.isEmpty {
                    Text(entries.count == 1
                        ? String(localized: "1 Sache fehlt gerade an ihrem Platz.")
                        : String(localized: "\(entries.count) Dinge fehlen gerade an ihrem Platz."))
                        .foregroundStyle(.inkMuted).padding(.horizontal, 4)
                }
                ForEach(Age.allCases, id: \.self) { age in
                    let group = entries.filter { Age(days: $0.days) == age }
                    if !group.isEmpty {
                        Text(age.title).font(.subheadline.weight(.semibold)).foregroundStyle(.inkMuted)
                            .padding(.horizontal, 4).padding(.top, 8)
                        VStack(spacing: 0) {
                            ForEach(Array(group.enumerated()), id: \.element.id) { index, entry in
                                if index > 0 { Divider().padding(.leading, 52) }
                                row(entry)
                            }
                        }
                        .surface()
                    }
                }
            }
            .padding(16)
        }
        .overlay { if isLoading, entries.isEmpty { ProgressView() } }
        .paperScreen()
        .navigationTitle("Unterwegs")
        .refreshable { await load() }
        .task(id: session.revision) { await load() }
        .stockSheets($stockSheet, session: session) { Task { await load() } }
        .failureAlert($failure)
    }

    private func row(_ entry: Entry) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                NavigationLink(value: entry.route) {
                    HStack(spacing: 12) {
                        Image(systemName: entry.isBox ? Symbol.box : Symbol.item).foregroundStyle(.inkMuted).frame(width: 24)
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
                    .accessibilityIdentifier("out-back-\(entry.title)")
            }
            if entry.days > 30, !entry.isBox {
                HStack {
                    Text("Kommt es noch zurück?").font(.caption).foregroundStyle(.inkMuted)
                    Spacer()
                    Button("Als weg verbuchen") { putBack(entry, writeOff: true) }.font(.caption.weight(.semibold))
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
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
            let totals = (try? await InventoryAPI.quantities(items: Array(Set(snapshot.removals.map(\.itemId))))) ?? [:]
            // One row per item and source place.
            let groups = Dictionary(grouping: snapshot.removals) {
                "\($0.itemId)|\($0.fromCabinetId ?? "")|\($0.fromBoxId ?? "")"
            }
            var all: [Entry] = groups.map { key, removals in
                Entry(
                    id: key, isBox: false, title: removals[0].itemTitle ?? "", route: .item(removals[0].itemId),
                    since: removals.map(\.removedAt).min() ?? .now, out: removals.reduce(0) { $0 + $1.quantityOut },
                    total: totals[removals[0].itemId], origin: removals[0].originTitle, removals: removals)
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
