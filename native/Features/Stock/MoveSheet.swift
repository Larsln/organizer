import SwiftUI

/// Where something is moved to, with a name for messages.
struct MoveTarget: Sendable {
    let place: Place
    let label: String?
    let quantity: Int
}

/// Lets the person pick a destination by scanning its label or tapping it in the list of
/// cabinets and boxes. A tap is the decision: there is no extra confirm step.
///
/// The list is laid out like the things stand: a cabinet opens to show its boxes, a box to
/// show the boxes inside it. Searching lists every match flat, with where it stands.
struct MoveSheet: View {
    let subject: String
    let current: Place
    /// The box being moved; it and everything inside it cannot be a target.
    var movingBoxId: String?
    var maxQuantity = 1
    var initialQuantity: Int?
    let onPick: (MoveTarget) -> Void

    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss

    @State private var cabinets: [Cabinet] = []
    @State private var boxes: [Box] = []
    @State private var isLoading = true
    @State private var query = ""
    @State private var quantity = 1
    @State private var isScanning = false
    /// The cabinets and boxes that are opened to show what stands in them.
    @State private var expanded: Set<String> = []

    private var isSearching: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

    private func matches(_ code: String, _ title: String) -> Bool {
        code.localizedCaseInsensitiveContains(query)
            || query.split(whereSeparator: \.isWhitespace).allSatisfy { title.localizedCaseInsensitiveContains($0) }
    }

    /// The boxes standing directly in a cabinet.
    private func boxes(inCabinet id: String) -> [Box] {
        boxes.filter { $0.cabinetId == id && $0.parentBoxId == nil }
    }

    /// The boxes that stand in no cabinet and in no other box of the list.
    private var topLevelBoxes: [Box] {
        boxes.filter { box in
            if let parent = box.parentBoxId { return !boxes.contains { $0.id == parent } }
            if let cabinet = box.cabinetId { return !cabinets.contains { $0.id == cabinet } }
            return true
        }
    }

    /// The name of the cabinet or box a box stands in.
    private func whereabouts(of box: Box) -> String? {
        if let parent = box.parentBoxId { return boxes.first { $0.id == parent }?.title }
        return cabinets.first { $0.id == box.cabinetId }?.name
    }

    /// Opens everything above the current place, so the row that says "it is here" shows.
    private func revealCurrentPlace() {
        var next = current.boxId
        while let id = next, let box = boxes.first(where: { $0.id == id }) {
            if let parent = box.parentBoxId {
                expanded.insert(parent)
            } else if let cabinet = box.cabinetId {
                expanded.insert(cabinet)
            }
            next = box.parentBoxId
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if maxQuantity > 1 {
                    Section {
                        Stepper(value: $quantity, in: 1...maxQuantity) {
                            Text("\(quantity) von \(maxQuantity) verschieben")
                        }
                    }
                    .surfaceRows()
                }
                Section {
                    Button("Ziel scannen", systemImage: "qrcode.viewfinder") { isScanning = true }
                        .accessibilityIdentifier("move-scan")
                }
                .surfaceRows()

                Section {
                    if isSearching {
                        ForEach(cabinets.filter { matches($0.code, $0.name) }) { cabinet in
                            cabinetRow(cabinet)
                        }
                        ForEach(boxes.filter { matches($0.code, $0.title) }) { box in
                            MoveTargetRow(
                                symbol: Symbol.box, title: box.title, code: box.code,
                                detail: whereabouts(of: box).map { String(localized: "in \($0)") },
                                isCurrent: current.boxId == box.id
                            ) {
                                pick(Place(boxId: box.id), box.title)
                            }
                        }
                    } else {
                        ForEach(cabinets) { cabinet in
                            let inside = boxes(inCabinet: cabinet.id)
                            MoveBranch(id: cabinet.id, hasChildren: !inside.isEmpty, expanded: $expanded) {
                                cabinetRow(cabinet)
                            } children: {
                                ForEach(inside) { box in boxBranch(box) }
                            }
                        }
                        ForEach(topLevelBoxes) { box in boxBranch(box) }
                        MoveTargetRow(
                            symbol: "circle.dashed", title: String(localized: "Ohne festen Ort"), code: nil,
                            isCurrent: current.isLoose
                        ) {
                            pick(.loose, nil)
                        }
                    }
                }
                .surfaceRows()
            }
            .paperBackground()
            .overlay { if isLoading { ProgressView() } }
            .searchable(text: $query, prompt: "Schrank oder Kiste suchen")
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .navigationTitle("\(subject) verschieben")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .task {
            quantity = min(max(initialQuantity ?? maxQuantity, 1), max(maxQuantity, 1))
            guard let household = session.household else { return }
            // Both lists arrive before either shows, so the tree does not grow under the finger.
            async let loadedCabinets = InventoryAPI.cabinets(household: household.id)
            async let loadedBoxes = InventoryAPI.boxes(household: household.id)
            let all = (try? await loadedBoxes) ?? []
            cabinets = (try? await loadedCabinets) ?? []
            boxes = InventoryAPI.targets(for: movingBoxId, among: all)
            revealCurrentPlace()
            isLoading = false
        }
        .sheet(isPresented: $isScanning) {
            PlaceScanSheet(current: current, movingBoxId: movingBoxId) { place, label in pick(place, label) }
        }
    }

    private func cabinetRow(_ cabinet: Cabinet) -> some View {
        MoveTargetRow(
            symbol: Symbol.cabinet, title: cabinet.name, code: cabinet.code,
            isCurrent: current.cabinetId == cabinet.id && current.boxId == nil
        ) {
            pick(Place(cabinetId: cabinet.id), cabinet.name)
        }
    }

    private func boxBranch(_ box: Box) -> some View {
        MoveBoxBranch(box: box, boxes: boxes, current: current, expanded: $expanded) { target in
            pick(Place(boxId: target.id), target.title)
        }
    }

    private func pick(_ place: Place, _ label: String?) {
        onPick(MoveTarget(place: place, label: label, quantity: quantity))
        dismiss()
    }
}

/// Reads the label of a cabinet or box and hands back that place. The place something already
/// is in does not count, nor does the label of an item.
struct PlaceScanSheet: View {
    let current: Place
    /// The box being moved; it and everything inside it cannot be a target.
    var movingBoxId: String?
    let onPick: (Place, String) -> Void

    @Environment(Session.self) private var session

    var body: some View {
        ScanSheet(title: String(localized: "Ziel scannen")) { text in
            guard let household = session.household else { return false }
            let cabinets = (try? await InventoryAPI.cabinets(household: household.id)) ?? []
            let boxes = InventoryAPI.targets(
                for: movingBoxId, among: (try? await InventoryAPI.boxes(household: household.id)) ?? [])
            // A short code typed by hand stands for the cabinet or box with that number.
            let number = EntityCode(text).map { $0.kind == .item ? nil : $0.number }
                ?? ShortCode.decode(text).map(String.init)
            guard let number else { return false }
            let wantsBox = EntityCode(text)?.kind == .box
            let wantsCabinet = EntityCode(text)?.kind == .cabinet
            if !wantsBox, let cabinet = cabinets.first(where: { $0.containerNumber == number }) {
                guard !(current.cabinetId == cabinet.id && current.boxId == nil) else { return false }
                onPick(Place(cabinetId: cabinet.id), cabinet.name)
                return true
            }
            if !wantsCabinet, let box = boxes.first(where: { $0.containerNumber == number }) {
                guard current.boxId != box.id else { return false }
                onPick(Place(boxId: box.id), box.title)
                return true
            }
            return false
        }
    }
}

/// One destination in the list: tapping it is the decision.
private struct MoveTargetRow: View {
    let symbol: String
    let title: String
    let code: String?
    var detail: String?
    let isCurrent: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol).foregroundStyle(.inkMuted).frame(width: 28)
                VStack(alignment: .leading) {
                    Text(title).foregroundStyle(isCurrent ? Color.inkMuted : Color.ink)
                    if isCurrent {
                        Text("Hier ist es gerade").font(.caption).foregroundStyle(.inkMuted)
                    } else if let detail {
                        Text(detail).font(.caption).foregroundStyle(.inkMuted)
                    }
                }
                Spacer()
                if let code { CodeBadge(code: code) }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .disabled(isCurrent)
        .accessibilityIdentifier("move-target-\(title)")
    }
}

/// A destination that opens to show what stands in it; one without contents is a plain row.
private struct MoveBranch<Label: View, Children: View>: View {
    let id: String
    let hasChildren: Bool
    @Binding var expanded: Set<String>
    @ViewBuilder var label: Label
    @ViewBuilder var children: Children

    var body: some View {
        if hasChildren {
            DisclosureGroup(isExpanded: Binding(
                get: { expanded.contains(id) },
                set: { isOpen in
                    if isOpen { expanded.insert(id) } else { expanded.remove(id) }
                }
            )) {
                children
            } label: {
                label
            }
        } else {
            label
        }
    }
}

/// A box with the boxes inside it, as deep as they go.
private struct MoveBoxBranch: View {
    let box: Box
    let boxes: [Box]
    let current: Place
    @Binding var expanded: Set<String>
    let pick: (Box) -> Void

    var body: some View {
        let inside = boxes.filter { $0.parentBoxId == box.id }
        MoveBranch(id: box.id, hasChildren: !inside.isEmpty, expanded: $expanded) {
            MoveTargetRow(symbol: Symbol.box, title: box.title, code: box.code, isCurrent: current.boxId == box.id) {
                pick(box)
            }
        } children: {
            ForEach(inside) { child in
                MoveBoxBranch(box: child, boxes: boxes, current: current, expanded: $expanded, pick: pick)
            }
        }
    }
}
