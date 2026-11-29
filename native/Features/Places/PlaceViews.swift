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
                        .frame(width: 44, height: 44)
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

/// The plus of a screen: its choices open in a small menu right at the button.
struct AddMenu: View {
    let entries: [MenuEntry]
    @State private var isOpen = false

    var body: some View {
        Button {
            isOpen = true
        } label: {
            Image(systemName: "plus").font(.title3.weight(.semibold))
                .frame(width: 54, height: 54)
                .foregroundStyle(.ink)
                .background(.surface, in: .tile)
                .overlay { RoundedRectangle.tile.strokeBorder(.line) }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Hinzufügen")
        .accessibilityIdentifier("add-button")
        .menuPopover(isPresented: $isOpen, entries: entries)
    }
}

/// The contents of a place as one list: boxes first, then items.
struct ContentsList: View {
    let boxes: [Box]
    let items: [Item]
    let place: Place
    let snapshot: OutSnapshot
    let onAction: (StockSheet) -> Void
    let onPrintItem: (Item) -> Void

    var body: some View {
        SectionTitle("Inhalt")
        if boxes.isEmpty, items.isEmpty {
            Text("Hier liegt noch nichts.").font(.subheadline).foregroundStyle(.inkMuted).padding(.horizontal, 4)
        } else {
            Text(summary).font(.subheadline).foregroundStyle(.inkMuted).padding(.horizontal, 4)
        }
        ForEach(boxes) { box in
            NavigationLink(value: Route.box(box.id)) { BoxRow(box: box, snapshot: snapshot) }
                .buttonStyle(.plain)
                .contextMenu {
                    Button("Verschieben", systemImage: "arrow.right") { onAction(.moveBox(box)) }
                }
        }
        ForEach(items) { item in
            NavigationLink(value: Route.item(item.id)) {
                ItemRow(item: item, place: place, snapshot: snapshot, onAction: onAction)
            }
            .buttonStyle(.plain)
            .contextMenu {
                Button("Verschieben", systemImage: "arrow.right") {
                    onAction(.move(item, max: max((item.placeQuantity ?? item.quantity) - snapshot.out(item: item.id, from: place), 1)))
                }
                Button("Etikett drucken", systemImage: "printer") { onPrintItem(item) }
            }
        }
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
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            Image(systemName: Symbol.cabinet).font(.title2).foregroundStyle(.inkMuted)
                                .frame(width: 52, height: 52).background(.sunken, in: .tile)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(cabinet.title).contentTitleStyle()
                                HStack(spacing: 8) {
                                    CodeBadge(code: cabinet.code)
                                    if !cabinet.location.isEmpty {
                                        Label(cabinet.location, systemImage: "mappin").font(.subheadline).foregroundStyle(.inkMuted)
                                    }
                                }
                            }
                        }
                        if !cabinet.description.isEmpty {
                            Text(cabinet.description).font(.subheadline).foregroundStyle(.inkMuted)
                        }
                        ContentsList(
                            boxes: boxes, items: items, place: Place(cabinetId: cabinetId), snapshot: snapshot,
                            onAction: { stockSheet = $0 },
                            onPrintItem: { item in
                                printingItem = true
                                printing = LabelContent(data: item.entityCode.text, code: item.code, title: item.title)
                            })
                    }
                    .padding(16)
                }
                .refreshable { await load() }
                .safeAreaInset(edge: .bottom) {
                    BottomBar {
                        AddMenu(entries: [
                            MenuEntry("add-items", String(localized: "Gegenstände hinzufügen"), symbol: Symbol.item) { isQuickAdding = true },
                            MenuEntry("add-box", String(localized: "Kiste anlegen"), symbol: Symbol.box) { form = .newBox(Place(cabinetId: cabinetId)) },
                        ])
                        Spacer()
                    }
                }
            } else if loadFailed {
                ContentUnavailableView("Der Schrank konnte nicht geladen werden", systemImage: "exclamationmark.triangle")
            } else {
                ProgressView()
            }
        }
        .paperScreen()
        .navigationTitle(cabinet?.title ?? "")
        .navigationBarTitleDisplayMode(.inline)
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
            }
        }
        .task(id: session.revision) { await load() }
        .stockSheets($stockSheet, session: session) { Task { await load() } }
        .sheet(item: $printing) { PrintSheet(content: $0, isItem: printingItem) }
        .sheet(isPresented: $isQuickAdding) {
            QuickAddSheet(place: Place(cabinetId: cabinetId), placeName: cabinet?.title) { Task { await load() } }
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
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            Image(systemName: Symbol.box).font(.title2).foregroundStyle(.inkMuted)
                                .frame(width: 52, height: 52).background(.sunken, in: .tile)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(box.title).contentTitleStyle()
                                HStack(spacing: 8) {
                                    CodeBadge(code: box.code)
                                    if removal != nil {
                                        Label("unterwegs", systemImage: Symbol.out).font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.out)
                                    }
                                }
                            }
                        }
                        // Where the box stands: tap to go there.
                        Button {
                            if let parent { navigator.open(parent.route) } else { stockSheet = .moveBox(box) }
                        } label: {
                            HStack {
                                Image(systemName: "mappin.and.ellipse")
                                Text(parent.map { "\($0.code) · \($0.title)" } ?? String(localized: "Ohne festen Ort"))
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption)
                            }
                            .foregroundStyle(.ink)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                            .background(.sunken, in: .field)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("box-place")
                        if !box.description.isEmpty {
                            Text(box.description).font(.subheadline).foregroundStyle(.inkMuted)
                        }
                        ContentsList(
                            boxes: boxes, items: items, place: Place(boxId: boxId), snapshot: snapshot,
                            onAction: { stockSheet = $0 },
                            onPrintItem: { item in
                                printingItem = true
                                printing = LabelContent(data: item.entityCode.text, code: item.code, title: item.title)
                            })
                    }
                    .padding(16)
                }
                .refreshable { await load() }
                .safeAreaInset(edge: .bottom) {
                    BottomBar {
                        AddMenu(entries: [
                            MenuEntry("add-items", String(localized: "Gegenstände hinzufügen"), symbol: Symbol.item) { isQuickAdding = true },
                            MenuEntry("add-box", String(localized: "Kiste anlegen"), symbol: Symbol.box) { form = .newBox(Place(boxId: boxId)) },
                        ])
                        Button("Verschieben") { stockSheet = .moveBox(box) }
                            .buttonStyle(.secondary)
                            .accessibilityIdentifier("box-move")
                        if removal == nil {
                            Button("Entnehmen", systemImage: "tray.and.arrow.up") { confirmTakeOut = true }
                                .buttonStyle(.primary)
                        } else {
                            Button("Zurückstellen", systemImage: "arrow.uturn.backward", action: putBack)
                                .buttonStyle(.primary)
                        }
                    }
                }
            } else if loadFailed {
                ContentUnavailableView("Die Kiste konnte nicht geladen werden", systemImage: "exclamationmark.triangle")
            } else {
                ProgressView()
            }
        }
        .paperScreen()
        .navigationTitle(box?.title ?? "")
        .navigationBarTitleDisplayMode(.inline)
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
                parent = (cabinet.title, cabinet.code, .cabinet(cabinet.id))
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

/// Creates or changes a cabinet or a box: a name, and what else is worth knowing.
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
    @State private var description = ""
    @State private var categories: Set<String> = []
    @State private var isBusy = false
    @State private var failure: String?
    @FocusState private var titleFocused: Bool

    private var heading: String {
        switch mode {
        case .newCabinet: String(localized: "Neuer Schrank")
        case .editCabinet: String(localized: "Schrank bearbeiten")
        case .newBox: String(localized: "Neue Kiste")
        case .editBox: String(localized: "Kiste bearbeiten")
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $title)
                        .focused($titleFocused)
                        .accessibilityIdentifier("place-name")
                    if mode.isCabinet {
                        TextField("Wo steht er? (optional)", text: $location)
                    }
                    TextField("Beschreibung (optional)", text: $description, axis: .vertical).lineLimit(1...4)
                }
                .surfaceRows()
                if !session.categories.isEmpty {
                    Section("Kategorien") {
                        FlowLayout(spacing: 8) {
                            ForEach(session.categories) { entry in
                                Button(entry.name) {
                                    if !categories.insert(entry.name).inserted { categories.remove(entry.name) }
                                }
                                .buttonStyle(ChipButtonStyle(isOn: categories.contains(entry.name)))
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .surfaceRows()
                }
            }
            .paperBackground()
            .navigationTitle(heading)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern", action: save)
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || isBusy)
                        .accessibilityIdentifier("place-save")
                }
            }
        }
        .onAppear {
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
            default:
                titleFocused = true
            }
        }
        .failureAlert($failure)
    }

    private func save() {
        guard let household = session.household else { return }
        let name = title.trimmingCharacters(in: .whitespaces)
        let chosen = categories.sorted()
        isBusy = true
        Task {
            do {
                switch mode {
                case .newCabinet:
                    _ = try await InventoryAPI.createCabinet(
                        household: household.id, title: name, description: description, location: location, categories: chosen)
                case .editCabinet(let cabinet):
                    try await InventoryAPI.updateCabinet(
                        cabinet, title: name, description: description, location: location, categories: chosen)
                case .newBox(let place):
                    _ = try await InventoryAPI.createBox(
                        household: household.id, title: name, description: description, categories: chosen, place: place)
                case .editBox(let box):
                    try await InventoryAPI.updateBox(box, title: name, description: description, categories: chosen)
                }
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
                Section("Produktcode") {
                    HStack {
                        TextField("Kein Produktcode", text: $barcode).autocorrectionDisabled()
                        Button("Scannen", systemImage: "barcode.viewfinder") { isScanning = true }
                            .labelStyle(.iconOnly)
                    }
                }
                .surfaceRows()
                if !session.categories.isEmpty {
                    Section("Kategorien") {
                        FlowLayout(spacing: 8) {
                            ForEach(session.categories) { entry in
                                Button(entry.name) {
                                    if !categories.insert(entry.name).inserted { categories.remove(entry.name) }
                                }
                                .buttonStyle(ChipButtonStyle(isOn: categories.contains(entry.name)))
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .surfaceRows()
                }
            }
            .paperBackground()
            .navigationTitle("Gegenstand bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern", action: save)
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || isBusy)
                }
            }
        }
        .onAppear {
            title = item.title
            description = item.description
            barcode = item.externalBarcode
            categories = Set(item.categories)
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
                    categories: categories.sorted(), externalBarcode: barcode.trimmingCharacters(in: .whitespaces))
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
