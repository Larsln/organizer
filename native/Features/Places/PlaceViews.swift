import SwiftUI

/// An item in a list, with how many of it are here and a quick way to take it out or put it back.
struct ItemRow: View {
    let item: Item
    /// The place the row is listed under; nil in lists that are not about one place.
    var place: Place?
    let snapshot: OutSnapshot
    let onAction: (StockSheet) -> Void

    private var here: Int { item.placeQuantity ?? item.quantity }
    private var out: Int { snapshot.out(item: item.id, from: place) }
    private var available: Int { max(0, here - out) }

    private var status: Color {
        if here == 0 { return .inkMuted }
        if available == 0 { return .out }
        return available >= here ? .herb : .out.opacity(0.6)
    }

    var body: some View {
        EntityRow(
            symbol: Symbol.item, title: item.title,
            subtitle: here == 0 ? String(localized: "aufgebraucht") : "\(available)/\(here)",
            subtitleColor: out > 0 ? .out : .inkMuted, code: item.code, status: status
        ) {
            if here > 0 {
                Button {
                    if available > 0 {
                        onAction(.takeOut(item, place))
                    } else {
                        let removals = snapshot.removals.filter { removal in
                            removal.itemId == item.id && (place == nil
                                || (removal.fromCabinetId == place?.cabinetId && removal.fromBoxId == place?.boxId))
                        }
                        onAction(.putBack(item, removals, writeOff: false))
                    }
                } label: {
                    Image(systemName: available > 0 ? "tray.and.arrow.up" : "arrow.uturn.backward")
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 40, height: 40)
                        .background(.well, in: .circle)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(available > 0 ? "Entnehmen" : "Zurücklegen")
            }
        }
        .accessibilityIdentifier("item-row-\(item.title)")
    }
}

/// A box in a list, with a mark when it is out.
struct BoxRow: View {
    let box: Box
    let snapshot: OutSnapshot

    var body: some View {
        let isOut = snapshot.boxes[box.id] != nil
        EntityRow(
            symbol: Symbol.box, title: box.title,
            subtitle: isOut ? String(localized: "unterwegs") : (box.description.isEmpty ? nil : box.description),
            subtitleColor: isOut ? .out : .inkMuted, code: box.code, status: box.isLoose ? nil : (isOut ? .out : .herb))
        .accessibilityIdentifier("box-row-\(box.title)")
    }
}

extension View {
    /// What can be done with an item from its row: swipe or press and hold.
    func itemActions(
        _ item: Item, place: Place?, snapshot: OutSnapshot, onPrint: ((Item) -> Void)? = nil,
        onAction: @escaping (StockSheet) -> Void
    ) -> some View {
        let movable = max((item.placeQuantity ?? item.quantity) - snapshot.out(item: item.id, from: place), 1)
        return swipeActions(edge: .trailing) {
            Button("Verschieben", systemImage: "arrow.right") { onAction(.move(item, max: movable)) }
                .tint(.accent)
        }
        .contextMenu {
            Button("Verschieben", systemImage: "arrow.right") { onAction(.move(item, max: movable)) }
            if let onPrint {
                Button("Etikett drucken", systemImage: "printer") { onPrint(item) }
            }
        }
    }

    /// What can be done with a box from its row: swipe or press and hold.
    func boxActions(_ box: Box, onAction: @escaping (StockSheet) -> Void) -> some View {
        swipeActions(edge: .trailing) {
            Button("Verschieben", systemImage: "arrow.right") { onAction(.moveBox(box)) }
                .tint(.accent)
        }
        .contextMenu {
            Button("Verschieben", systemImage: "arrow.right") { onAction(.moveBox(box)) }
        }
    }
}

/// The contents of a place as one section of a list: boxes first, then items.
struct ContentsList: View {
    let boxes: [Box]
    let items: [Item]
    let place: Place
    let snapshot: OutSnapshot
    let onAction: (StockSheet) -> Void
    let onPrintItem: (Item) -> Void

    var body: some View {
        Section {
            if boxes.isEmpty, items.isEmpty {
                Text("Hier liegt noch nichts.").foregroundStyle(.inkMuted)
            }
            ForEach(boxes) { box in
                NavigationLink(value: Route.box(box.id)) { BoxRow(box: box, snapshot: snapshot) }
                    .boxActions(box, onAction: onAction)
            }
            ForEach(items) { item in
                NavigationLink(value: Route.item(item.id)) {
                    ItemRow(item: item, place: place, snapshot: snapshot, onAction: onAction)
                }
                .itemActions(item, place: place, snapshot: snapshot, onPrint: onPrintItem, onAction: onAction)
            }
        } header: {
            HStack(alignment: .firstTextBaseline) {
                Text("Inhalt").sectionHeadingStyle()
                Spacer()
                if !boxes.isEmpty || !items.isEmpty {
                    Text(summary).font(.subheadline).foregroundStyle(.inkMuted)
                }
            }
            .textCase(nil)
        }
        .surfaceRows()
    }

    private var summary: String {
        var parts: [String] = []
        if !boxes.isEmpty {
            parts.append(boxes.count == 1 ? String(localized: "1 Kiste") : String(localized: "\(boxes.count) Kisten"))
        }
        if !items.isEmpty || boxes.isEmpty {
            parts.append(items.count == 1
                ? String(localized: "1 Gegenstand") : String(localized: "\(items.count) Gegenstände"))
        }
        return parts.joined(separator: " · ")
    }
}

/// A cabinet and what is in it.
struct CabinetView: View {
    let cabinetId: String

    @Environment(Session.self) private var session
    @Environment(Navigator.self) private var navigator

    @State private var cabinet: Cabinet?
    @State private var boxes: [Box] = []
    @State private var items: [Item] = []
    @State private var snapshot = OutSnapshot.empty
    @State private var loadFailed = false

    @State private var stockSheet: StockSheet?
    @State private var printing: LabelContent?
    @State private var printingItem = false
    @State private var isQuickAdding = false
    @State private var form: PlaceForm.Mode?
    @State private var confirmDelete = false
    @State private var failure: String?

    var body: some View {
        Group {
            if let cabinet {
                List {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 10) {
                                CodeBadge(code: cabinet.code, large: true)
                            }
                            if !cabinet.description.isEmpty {
                                Text(cabinet.description).font(.subheadline).foregroundStyle(.inkMuted)
                            }
                        }
                    }
                    .bareRow()
                    ContentsList(
                        boxes: boxes, items: items, place: Place(cabinetId: cabinetId), snapshot: snapshot,
                        onAction: { stockSheet = $0 },
                        onPrintItem: { item in
                            printingItem = true
                            printing = LabelContent(data: item.entityCode.text, code: item.code, title: item.title)
                        })
                }
                .listStyle(.insetGrouped)
                .listSectionSpacing(.compact)
                .paperBackground()
                .refreshable {
                    await session.refresh()
                    await load()
                }
            } else if loadFailed {
                ContentUnavailableView("Der Schrank konnte nicht geladen werden", systemImage: "exclamationmark.triangle")
            } else {
                ProgressView()
            }
        }
        .paperScreen()
        .navigationTitle(cabinet?.name ?? "")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            if let cabinet {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Etikett drucken", systemImage: "printer") {
                        printingItem = false
                        printing = LabelContent(data: cabinet.entityCode.text, code: cabinet.code, title: cabinet.title)
                    }
                    Menu("Mehr", systemImage: "ellipsis") {
                        Button("Bearbeiten", systemImage: "pencil") { form = .editCabinet(cabinet) }
                        Divider()
                        Button("Löschen", systemImage: "trash", role: .destructive) { confirmDelete = true }
                    }
                }
                ToolbarItem(placement: .bottomBar) {
                    AddMenu(entries: [
                        MenuEntry("add-items", String(localized: "Gegenstände hinzufügen"), symbol: Symbol.item) { isQuickAdding = true },
                        MenuEntry("add-box", String(localized: "Kiste anlegen"), symbol: Symbol.box) { form = .newBox(Place(cabinetId: cabinetId)) },
                    ])
                }
                ToolbarSpacer(.flexible, placement: .bottomBar)
            }
        }
        .task(id: session.revision) { await load() }
        .stockSheets($stockSheet, session: session) { Task { await load() } }
        .sheet(item: $printing) { PrintSheet(content: $0, isItem: printingItem) }
        .sheet(isPresented: $isQuickAdding) {
            QuickAddSheet(place: Place(cabinetId: cabinetId), placeName: cabinet?.name) { Task { await load() } }
        }
        .sheet(item: $form) { PlaceForm(mode: $0) { Task { await load() } } }
        .confirmationDialog("Schrank löschen?", isPresented: $confirmDelete, titleVisibility: .visible) {
            if !boxes.isEmpty || !items.isEmpty {
                Button("Schrank löschen, Inhalt behalten") { delete(withContents: false) }
                Button("Mit Inhalt löschen", role: .destructive) { delete(withContents: true) }
            } else {
                Button("Löschen", role: .destructive) { delete(withContents: false) }
            }
        } message: {
            if !boxes.isEmpty || !items.isEmpty {
                Text("Im Schrank sind \(boxes.count) Kisten und \(items.count) Gegenstände.")
            }
        }
        .failureAlert($failure)
    }

    private func load() async {
        do {
            let loaded = try await InventoryAPI.cabinet(cabinetId)
            async let boxes = InventoryAPI.boxes(inCabinet: cabinetId)
            async let items = InventoryAPI.items(inCabinet: cabinetId)
            async let snapshot = OutSnapshot.load(household: loaded.householdId)
            self.boxes = try await boxes
            self.items = try await items
            self.snapshot = try await snapshot
            cabinet = loaded
        } catch {
            if cabinet == nil { loadFailed = true }
        }
    }

    private func delete(withContents: Bool) {
        Task {
            do {
                try await InventoryAPI.deleteCabinet(cabinetId, withContents: withContents)
                session.touch()
                navigator.pop()
            } catch {
                failure = String(localized: "Der Schrank konnte nicht gelöscht werden.")
            }
        }
    }
}

/// A box, where it stands and what is in it.
struct BoxView: View {
    let boxId: String

    @Environment(Session.self) private var session
    @Environment(Navigator.self) private var navigator

    @State private var box: Box?
    @State private var parent: (title: String, code: String, route: Route)?
    @State private var boxes: [Box] = []
    @State private var items: [Item] = []
    @State private var snapshot = OutSnapshot.empty
    @State private var removal: BoxRemoval?
    @State private var loadFailed = false

    @State private var stockSheet: StockSheet?
    @State private var printing: LabelContent?
    @State private var printingItem = false
    @State private var isQuickAdding = false
    @State private var form: PlaceForm.Mode?
    @State private var confirmDelete = false
    @State private var confirmTakeOut = false
    @State private var failure: String?

    var body: some View {
        Group {
            if let box {
                List {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 10) {
                                CodeBadge(code: box.code, large: true)
                                if removal != nil {
                                    HStack(spacing: 4) {
                                        Image(systemName: Symbol.out)
                                        Text("unterwegs")
                                    }
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.out)
                                }
                            }
                            if !box.description.isEmpty {
                                Text(box.description).font(.subheadline).foregroundStyle(.inkMuted)
                            }
                        }
                    }
                    .bareRow()
                    Section {
                        // Where the box stands: tap to go there.
                        Button {
                            if let parent { navigator.open(parent.route) } else { stockSheet = .moveBox(box) }
                        } label: {
                            HStack(spacing: 12) {
                                Label("Ort", systemImage: "mappin.and.ellipse").foregroundStyle(.ink)
                                Spacer(minLength: 8)
                                Text(parent.map { "\($0.code) · \($0.title)" } ?? String(localized: "Ohne festen Ort"))
                                    .foregroundStyle(.inkMuted).lineLimit(1)
                                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("box-place")
                    }
                    .surfaceRows()
                    ContentsList(
                        boxes: boxes, items: items, place: Place(boxId: boxId), snapshot: snapshot,
                        onAction: { stockSheet = $0 },
                        onPrintItem: { item in
                            printingItem = true
                            printing = LabelContent(data: item.entityCode.text, code: item.code, title: item.title)
                        })
                }
                .listStyle(.insetGrouped)
                .listSectionSpacing(.compact)
                .paperBackground()
                .refreshable {
                    await session.refresh()
                    await load()
                }
            } else if loadFailed {
                ContentUnavailableView("Die Kiste konnte nicht geladen werden", systemImage: "exclamationmark.triangle")
            } else {
                ProgressView()
            }
        }
        .paperScreen()
        .navigationTitle(box?.title ?? "")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            if let box {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Etikett drucken", systemImage: "printer") {
                        printingItem = false
                        printing = LabelContent(data: box.entityCode.text, code: box.code, title: box.title)
                    }
                    Menu("Mehr", systemImage: "ellipsis") {
                        Button("Bearbeiten", systemImage: "pencil") { form = .editBox(box) }
                        Divider()
                        Button("Löschen", systemImage: "trash", role: .destructive) { confirmDelete = true }
                    }
                }
                ToolbarItem(placement: .bottomBar) {
                    AddMenu(entries: [
                        MenuEntry("add-items", String(localized: "Gegenstände hinzufügen"), symbol: Symbol.item) { isQuickAdding = true },
                        MenuEntry("add-box", String(localized: "Kiste anlegen"), symbol: Symbol.box) { form = .newBox(Place(boxId: boxId)) },
                    ])
                }
                ToolbarSpacer(.flexible, placement: .bottomBar)
                ToolbarItem(placement: .bottomBar) {
                    Button("Verschieben") { stockSheet = .moveBox(box) }
                        .accessibilityIdentifier("box-move")
                }
                ToolbarSpacer(.fixed, placement: .bottomBar)
                ToolbarItem(placement: .bottomBar) {
                    if removal == nil {
                        Button { confirmTakeOut = true } label: {
                            BarLabel("Entnehmen", systemImage: Symbol.out)
                        }
                        .buttonStyle(.glassProminent)
                    } else {
                        Button(action: putBack) {
                            BarLabel("Zurückstellen", systemImage: "arrow.uturn.backward")
                        }
                        .buttonStyle(.glassProminent)
                    }
                }
            }
        }
        .task(id: session.revision) { await load() }
        .stockSheets($stockSheet, session: session) { Task { await load() } }
        .sheet(item: $printing) { PrintSheet(content: $0, isItem: printingItem) }
        .sheet(isPresented: $isQuickAdding) {
            QuickAddSheet(place: Place(boxId: boxId), placeName: box?.title) { Task { await load() } }
        }
        .sheet(item: $form) { PlaceForm(mode: $0) { Task { await load() } } }
        .confirmationDialog("Ganze Kiste entnehmen?", isPresented: $confirmTakeOut, titleVisibility: .visible) {
            Button("Kiste entnehmen", action: takeOut)
        } message: {
            Text("Die Kiste steht dann mit ihrem Inhalt unter „Unterwegs“, bis du sie zurückstellst.")
        }
        .confirmationDialog("Kiste löschen?", isPresented: $confirmDelete, titleVisibility: .visible) {
            if !boxes.isEmpty || !items.isEmpty {
                Button("Kiste löschen, Inhalt behalten") { delete(withContents: false) }
                Button("Mit Inhalt löschen", role: .destructive) { delete(withContents: true) }
            } else {
                Button("Löschen", role: .destructive) { delete(withContents: false) }
            }
        } message: {
            if !boxes.isEmpty || !items.isEmpty {
                Text("In der Kiste sind \(boxes.count) Kisten und \(items.count) Gegenstände.")
            }
        }
        .failureAlert($failure)
    }

    private func load() async {
        do {
            let loaded = try await InventoryAPI.box(boxId)
            async let boxes = InventoryAPI.boxes(inBox: boxId)
            async let items = InventoryAPI.items(inBox: boxId)
            async let snapshot = OutSnapshot.load(household: loaded.householdId)
            self.boxes = try await boxes
            self.items = try await items
            let out = try await snapshot
            self.snapshot = out
            removal = out.boxes[boxId]
            box = loaded
            // The place is extra information; the box itself still shows without it.
            if let cabinetId = loaded.cabinetId, let cabinet = try? await InventoryAPI.cabinet(cabinetId) {
                parent = (cabinet.name, cabinet.code, .cabinet(cabinet.id))
            } else if let parentId = loaded.parentBoxId, let outer = try? await InventoryAPI.box(parentId) {
                parent = (outer.title, outer.code, .box(outer.id))
            } else {
                parent = nil
            }
        } catch {
            if box == nil { loadFailed = true }
        }
    }

    private func run(_ message: String, _ action: @escaping () async throws -> Void) {
        Task {
            do {
                try await action()
                session.touch()
                await load()
            } catch {
                failure = message
            }
        }
    }

    private func takeOut() {
        guard let box else { return }
        run(String(localized: "Die Kiste konnte nicht entnommen werden.")) {
            try await StockAPI.takeOut(box: box, note: "")
        }
    }

    private func putBack() {
        guard let removal else { return }
        run(String(localized: "Die Kiste konnte nicht zurückgestellt werden.")) {
            try await StockAPI.putBack(box: removal)
        }
    }

    private func delete(withContents: Bool) {
        Task {
            do {
                try await InventoryAPI.deleteBox(boxId, withContents: withContents)
                session.touch()
                navigator.pop()
            } catch {
                failure = String(localized: "Die Kiste konnte nicht gelöscht werden.")
            }
        }
    }
}

extension LabelContent: Identifiable {
    var id: String { data }
}

/// Creates or changes a cabinet or a box.
///
/// The same kind of sheet as the one for items: the name is all that has to be typed, the rest
/// sits below it and the sheet is only as tall as that takes.
struct PlaceForm: View {
    enum Mode: Identifiable {
        case newCabinet
        case editCabinet(Cabinet)
        case newBox(Place)
        case editBox(Box)

        var id: String {
            switch self {
            case .newCabinet: "new-cabinet"
            case .editCabinet(let cabinet): "cabinet-\(cabinet.id)"
            case .newBox(let place): "new-box-\(place.cabinetId ?? "")-\(place.boxId ?? "")"
            case .editBox(let box): "box-\(box.id)"
            }
        }

        var isCabinet: Bool {
            switch self {
            case .newCabinet, .editCabinet: true
            default: false
            }
        }
    }

    let mode: Mode
    let onChange: () -> Void

    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var location = ""
    /// The rooms other cabinets stand in, offered for a tap.
    @State private var rooms: [String] = []
    @State private var description = ""
    @State private var categories: Set<String> = []
    /// Where a new box goes; it starts with the place the form was opened from.
    @State private var place = Place.loose
    @State private var placeName: String?
    @State private var isChoosingPlace = false
    @State private var isScanningPlace = false
    @State private var isAddingCategory = false
    @State private var isBusy = false
    @State private var failure: String?
    @State private var numbersUsedUp = false
    @FocusState private var titleFocused: Bool

    /// Creating needs a number for the label; changing does not.
    private var isNew: Bool {
        switch mode {
        case .newCabinet, .newBox: true
        default: false
        }
    }

    private var isNewBox: Bool {
        if case .newBox = mode { true } else { false }
    }

    private var heading: String {
        switch mode {
        case .newCabinet: String(localized: "Schrank anlegen")
        case .editCabinet: String(localized: "Schrank bearbeiten")
        case .newBox: String(localized: "Kiste anlegen")
        case .editBox: String(localized: "Kiste bearbeiten")
        }
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty && !isBusy && !(isNew && session.sync.isOutOfNumbers)
    }

    var body: some View {
        FittedSheet {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(heading).brandFont(size: 24, relativeTo: .title2).foregroundStyle(.ink).lineLimit(1)
                    Spacer()
                    Button("Abbrechen") { dismiss() }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                }

                TextField(mode.isCabinet ? "Name des Schranks" : "Name der Kiste", text: $title)
                    .font(.title3)
                    .focused($titleFocused)
                    .submitLabel(.done)
                    .onSubmit(save)
                    .accessibilityIdentifier("place-name")
                    .fieldStyle()

                if isNewBox {
                    PlaceRow(name: placeName, onScan: { isScanningPlace = true }) { isChoosingPlace = true }
                        .accessibilityIdentifier("place-place")
                }
                if mode.isCabinet {
                    // The room goes in front of the name everywhere, so the name itself can
                    // stay short and be the same in every room.
                    TextField("Raum (optional)", text: $location)
                        .accessibilityIdentifier("place-room")
                        .fieldStyle()
                    let others = rooms.filter { $0.caseInsensitiveCompare(location.trimmingCharacters(in: .whitespaces)) != .orderedSame }
                    if !others.isEmpty {
                        FlowLayout(spacing: 8) {
                            ForEach(others, id: \.self) { room in
                                Button(room) { location = room }
                                    .buttonStyle(.bordered)
                                    .buttonBorderShape(.capsule)
                                    .controlSize(.small)
                            }
                        }
                    }
                }
                TextField("Beschreibung (optional)", text: $description, axis: .vertical).lineLimit(1...3).fieldStyle()

                CategoryMenu(selection: $categories) { isAddingCategory = true }

                if let failure {
                    Text(failure).font(.subheadline).foregroundStyle(.danger)
                }
                if isNew { NumbersNote() }

                Button(action: save) {
                    if isBusy { ProgressView().tint(.onAccent) } else { Text(isNew ? "Anlegen" : "Speichern") }
                }
                .buttonStyle(.primary)
                .disabled(!canSave)
                .accessibilityIdentifier("place-save")
            }
        }
        .task {
            switch mode {
            case .editCabinet(let cabinet):
                title = cabinet.title
                location = cabinet.location
                description = cabinet.description
                categories = Set(cabinet.categories)
            case .editBox(let box):
                title = box.title
                description = box.description
                categories = Set(box.categories)
            case .newBox(let start):
                place = start
                titleFocused = true
                // The name of the place the form was opened from.
                if let id = start.boxId {
                    placeName = (try? await InventoryAPI.box(id))?.title
                } else if let id = start.cabinetId {
                    placeName = (try? await InventoryAPI.cabinet(id))?.name
                }
            case .newCabinet:
                titleFocused = true
            }
            if mode.isCabinet, let household = session.household {
                let all = (try? await InventoryAPI.cabinets(household: household.id)) ?? []
                var seen = Set<String>()
                rooms = all.map { $0.location.trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
                    .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
            }
        }
        .newCategoryPrompt(isPresented: $isAddingCategory) { categories.insert($0) }
        .numbersUsedUpAlert(isPresented: $numbersUsedUp) { dismiss() }
        .sheet(isPresented: $isScanningPlace) {
            PlaceScanSheet(current: place) { target, label in
                place = target
                placeName = label
            }
        }
        .sheet(isPresented: $isChoosingPlace) {
            MoveSheet(subject: title.isEmpty ? String(localized: "Kiste") : title, current: place) { target in
                place = target.place
                placeName = target.label
            }
        }
    }

    private func save() {
        guard canSave, let household = session.household else { return }
        let name = title.trimmingCharacters(in: .whitespaces)
        let chosen = categories.sorted()
        isBusy = true
        failure = nil
        Task {
            do {
                switch mode {
                case .newCabinet:
                    _ = try await InventoryAPI.createCabinet(
                        household: household.id, title: name, description: description, location: location, categories: chosen)
                case .editCabinet(let cabinet):
                    try await InventoryAPI.updateCabinet(
                        cabinet, title: name, description: description, location: location, categories: chosen)
                case .newBox:
                    _ = try await InventoryAPI.createBox(
                        household: household.id, title: name, description: description, categories: chosen, place: place)
                case .editBox(let box):
                    try await InventoryAPI.updateBox(box, title: name, description: description, categories: chosen)
                }
                session.touch()
                onChange()
                // The reminder comes first when this took the last number; it closes the sheet.
                if isNew, await LocalStore.shared.status.isOutOfNumbers {
                    numbersUsedUp = true
                } else {
                    dismiss()
                }
            } catch OfflineError.outOfNumbers {
                failure = NumbersMessage.usedUp
                isBusy = false
            } catch {
                failure = String(localized: "Das konnte nicht gespeichert werden.")
                isBusy = false
            }
        }
    }
}

/// Changes an item's name, note, categories and product code.
struct ItemEditView: View {
    let item: Item
    let onChange: () -> Void

    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var description = ""
    @State private var barcode = ""
    @State private var categories: Set<String> = []
    @State private var tags: Set<String> = []
    @State private var hideWhenEmpty = false
    @State private var isScanning = false
    @State private var isBusy = false
    @State private var failure: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $title)
                    TextField("Notiz (optional)", text: $description, axis: .vertical).lineLimit(1...4)
                }
                .surfaceRows()
                Section {
                    PhotoEditor(itemId: item.id)
                } header: {
                    Text("Fotos")
                } footer: {
                    Text("Tippe ein Foto an, um es zu verschieben oder zu löschen. Das erste Foto steht vorn.")
                }
                .surfaceRows()
                Section("Produktcode") {
                    HStack {
                        TextField("Kein Produktcode", text: $barcode).autocorrectionDisabled()
                        Button("Scannen", systemImage: "barcode.viewfinder") { isScanning = true }
                            .labelStyle(.iconOnly)
                    }
                }
                .surfaceRows()
                Section("Kategorien") {
                    CategoryChips(selection: $categories)
                }
                .surfaceRows()
                Section {
                    TagChips(selection: $tags)
                } header: {
                    Text("Schlagworte")
                } footer: {
                    Text("Frei wählbare Stichworte quer zu den Kategorien, etwa „Winter“ oder „Camping“. Die Suche findet Gegenstände auch darüber.")
                }
                .surfaceRows()
                Section {
                    Picker("Wenn aufgebraucht", selection: $hideWhenEmpty) {
                        Text("Als leer anzeigen").tag(false)
                        Text("Aus den Listen nehmen").tag(true)
                    }
                    .accessibilityIdentifier("item-when-empty")
                } footer: {
                    Text(hideWhenEmpty
                        ? "Ist das letzte Stück weg, verschwindet der Gegenstand aus den Listen. Du findest ihn in den Haushaltseinstellungen wieder; Auffüllen holt ihn zurück."
                        : "Ist das letzte Stück weg, bleibt der Gegenstand als leer an seinem Platz, bis du ihn auffüllst.")
                }
                .surfaceRows()
            }
            .paperBackground()
            .navigationTitle("Gegenstand bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern", systemImage: "checkmark", action: save)
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || isBusy)
                        .accessibilityIdentifier("item-save")
                }
            }
        }
        .onAppear {
            title = item.title
            description = item.description
            barcode = item.externalBarcode
            categories = Set(item.categories)
            tags = Set(item.tags)
            hideWhenEmpty = item.hideWhenEmpty
        }
        .sheet(isPresented: $isScanning) {
            ScanSheet(title: String(localized: "Produktcode scannen")) { text in
                barcode = text
                return true
            }
        }
        .failureAlert($failure)
    }

    private func save() {
        isBusy = true
        Task {
            do {
                try await InventoryAPI.updateItem(
                    item, title: title.trimmingCharacters(in: .whitespaces), description: description,
                    categories: categories.sorted(), tags: tags.sorted(),
                    externalBarcode: barcode.trimmingCharacters(in: .whitespaces), hideWhenEmpty: hideWhenEmpty)
                session.touch()
                onChange()
                dismiss()
            } catch {
                failure = String(localized: "Das konnte nicht gespeichert werden.")
                isBusy = false
            }
        }
    }
}
