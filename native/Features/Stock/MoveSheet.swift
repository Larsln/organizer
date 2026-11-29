import SwiftUI

/// Where something is moved to, with a name for messages.
struct MoveTarget: Sendable {
    let place: Place
    let label: String?
    let quantity: Int
}

/// Lets the person pick a destination by scanning its label or tapping it in one list of all
/// cabinets and boxes. A tap is the decision: there is no extra confirm step.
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

    private func matches(_ code: String, _ title: String) -> Bool {
        query.isEmpty || code.localizedCaseInsensitiveContains(query) || title.localizedCaseInsensitiveContains(query)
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
                    ForEach(cabinets.filter { matches($0.code, $0.title) }) { cabinet in
                        row(symbol: Symbol.cabinet, title: cabinet.title, code: cabinet.code,
                            isCurrent: current.cabinetId == cabinet.id && current.boxId == nil) {
                            pick(Place(cabinetId: cabinet.id), cabinet.title)
                        }
                    }
                    ForEach(boxes.filter { matches($0.code, $0.title) }) { box in
                        row(symbol: Symbol.box, title: box.title, code: box.code, isCurrent: current.boxId == box.id) {
                            pick(Place(boxId: box.id), box.title)
                        }
                    }
                    if query.isEmpty {
                        row(symbol: "circle.dashed", title: String(localized: "Ohne festen Ort"), code: nil,
                            isCurrent: current.isLoose) {
                            pick(.loose, nil)
                        }
                    }
                }
                .surfaceRows()
            }
            .paperBackground()
            .overlay { if isLoading { ProgressView() } }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Schrank oder Kiste suchen")
            .navigationTitle("\(subject) verschieben")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
            }
        }
        .task {
            quantity = min(max(initialQuantity ?? maxQuantity, 1), max(maxQuantity, 1))
            guard let household = session.household else { return }
            cabinets = (try? await InventoryAPI.cabinets(household: household.id)) ?? []
            let all = (try? await InventoryAPI.boxes(household: household.id)) ?? []
            boxes = InventoryAPI.targets(for: movingBoxId, among: all)
            isLoading = false
        }
        .sheet(isPresented: $isScanning) {
            ScanSheet(title: String(localized: "Ziel scannen")) { text in
                guard let code = EntityCode(text) ?? typedCode(text) else { return false }
                switch code.kind {
                case .cabinet:
                    guard let cabinet = cabinets.first(where: { $0.containerNumber == code.number }),
                          !(current.cabinetId == cabinet.id && current.boxId == nil) else { return false }
                    pick(Place(cabinetId: cabinet.id), cabinet.title)
                case .box:
                    guard let box = boxes.first(where: { $0.containerNumber == code.number }),
                          current.boxId != box.id else { return false }
                    pick(Place(boxId: box.id), box.title)
                case .item:
                    return false
                }
                return true
            }
        }
    }

    /// A short code typed by hand stands for the cabinet or box with that number.
    private func typedCode(_ text: String) -> EntityCode? {
        guard let number = ShortCode.decode(text).map(String.init) else { return nil }
        if cabinets.contains(where: { $0.containerNumber == number }) { return EntityCode(kind: .cabinet, number: number) }
        if boxes.contains(where: { $0.containerNumber == number }) { return EntityCode(kind: .box, number: number) }
        return nil
    }

    private func row(
        symbol: String, title: String, code: String?, isCurrent: Bool, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol).foregroundStyle(.inkMuted).frame(width: 28)
                VStack(alignment: .leading) {
                    Text(title).foregroundStyle(isCurrent ? Color.inkMuted : Color.ink)
                    if isCurrent { Text("Hier ist es gerade").font(.caption).foregroundStyle(.inkMuted) }
                }
                Spacer()
                if let code { CodeBadge(code: code) }
            }
        }
        .disabled(isCurrent)
        .accessibilityIdentifier("move-target-\(title)")
    }

    private func pick(_ place: Place, _ label: String?) {
        onPick(MoveTarget(place: place, label: label, quantity: quantity))
        dismiss()
    }
}
