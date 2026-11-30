import SwiftUI

/// One item: its photos, how many are where, its properties and what happened to it.
struct ItemView: View {
    let itemId: String

    @Environment(Session.self) private var session
    @Environment(Navigator.self) private var navigator

    @State private var item: Item?
    @State private var locations: [ItemLocation] = []
    @State private var removals: [ActiveRemoval] = []
    @State private var values: [ItemFieldValue] = []
    @State private var suggested: [FieldDefinition] = []
    @State private var history: [HistoryEntry] = []
    @State private var photos: [ItemPhoto] = []
    @State private var loadFailed = false

    @State private var stockSheet: StockSheet?
    @State private var fieldSheet: FieldSheet.Mode?
    @State private var isPrinting = false
    @State private var isEditing = false
    @State private var isAddingPhoto = false
    @State private var isRefilling = false
    @State private var isCorrecting = false
    @State private var amountText = ""
    @State private var confirmDelete = false
    @State private var photoToDelete: ItemPhoto?
    @State private var failure: String?

    private var out: Int { removals.reduce(0) { $0 + $1.quantityOut } }

    var body: some View {
        Group {
            if let item {
                content(item)
            } else if loadFailed {
                ContentUnavailableView {
                    Label("Der Gegenstand konnte nicht geladen werden", systemImage: "exclamationmark.triangle")
                } actions: {
                    Button("Erneut versuchen") { Task { await load() } }
                }
            } else {
                ProgressView()
            }
        }
        .paperScreen()
        .navigationTitle(item?.title ?? "")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            if let item {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Etikett drucken", systemImage: "printer") { isPrinting = true }
                    Menu("Mehr", systemImage: "ellipsis") {
                        Button("Bearbeiten", systemImage: "pencil") { isEditing = true }
                        Button("Foto hinzufügen", systemImage: "camera") { isAddingPhoto = true }
                        Button("Anzahl korrigieren", systemImage: "slider.horizontal.3") {
                            amountText = String(item.quantity)
                            isCorrecting = true
                        }
                        Divider()
                        Button("Löschen", systemImage: "trash", role: .destructive) { confirmDelete = true }
                    }
                }
                ToolbarSpacer(.flexible, placement: .bottomBar)
                ToolbarItem(placement: .bottomBar) {
                    Button("Verschieben") { stockSheet = .move(item, max: max(item.quantity - out, 1)) }
                        .accessibilityIdentifier("item-move")
                }
                ToolbarSpacer(.fixed, placement: .bottomBar)
                ToolbarItem(placement: .bottomBar) {
                    if item.quantity == 0 {
                        Button {
                            amountText = ""
                            isRefilling = true
                        } label: {
                            BarLabel("Auffüllen", systemImage: "plus")
                        }
                        .buttonStyle(.glassProminent)
                    } else if out >= item.quantity {
                        Button {
                            stockSheet = .putBack(item, removals, writeOff: false)
                        } label: {
                            BarLabel("Zurücklegen", systemImage: "arrow.uturn.backward")
                        }
                        .buttonStyle(.glassProminent)
                    } else {
                        Button { stockSheet = .takeOut(item, nil) } label: {
                            BarLabel("Entnehmen", systemImage: Symbol.out)
                        }
                        .buttonStyle(.glassProminent)
                        .accessibilityIdentifier("item-takeout")
                    }
                }
            }
        }
        .task(id: session.revision) { await load() }
        .stockSheets($stockSheet, session: session) { Task { await load() } }
        .sheet(item: $fieldSheet) { mode in
            if let item {
                FieldSheet(item: item, mode: mode, usedFieldIDs: Set(values.map(\.field.id))) {
                    Task { await load() }
                }
            }
        }
        .sheet(isPresented: $isPrinting) {
            if let item {
                PrintSheet(content: LabelContent(data: item.entityCode.text, code: item.code, title: item.title), isItem: true)
            }
        }
        .sheet(isPresented: $isEditing) {
            if let item { ItemEditView(item: item) { Task { await load() } } }
        }
        .sheet(isPresented: $isAddingPhoto) {
            PhotoSourceSheet { data in
                guard let item else { return }
                Task {
                    do {
                        try await InventoryAPI.addPhoto(item: item.id, jpeg: data)
                        await load()
                    } catch {
                        failure = String(localized: "Das Foto konnte nicht hochgeladen werden.")
                    }
                }
            }
        }
        .alert("Auffüllen", isPresented: $isRefilling) {
            TextField("Anzahl", text: $amountText).keyboardType(.numberPad)
            Button("Hinzufügen") { changeStock(by: Int(amountText) ?? 0) }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Wie viele Stück kommen dazu?")
        }
        .alert("Anzahl korrigieren", isPresented: $isCorrecting) {
            TextField("Anzahl", text: $amountText).keyboardType(.numberPad)
            Button("Speichern") {
                if let target = Int(amountText), let item { changeStock(by: target - item.quantity) }
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Wie viele Stück sind es wirklich?")
        }
        .confirmationDialog("Gegenstand löschen?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Löschen", role: .destructive, action: delete)
        } message: {
            Text("Der Gegenstand verschwindet mit seinem Verlauf und seinen Fotos.")
        }
        .confirmationDialog(
            "Foto löschen?", isPresented: Binding(get: { photoToDelete != nil }, set: { if !$0 { photoToDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("Löschen", role: .destructive) {
                guard let photo = photoToDelete else { return }
                Task {
                    try? await InventoryAPI.deletePhoto(photo)
                    await load()
                }
            }
        }
        .failureAlert($failure)
    }

    @ViewBuilder
    private func content(_ item: Item) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if !photos.isEmpty {
                    ScrollView(.horizontal) {
                        HStack(spacing: 10) {
                            ForEach(photos) { photo in
                                AsyncImage(url: photo.url) { image in
                                    image.resizable().scaledToFill()
                                } placeholder: {
                                    Color.sunken
                                }
                                .frame(width: photos.count == 1 ? 340 : 220, height: 220)
                                .clipShape(.card)
                                .contextMenu {
                                    Button("Foto löschen", systemImage: "trash", role: .destructive) { photoToDelete = photo }
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    .scrollIndicators(.hidden)
                    .padding(.horizontal, -16)
                }

                // The name is the title of the page; below it the code and what the item is filed under.
                FlowLayout(spacing: 6) {
                    CodeBadge(code: item.code, large: true)
                    ForEach(item.categories + item.tags, id: \.self) { name in
                        Text(name).font(.subheadline.weight(.medium)).foregroundStyle(.inkMuted)
                            .padding(.horizontal, 11).padding(.vertical, 4)
                            .background(.well, in: .capsule)
                    }
                }
                if !item.description.isEmpty {
                    Text(item.description).font(.subheadline).foregroundStyle(.inkMuted)
                }
                if item.hasLeftTheLists {
                    ConsequenceNote(text: String(localized: "Aufgebraucht und nicht mehr in den Listen. Auffüllen holt den Gegenstand zurück."))
                        .accessibilityIdentifier("item-left-lists")
                }

                StockCard(
                    total: item.quantity, out: out, locations: locations, removals: removals,
                    onRefill: {
                        amountText = ""
                        isRefilling = true
                    },
                    onReturn: { stockSheet = .putBack(item, removals, writeOff: false) },
                    onOpen: { navigator.open($0) })

                HStack {
                    Text("Eigenschaften").sectionHeadingStyle()
                    Spacer()
                    Button("Hinzufügen", systemImage: "plus") { fieldSheet = .add(preselect: nil) }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                        .controlSize(.small)
                        .accessibilityIdentifier("field-add")
                }
                .padding(.top, 8)
                FieldsCard(values: values, suggested: suggested) { value in
                    fieldSheet = .edit(value)
                } onFill: { field in
                    fieldSheet = .add(preselect: field)
                }

                SectionTitle("Verlauf").padding(.top, 8)
                HistoryCard(entries: history)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        .refreshable { await load() }
    }

    private func load() async {
        do {
            let loaded = try await InventoryAPI.item(itemId)
            async let locations = InventoryAPI.locations(item: itemId)
            async let removals = StockAPI.activeRemovals(item: itemId)
            self.locations = try await locations
            self.removals = try await removals
            item = loaded
            loadFailed = false
        } catch {
            if item == nil { loadFailed = true }
            return
        }
        // Extras: the page shows without any of them.
        values = (try? await FieldsAPI.values(item: itemId)) ?? []
        let used = Set(values.map(\.field.id))
        suggested = ((try? await FieldsAPI.categoryFields(item: itemId)) ?? []).filter { !used.contains($0.id) }
        history = (try? await StockAPI.history(item: itemId)) ?? []
        photos = (try? await InventoryAPI.photos(item: itemId)) ?? []
    }

    private func changeStock(by amount: Int) {
        guard amount != 0 else { return }
        Task {
            do {
                try await InventoryAPI.addStock(item: itemId, by: amount)
                session.touch()
                await load()
            } catch {
                failure = String(localized: "Die Anzahl konnte nicht geändert werden.")
            }
        }
    }

    private func delete() {
        Task {
            do {
                try await InventoryAPI.deleteItem(itemId)
                session.touch()
                navigator.pop()
            } catch {
                failure = String(localized: "Der Gegenstand konnte nicht gelöscht werden.")
            }
        }
    }
}

/// The stock of an item at a glance: how many are in place out of how many, a bar that shows
/// the share that is out, and where the pieces are.
struct StockCard: View {
    let total: Int
    let out: Int
    let locations: [ItemLocation]
    let removals: [ActiveRemoval]
    let onRefill: () -> Void
    let onReturn: () -> Void
    let onOpen: (Route) -> Void

    private var inPlace: Int { max(0, total - out) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(inPlace)").brandFont(size: 40, relativeTo: .largeTitle).foregroundStyle(.ink)
                Text(total == 0 ? String(localized: "Aufgebraucht") : String(localized: "von \(total) am Platz"))
                    .foregroundStyle(.inkMuted)
                    .accessibilityIdentifier("stock-summary")
                Spacer()
                Button("Auffüllen", action: onRefill)
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
            }
            if total > 0 {
                bar.frame(height: 10)
                    .accessibilityElement()
                    .accessibilityLabel("\(inPlace) am Platz, \(out) unterwegs")
            }
            VStack(spacing: 0) {
                ForEach(locations) { location in
                    let outHere = removals
                        .filter { $0.fromCabinetId == location.cabinetId && $0.fromBoxId == location.boxId }
                        .reduce(0) { $0 + $1.quantityOut }
                    placeRow(
                        color: .accent, label: location.placeTitle ?? String(localized: "Ohne festen Ort"),
                        detail: location.placeCode, amount: max(0, location.quantity - outHere), amountColor: .ink,
                        action: location.boxId.map { id in { onOpen(.box(id)) } }
                            ?? location.cabinetId.map { id in { onOpen(.cabinet(id)) } })
                }
                if out > 0 {
                    placeRow(color: .out, label: String(localized: "Unterwegs"), detail: nil, amount: out,
                             amountColor: .out, action: onReturn)
                        .accessibilityIdentifier("stock-out-row")
                }
            }
        }
        .padding(16)
        .surface()
    }

    /// One segment per piece while they stay readable, two shares otherwise.
    private var bar: some View {
        GeometryReader { geometry in
            let segments: [(weight: Int, color: Color)] = total <= 12
                ? (0..<total).map { (1, $0 < inPlace ? Color.accent : Color.out) }
                : [(inPlace, Color.accent), (out, Color.out)].filter { $0.0 > 0 }
            let gaps = CGFloat(max(segments.count - 1, 0)) * 4
            let unit = (geometry.size.width - gaps) / CGFloat(max(segments.reduce(0) { $0 + $1.weight }, 1))
            HStack(spacing: 4) {
                ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                    RoundedRectangle(cornerRadius: 3).fill(segment.color)
                        .frame(width: max(unit * CGFloat(segment.weight), 2))
                }
            }
        }
    }

    private func placeRow(
        color: Color, label: String, detail: String?, amount: Int, amountColor: Color, action: (() -> Void)?
    ) -> some View {
        Button {
            action?()
        } label: {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 10, height: 10)
                Text(label).foregroundStyle(.ink).lineLimit(1)
                if let detail { Text(detail).foregroundStyle(.inkMuted) }
                Spacer()
                Text("\(amount)").font(.body.weight(.semibold)).foregroundStyle(amountColor)
                if action != nil { Image(systemName: "chevron.right").font(.caption).foregroundStyle(.inkMuted) }
            }
            .frame(minHeight: 40)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(action == nil)
    }
}

/// The free properties of an item, plus the ones its categories ask for that have no value yet.
struct FieldsCard: View {
    let values: [ItemFieldValue]
    let suggested: [FieldDefinition]
    let onEdit: (ItemFieldValue) -> Void
    let onFill: (FieldDefinition) -> Void

    var body: some View {
        if values.isEmpty, suggested.isEmpty {
            Text("Noch keine Eigenschaften. Füge z. B. Haltbarkeit oder Volumen hinzu.")
                .font(.subheadline).foregroundStyle(.inkMuted)
        } else {
            VStack(spacing: 0) {
                ForEach(Array(values.enumerated()), id: \.element.id) { index, value in
                    if index > 0 { Divider().padding(.leading, 16) }
                    row(value.field.name, Self.display(value), color: .ink) { onEdit(value) }
                }
                ForEach(suggested) { field in
                    if !values.isEmpty || field.id != suggested.first?.id { Divider().padding(.leading, 16) }
                    row(field.name, String(localized: "hinzufügen"), color: .accent) { onFill(field) }
                }
            }
            .surface()
        }
    }

    static func display(_ value: ItemFieldValue) -> String {
        switch value.field.kind {
        case .text: value.text ?? ""
        case .number: value.field.unit.isEmpty ? value.numberText : "\(value.numberText) \(value.field.unit)"
        case .date: value.date?.formatted(date: .numeric, time: .omitted) ?? ""
        case .boolean: value.boolean == true ? String(localized: "Ja") : String(localized: "Nein")
        }
    }

    private func row(_ name: String, _ value: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(name).foregroundStyle(.inkMuted)
                Spacer()
                Text(value).font(.body.weight(.semibold)).foregroundStyle(color).multilineTextAlignment(.trailing)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 48)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// What happened to an item, newest first.
struct HistoryCard: View {
    let entries: [HistoryEntry]

    var body: some View {
        if entries.isEmpty {
            Text("Noch keine Bewegungen.").font(.subheadline).foregroundStyle(.inkMuted)
        } else {
            VStack(spacing: 0) {
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                    if index > 0 { Divider().padding(.leading, 72) }
                    HStack(spacing: 12) {
                        Text(amount(entry)).font(.body.weight(.semibold)).foregroundStyle(color(entry))
                            .frame(width: 44, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) {
                            Text([text(entry), entry.note].filter { !$0.isEmpty }.joined(separator: " · "))
                                .foregroundStyle(.ink)
                            Text(entry.at, format: .dateTime.day().month().year())
                                .font(.caption).foregroundStyle(.inkMuted)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                }
            }
            .surface()
        }
    }

    private func amount(_ entry: HistoryEntry) -> String {
        switch entry.kind {
        case .takenOut: "\(entry.quantity)"
        case .returned: "+\(entry.quantity)"
        case .gone: "−\(entry.quantity)"
        }
    }

    private func color(_ entry: HistoryEntry) -> Color {
        switch entry.kind {
        case .takenOut: .out
        case .returned: .herb
        case .gone: .inkMuted
        }
    }

    private func text(_ entry: HistoryEntry) -> String {
        switch entry.kind {
        case .takenOut: String(localized: "entnommen, kommt zurück")
        case .returned: String(localized: "zurückgelegt")
        case .gone: entry.reason?.label ?? String(localized: "entnommen")
        }
    }
}

/// Adds a property to an item or changes one it has.
///
/// Properties the household already uses are offered as chips, so the same thing is not defined
/// twice under different names; a few common ones are offered from the start.
struct FieldSheet: View {
    enum Mode: Identifiable {
        case add(preselect: FieldDefinition?)
        case edit(ItemFieldValue)

        var id: String {
            switch self {
            case .add(let field): "add-\(field?.id ?? "")"
            case .edit(let value): "edit-\(value.field.id)"
            }
        }
    }

    /// A property offered before the household has defined it.
    private struct Preset: Hashable {
        let name: String
        let kind: FieldKind
        var unit = ""
        var role: String?
    }

    private enum Choice: Hashable {
        case existing(FieldDefinition)
        case preset(Preset)
        case new
    }

    let item: Item
    let mode: Mode
    let usedFieldIDs: Set<String>
    let onChange: () -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var definitions: [FieldDefinition] = []
    @State private var choice: Choice?
    @State private var newName = ""
    @State private var newKind: FieldKind = .text
    @State private var newUnit = ""
    @State private var isExpiry = false
    @State private var text = ""
    @State private var date = Date.now
    @State private var flag = true
    @State private var askForCategory = false
    @State private var isBusy = false
    @State private var message: String?

    private var existing: ItemFieldValue? {
        if case .edit(let value) = mode { value } else { nil }
    }

    private var kind: FieldKind {
        switch choice {
        case .existing(let field): field.kind
        case .preset(let preset): preset.kind
        case .new, nil: newKind
        }
    }

    private var unit: String {
        switch choice {
        case .existing(let field): field.unit
        case .preset(let preset): preset.unit
        case .new, nil: newUnit
        }
    }

    private var presets: [Preset] {
        let taken = Set(definitions.map { $0.name.lowercased() })
        return [
            Preset(name: String(localized: "Haltbar bis"), kind: .date, role: FieldDefinition.expiryRole),
            Preset(name: String(localized: "Volumen"), kind: .number, unit: "ml"),
            Preset(name: String(localized: "Gewicht"), kind: .number, unit: "g"),
            Preset(name: String(localized: "Seriennummer"), kind: .text),
        ].filter { !taken.contains($0.name.lowercased()) }
    }

    var body: some View {
        FittedSheet {
            VStack(alignment: .leading, spacing: 16) {
                SheetHeader(
                    title: existing?.field.name ?? String(localized: "Eigenschaft hinzufügen"),
                    subtitle: String(localized: "für \(item.title)"))

                if existing == nil {
                    FlowLayout(spacing: 8) {
                        ForEach(definitions.filter { !usedFieldIDs.contains($0.id) }) { field in
                            Button(field.name) { choice = .existing(field) }
                                .buttonStyle(ChipButtonStyle(isOn: choice == .existing(field)))
                        }
                        ForEach(presets, id: \.self) { preset in
                            Button(preset.name) { choice = .preset(preset) }
                                .buttonStyle(ChipButtonStyle(isOn: choice == .preset(preset)))
                                .accessibilityIdentifier("field-preset-\(preset.name)")
                        }
                        Button("Neue Eigenschaft", systemImage: "plus") { choice = .new }
                            .buttonStyle(ChipButtonStyle(isOn: choice == .new))
                    }
                }

                if choice == .new {
                    TextField("Name der Eigenschaft", text: $newName).fieldStyle()
                    Picker("Art", selection: $newKind) {
                        Text("Text").tag(FieldKind.text)
                        Text("Zahl").tag(FieldKind.number)
                        Text("Datum").tag(FieldKind.date)
                        Text("Ja/Nein").tag(FieldKind.boolean)
                    }
                    .pickerStyle(.segmented)
                    if newKind == .date {
                        Toggle("Das ist ein Haltbarkeitsdatum", isOn: $isExpiry)
                    }
                }

                if choice != nil {
                    valueInput
                    if existing == nil, !item.categories.isEmpty {
                        Toggle("Bei allen Gegenständen in „\(item.categories.joined(separator: ", "))“ abfragen",
                               isOn: $askForCategory)
                            .font(.subheadline)
                    }
                }

                if let message {
                    Text(message).font(.subheadline).foregroundStyle(.danger)
                }

                Button("Speichern", action: save)
                    .buttonStyle(.primary)
                    .disabled(choice == nil || isBusy)
                    .accessibilityIdentifier("field-save")
                if existing != nil {
                    Button("Eigenschaft entfernen", role: .destructive, action: remove)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .disabled(isBusy)
                }
            }
        }
        .task {
            if let existing {
                choice = .existing(existing.field)
                text = existing.text ?? existing.numberText
                date = existing.date ?? .now
                flag = existing.boolean ?? true
            } else {
                definitions = (try? await FieldsAPI.definitions(household: item.householdId)) ?? []
                if case .add(let preselect?) = mode { choice = .existing(preselect) }
            }
        }
    }

    @ViewBuilder private var valueInput: some View {
        let label = existing?.field.name ?? {
            switch choice {
            case .existing(let field): field.name
            case .preset(let preset): preset.name
            default: String(localized: "Wert")
            }
        }()
        switch kind {
        case .text:
            TextField(label, text: $text).accessibilityIdentifier("field-value").fieldStyle()
        case .number:
            HStack {
                TextField(label, text: $text).keyboardType(.decimalPad).accessibilityIdentifier("field-value")
                if choice == .new {
                    Divider().frame(height: 24)
                    TextField("Einheit", text: $newUnit).frame(width: 80).textInputAutocapitalization(.never)
                } else if !unit.isEmpty {
                    Text(unit).foregroundStyle(.inkMuted)
                }
            }
            .fieldStyle()
        case .date:
            DatePicker(label, selection: $date, displayedComponents: .date).fieldStyle()
        case .boolean:
            Toggle(label, isOn: $flag).fieldStyle()
        }
    }

    private var input: FieldInput {
        switch kind {
        case .text: .text(text)
        case .number: .number(text)
        case .date: .date(date)
        case .boolean: .boolean(flag)
        }
    }

    private func save() {
        guard let value = input.value else {
            message = String(localized: "Bitte einen gültigen Wert eingeben.")
            return
        }
        if choice == .new, newName.trimmingCharacters(in: .whitespaces).isEmpty {
            message = String(localized: "Bitte einen Namen eingeben.")
            return
        }
        isBusy = true
        message = nil
        Task {
            do {
                let field: FieldDefinition
                switch choice {
                case .existing(let chosen):
                    field = chosen
                case .preset(let preset):
                    field = try await FieldsAPI.createDefinition(
                        household: item.householdId, name: preset.name, kind: preset.kind, unit: preset.unit, role: preset.role)
                case .new, nil:
                    field = try await FieldsAPI.createDefinition(
                        household: item.householdId, name: newName, kind: newKind,
                        unit: newKind == .number ? newUnit : "",
                        role: newKind == .date && isExpiry ? FieldDefinition.expiryRole : nil)
                }
                try await FieldsAPI.set(item: item.id, field: field.id, to: value)
                if askForCategory {
                    try await FieldsAPI.link(field: field.id, toCategories: item.categories)
                }
                onChange()
                dismiss()
            } catch {
                message = String(localized: "Die Eigenschaft konnte nicht gespeichert werden.")
                isBusy = false
            }
        }
    }

    private func remove() {
        guard let existing else { return }
        isBusy = true
        Task {
            do {
                try await FieldsAPI.remove(item: item.id, field: existing.field.id)
                onChange()
                dismiss()
            } catch {
                message = String(localized: "Die Eigenschaft konnte nicht gespeichert werden.")
                isBusy = false
            }
        }
    }
}
