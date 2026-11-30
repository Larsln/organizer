import SwiftUI

extension RemovalReason {
    var label: String {
        switch self {
        case .consumed: String(localized: "Verbraucht")
        case .gifted: String(localized: "Verschenkt")
        case .sold: String(localized: "Verkauft")
        case .disposed: String(localized: "Entsorgt")
        case .lost: String(localized: "Verloren")
        }
    }

    /// Whether the note asks for the person who got it.
    var asksForPerson: Bool { self == .gifted || self == .sold }
}

/// Takes pieces of an item out of their place.
///
/// One sheet covers both meanings of "taking something out": it comes back (the pieces are out
/// for a while, the stock stays) or it is gone (used up, given away, …; the stock goes down).
/// Before confirming, the sheet says in one sentence what will be true afterwards.
struct TakeOutSheet: View {
    let item: Item
    /// The place this was opened from, to pre-select the source.
    var source: Place?
    let onDone: () -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var locations: [ItemLocation] = []
    @State private var selected: ItemLocation?
    @State private var available = 0
    @State private var outTotal = 0
    @State private var quantity = 1
    @State private var comesBack = true
    @State private var reason: RemovalReason = .consumed
    @State private var note = ""
    @State private var hideAfter = false
    @State private var isLoading = true
    @State private var isBusy = false
    @State private var failure: String?

    private var total: Int { locations.reduce(0) { $0 + $1.quantity } }

    /// Whether this takes the last pieces for good, so nothing of the item is left.
    private var takesTheLast: Bool { !comesBack && available > 0 && total - quantity <= 0 }

    private var consequence: String {
        if available < 1 { return String(localized: "Hier ist gerade nichts zu entnehmen.") }
        if comesBack {
            let out = outTotal + quantity
            return String(localized: "Danach: \(total - out) am Platz, \(out) unterwegs. Der Bestand bleibt bei \(total).")
        }
        let left = total - quantity
        if left <= 0 {
            return hideAfter
                ? String(localized: "Das sind die letzten Stücke. Der Gegenstand verschwindet danach aus den Listen.")
                : String(localized: "Das sind die letzten Stücke. Der Gegenstand bleibt als leer an seinem Platz.")
        }
        return String(localized: "Der Bestand sinkt von \(total) auf \(left). Das taucht nicht unter „Unterwegs“ auf.")
    }

    var body: some View {
        FittedSheet {
            VStack(alignment: .leading, spacing: 18) {
                SheetHeader(
                    title: String(localized: "\(item.title) entnehmen"),
                    subtitle: isLoading ? " " : String(localized: "\(available) verfügbar in \(placeName(selected))"))

                if locations.count > 1 {
                    FlowLayout(spacing: 8) {
                        ForEach(locations) { location in
                            Button("\(placeName(location)) · \(location.quantity)") {
                                Task { await select(location) }
                            }
                            .buttonStyle(ChipButtonStyle(isOn: location.id == selected?.id))
                        }
                    }
                }

                QuantityPicker(
                    value: $quantity, range: 1...max(available, 1),
                    caption: String(localized: "von \(available)"))
                if available > 2 {
                    Button("Alle \(available)") { withAnimation(.snappy) { quantity = available } }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                        .frame(maxWidth: .infinity)
                        .disabled(quantity == available)
                }

                Picker("Art", selection: $comesBack) {
                    Text("Kommt zurück").tag(true)
                    Text("Ist weg").tag(false)
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("takeout-kind")

                if !comesBack {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Was ist damit passiert?").font(.subheadline.weight(.semibold)).foregroundStyle(.inkMuted)
                        ChipPicker(values: RemovalReason.allCases, selection: $reason) { $0.label }
                    }
                }

                TextField(
                    !comesBack && reason.asksForPerson ? "An wen? (optional)" : "Notiz (optional)", text: $note
                )
                .fieldStyle()

                if takesTheLast {
                    Toggle("Danach aus den Listen nehmen", isOn: $hideAfter)
                        .accessibilityIdentifier("takeout-hide")
                }

                ConsequenceNote(text: consequence, isOut: comesBack && available > 0)

                Button(action: submit) {
                    if isBusy { ProgressView().tint(.onAccent) } else {
                        Text(comesBack
                            ? String(localized: "\(quantity) entnehmen")
                            : String(localized: "\(quantity) als „\(reason.label)“ verbuchen"))
                    }
                }
                .buttonStyle(.primary)
                .disabled(isLoading || isBusy || available < 1)
                .accessibilityIdentifier("takeout-submit")
            }
        }
        .task { await load() }
        .onAppear { hideAfter = item.hideWhenEmpty }
        .failureAlert($failure)
    }

    private func placeName(_ location: ItemLocation?) -> String {
        location?.placeTitle ?? String(localized: "ohne festen Ort")
    }

    private func load() async {
        do {
            locations = try await InventoryAPI.locations(item: item.id)
            let wanted = source ?? Place(cabinetId: item.cabinetId, boxId: item.boxId)
            await select(locations.first { $0.isAt(cabinetId: wanted.cabinetId, boxId: wanted.boxId) } ?? locations.first)
        } catch {
            isLoading = false
        }
    }

    private func select(_ location: ItemLocation?) async {
        selected = location
        let removals = (try? await StockAPI.activeRemovals(item: item.id)) ?? []
        outTotal = removals.reduce(0) { $0 + $1.quantityOut }
        if let location {
            let outHere = removals
                .filter { $0.fromCabinetId == location.cabinetId && $0.fromBoxId == location.boxId }
                .reduce(0) { $0 + $1.quantityOut }
            available = max(0, location.quantity - outHere)
        } else {
            available = 0
        }
        quantity = min(max(quantity, 1), max(available, 1))
        isLoading = false
    }

    private func submit() {
        isBusy = true
        Task {
            do {
                if comesBack {
                    let place = selected.map { Place(cabinetId: $0.cabinetId, boxId: $0.boxId) } ?? .loose
                    try await StockAPI.takeOut(item: item, quantity: quantity, from: place, note: note)
                } else {
                    try await StockAPI.takeForGood(
                        item: item, quantity: quantity, at: selected, reason: reason, note: note,
                        hideWhenEmpty: takesTheLast ? hideAfter : nil)
                }
                onDone()
                dismiss()
            } catch {
                failure = String(localized: "Das Entnehmen hat nicht geklappt.")
                isBusy = false
            }
        }
    }
}

/// Puts pieces of an item back.
///
/// The usual case is one tap: back to where they came from. The two other cases sit below it:
/// put them somewhere else, or admit they will not come back and book them as gone.
struct ReturnSheet: View {
    let item: Item
    /// The open removals to close, each with pieces still out.
    let removals: [ActiveRemoval]
    var startWithWriteOff = false
    let onDone: () -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var quantity = 1
    @State private var writeOff = false
    @State private var reason: RemovalReason = .lost
    @State private var note = ""
    @State private var isBusy = false
    @State private var isChoosingPlace = false
    @State private var failure: String?

    private var out: Int { removals.reduce(0) { $0 + $1.quantityOut } }

    /// Where the pieces came from, if they all came from one place.
    private var origin: String? {
        let names = Set(removals.map(\.originTitle))
        return names.count == 1 ? names.first.flatMap { $0 } : nil
    }

    var body: some View {
        FittedSheet {
            VStack(alignment: .leading, spacing: 18) {
                SheetHeader(
                    title: String(localized: "\(item.title) zurücklegen"),
                    subtitle: String(localized: "\(out) unterwegs"))

                if out > 1 {
                    QuantityPicker(value: $quantity, range: 1...out, caption: String(localized: "von \(out)"))
                }

                if !writeOff {
                    Button(action: putBack) {
                        Label(origin.map { String(localized: "Zurück nach \($0)") }
                            ?? String(localized: "\(quantity) zurücklegen"), systemImage: "arrow.uturn.backward")
                    }
                    .buttonStyle(.primary)
                    .accessibilityIdentifier("return-submit")
                    Button("Woanders hinlegen") { isChoosingPlace = true }
                        .buttonStyle(.secondary)
                        .frame(maxWidth: .infinity)
                    Button("Als weg verbuchen") { withAnimation { writeOff = true } }
                        .frame(maxWidth: .infinity, minHeight: 44)
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Was ist damit passiert?").font(.subheadline.weight(.semibold)).foregroundStyle(.inkMuted)
                        ChipPicker(values: RemovalReason.allCases, selection: $reason) { $0.label }
                    }
                    TextField(reason.asksForPerson ? "An wen? (optional)" : "Notiz (optional)", text: $note)
                        .fieldStyle()
                    Button(String(localized: "\(quantity) als „\(reason.label)“ verbuchen"), action: bookAsGone)
                        .buttonStyle(.primary)
                    Button("Abbrechen") { withAnimation { writeOff = false } }
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
            }
            .disabled(isBusy)
        }
        .onAppear {
            quantity = max(out, 1)
            writeOff = startWithWriteOff
        }
        .sheet(isPresented: $isChoosingPlace) {
            let first = removals.first
            MoveSheet(
                subject: item.title, current: Place(cabinetId: first?.fromCabinetId, boxId: first?.fromBoxId)
            ) { target in
                putElsewhere(target.place)
            }
        }
        .failureAlert($failure)
    }

    private func run(_ action: @escaping () async throws -> Void) {
        isBusy = true
        Task {
            do {
                try await action()
                onDone()
                dismiss()
            } catch {
                failure = String(localized: "Zurücklegen hat nicht geklappt.")
                isBusy = false
            }
        }
    }

    private func putBack() {
        run { try await StockAPI.putBack(removals, quantity: quantity) }
    }

    private func putElsewhere(_ place: Place) {
        run { try await StockAPI.putBack(removals, quantity: quantity, to: place) }
    }

    private func bookAsGone() {
        run {
            try await StockAPI.writeOff(item: item, removals: removals, quantity: quantity, reason: reason, note: note)
        }
    }
}

/// Opening the take-out or put-back sheet for an item, depending on what is possible.
enum StockSheet: Identifiable {
    case takeOut(Item, Place?)
    case putBack(Item, [ActiveRemoval], writeOff: Bool)
    case move(Item, max: Int)
    case moveBox(Box)

    var id: String {
        switch self {
        case .takeOut(let item, _): "out-\(item.id)"
        case .putBack(let item, _, let writeOff): "back-\(item.id)-\(writeOff)"
        case .move(let item, _): "move-\(item.id)"
        case .moveBox(let box): "movebox-\(box.id)"
        }
    }
}

extension View {
    /// Presents the stock sheets (take out, put back, move) and reports when something changed.
    func stockSheets(_ sheet: Binding<StockSheet?>, session: Session, onChange: @escaping () -> Void) -> some View {
        self.sheet(item: sheet) { kind in
            switch kind {
            case .takeOut(let item, let source):
                TakeOutSheet(item: item, source: source) {
                    session.touch()
                    onChange()
                }
            case .putBack(let item, let removals, let writeOff):
                ReturnSheet(item: item, removals: removals, startWithWriteOff: writeOff) {
                    session.touch()
                    onChange()
                }
            case .move(let item, let max):
                MoveSheet(
                    subject: item.title, current: Place(cabinetId: item.cabinetId, boxId: item.boxId),
                    maxQuantity: Swift.max(max, 1)
                ) { target in
                    Task {
                        try? await InventoryAPI.move(
                            item: item, quantity: target.quantity,
                            from: Place(cabinetId: item.cabinetId, boxId: item.boxId), to: target.place)
                        session.touch()
                        onChange()
                    }
                }
            case .moveBox(let box):
                MoveSheet(
                    subject: box.title, current: Place(cabinetId: box.cabinetId, boxId: box.parentBoxId),
                    movingBoxId: box.id
                ) { target in
                    Task {
                        try? await InventoryAPI.moveBox(box.id, to: target.place)
                        session.touch()
                        onChange()
                    }
                }
            }
        }
    }
}
