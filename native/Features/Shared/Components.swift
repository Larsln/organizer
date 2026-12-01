import SwiftUI

/// The short code of a cabinet, box or item, styled like the printed label.
struct CodeBadge: View {
    let code: String
    var large = false

    var body: some View {
        Text(code)
            .font(.system(large ? .subheadline : .caption, design: .monospaced).weight(.bold))
            .foregroundStyle(.accentDeep)
            .padding(.horizontal, large ? 10 : 7)
            .padding(.vertical, large ? 4 : 2)
            .background(.accentSoft, in: RoundedRectangle(cornerRadius: large ? 8 : 6, style: .continuous))
            .accessibilityLabel("Code \(code)")
    }
}

/// The symbols of the three kinds of things.
enum Symbol {
    static let cabinet = "cabinet"
    static let box = "shippingbox"
    static let item = "tag"
    static let out = "tray.and.arrow.up"
}

/// A heading above a group of content on a page.
struct SectionTitle: View {
    let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        Text(text)
            .sectionHeadingStyle()
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One thing in a list: symbol, name, a line below it, its code, and what follows on the right.
struct EntityRow<Trailing: View>: View {
    let symbol: String
    let title: String
    var subtitle: String?
    var subtitleColor: Color = .inkMuted
    var code: String?
    /// The status of the thing: in place, partly out, out. Nil shows no mark.
    var status: Color?
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.body.weight(.medium))
                .foregroundStyle(.accentDeep)
                .frame(width: 40, height: 40)
                .background(.accentSoft, in: .tile)
                .overlay(alignment: .bottomTrailing) {
                    if let status {
                        Circle().fill(status).frame(width: 10, height: 10)
                            .overlay(Circle().stroke(.surface, lineWidth: 2))
                            .offset(x: 2, y: 2)
                    }
                }
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(.ink).lineLimit(1)
                HStack(spacing: 6) {
                    if let code { CodeBadge(code: code) }
                    if let subtitle {
                        Text(subtitle).font(.subheadline).foregroundStyle(subtitleColor).lineLimit(1)
                    }
                }
            }
            Spacer(minLength: 8)
            trailing
        }
        .padding(.vertical, 2)
        .contentShape(.rect)
    }
}

extension EntityRow where Trailing == EmptyView {
    init(symbol: String, title: String, subtitle: String? = nil, subtitleColor: Color = .inkMuted,
         code: String? = nil, status: Color? = nil) {
        self.init(symbol: symbol, title: title, subtitle: subtitle, subtitleColor: subtitleColor,
                  code: code, status: status) {
            EmptyView()
        }
    }
}

/// The main action of a screen or sheet: a capsule of glass in the accent that gives way under
/// the finger.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let label = configuration.label
            .font(.body.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.horizontal, 20)
        if isEnabled {
            label
                .foregroundStyle(.onAccent)
                .glassEffect(.regular.tint(.accent).interactive(), in: .capsule)
        } else {
            label
                .foregroundStyle(.inkMuted)
                .background(.well, in: .capsule)
        }
    }
}

/// An action next to the main one.
struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .frame(minHeight: 52)
            .padding(.horizontal, 22)
            .foregroundStyle(isEnabled ? Color.ink : Color.inkMuted)
            .background(.well, in: .capsule)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

extension ButtonStyle where Self == SecondaryButtonStyle {
    static var secondary: SecondaryButtonStyle { SecondaryButtonStyle() }
}

/// A number with minus and plus, large enough for a thumb.
struct QuantityPicker: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    var caption: String?

    @State private var isTyping = false

    var body: some View {
        HStack(spacing: 24) {
            round("minus", enabled: value > range.lowerBound) { value -= 1 }
                .accessibilityIdentifier("quantity-less")
            // A tap on the number asks for it by keyboard: quicker than many taps on plus.
            Button { isTyping = true } label: {
                VStack(spacing: 0) {
                    Text("\(value)").brandFont(size: 52, relativeTo: .largeTitle).foregroundStyle(.ink)
                        .contentTransition(.numericText())
                    if let caption {
                        Text(caption).font(.subheadline).foregroundStyle(.inkMuted)
                    }
                }
                .frame(minWidth: 96)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(range.lowerBound == range.upperBound)
            .accessibilityLabel("Anzahl \(value)")
            .accessibilityHint("Tippen, um die Zahl einzugeben")
            .accessibilityIdentifier("quantity-value")
            round("plus", enabled: value < range.upperBound) { value += 1 }
                .accessibilityIdentifier("quantity-more")
        }
        .frame(maxWidth: .infinity)
        .sensoryFeedback(.selection, trigger: value)
        .quantityPrompt(isPresented: $isTyping, value: $value, range: range)
    }

    private func round(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: { withAnimation(.snappy) { action() } }) {
            Image(systemName: symbol).font(.title2.weight(.semibold))
                .frame(width: 56, height: 56)
                .foregroundStyle(enabled ? Color.ink : Color.inkMuted.opacity(0.4))
                .background(.well, in: .circle)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

extension View {
    /// Asks for a number by keyboard and takes it over, brought into the range.
    func quantityPrompt(isPresented: Binding<Bool>, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        modifier(QuantityPrompt(isPresented: isPresented, value: value, range: range))
    }
}

private struct QuantityPrompt: ViewModifier {
    @Binding var isPresented: Bool
    @Binding var value: Int
    let range: ClosedRange<Int>

    @State private var text = ""

    func body(content: Content) -> some View {
        content
            .alert("Anzahl eingeben", isPresented: $isPresented) {
                TextField("Anzahl", text: $text).keyboardType(.numberPad)
                Button("Abbrechen", role: .cancel) { text = "" }
                Button("Übernehmen") {
                    if let typed = Int(text.trimmingCharacters(in: .whitespaces)) {
                        withAnimation(.snappy) { value = min(max(typed, range.lowerBound), range.upperBound) }
                    }
                    text = ""
                }
            } message: {
                if range.upperBound < Int.max {
                    Text("Zwischen \(range.lowerBound) und \(range.upperBound).")
                }
            }
    }
}

/// Where a new thing goes, as a row that opens the list of places. It is the one choice that
/// matters for everything that is put away, so it is not one chip among many.
struct PlaceRow: View {
    /// The name of the chosen cabinet or box; nil for no fixed place.
    let name: String?
    /// Goes straight to scanning the label of the place.
    var onScan: (() -> Void)?
    let action: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button(action: action) {
                HStack(spacing: 10) {
                    Image(systemName: "mappin.and.ellipse").foregroundStyle(.accent)
                    Text("Ort").foregroundStyle(.inkMuted)
                    Spacer(minLength: 8)
                    Text(name ?? String(localized: "Ohne festen Ort"))
                        .font(.body.weight(.semibold)).foregroundStyle(.ink).lineLimit(1)
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.inkMuted)
                }
                .padding(.leading, 16)
                .padding(.trailing, onScan == nil ? 16 : 12)
                .frame(minHeight: 52)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            if let onScan {
                Divider().frame(height: 28)
                Button("Ort scannen", systemImage: "qrcode.viewfinder", action: onScan)
                    .labelStyle(.iconOnly)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.accent)
                    .frame(width: 52, height: 52)
                    .contentShape(.rect)
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("place-scan")
            }
        }
        .background(.well, in: .field)
    }
}

/// A sentence that says what will be true after confirming.
struct ConsequenceNote: View {
    let text: String
    var isOut = false

    var body: some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(isOut ? Color.out : Color.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(isOut ? Color.outSoft : Color.well, in: .field)
    }
}

/// A choice among a few values, shown as chips that wrap.
struct ChipPicker<Value: Hashable>: View {
    let values: [Value]
    @Binding var selection: Value
    let label: (Value) -> String

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(values, id: \.self) { value in
                Button(label(value)) { selection = value }
                    .buttonStyle(ChipButtonStyle(isOn: value == selection))
            }
        }
    }
}

struct ChipButtonStyle: ButtonStyle {
    let isOn: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 14)
            .chip(isOn: isOn)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

extension View {
    /// The look of a chip: a capsule that fills with the accent when it is chosen or set.
    func chip(isOn: Bool) -> some View {
        font(.subheadline.weight(isOn ? .semibold : .regular))
            .frame(minHeight: 40)
            .foregroundStyle(isOn ? Color.accentDeep : Color.ink)
            .background(isOn ? Color.accentSoft : Color.well, in: .capsule)
    }
}

/// Lays children out in rows that wrap.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: proposal.width ?? .infinity, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let arrangement = arrange(width: bounds.width, subviews: subviews)
        for (index, origin) in arrangement.origins.enumerated() {
            subviews[index].place(
                at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y), proposal: .unspecified)
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> (size: CGSize, origins: [CGPoint]) {
        var origins: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            origins.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return (CGSize(width: widest, height: y + rowHeight), origins)
    }
}

/// The title and optional subtitle at the top of a sheet.
struct SheetHeader: View {
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).brandFont(size: 24, relativeTo: .title2).foregroundStyle(.ink).lineLimit(2)
            if let subtitle {
                Text(subtitle).font(.subheadline).foregroundStyle(.inkMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension View {
    /// Shows a message when an action failed.
    func failureAlert(_ message: Binding<String?>) -> some View {
        alert(
            "Das hat nicht geklappt",
            isPresented: Binding(get: { message.wrappedValue != nil }, set: { if !$0 { message.wrappedValue = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message.wrappedValue ?? "")
        }
    }

    /// The look of the app's sheets: the glass the system gives a sheet, a grabber, and as tall
    /// as their content.
    func organizerSheet() -> some View {
        padding(.horizontal, 24)
            .padding(.top, 28)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity)
            .presentationDragIndicator(.visible)
    }
}

/// Measures content so a sheet can be exactly as tall as it needs to be.
struct FittedSheet<Content: View>: View {
    @ViewBuilder var content: Content
    @State private var height: CGFloat = 320

    var body: some View {
        ScrollView {
            content
                .organizerSheet()
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.height(height)])
    }
}
