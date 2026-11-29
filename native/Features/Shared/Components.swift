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
            .padding(.horizontal, 4)
            .padding(.top, 8)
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
                .font(.title3)
                .foregroundStyle(.inkMuted)
                .frame(width: 44, height: 44)
                .background(.sunken, in: .field)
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
        .padding(12)
        .surface(in: .tile)
        .contentShape(.rect)
    }
}

extension EntityRow where Trailing == Image {
    init(symbol: String, title: String, subtitle: String? = nil, subtitleColor: Color = .inkMuted,
         code: String? = nil, status: Color? = nil) {
        self.init(symbol: symbol, title: title, subtitle: subtitle, subtitleColor: subtitleColor,
                  code: code, status: status) {
            Image(systemName: "chevron.right")
        }
    }
}

/// The main action of a screen or sheet.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 54)
            .padding(.horizontal, 16)
            .foregroundStyle(isEnabled ? Color.onAccent : Color.inkMuted)
            .background(isEnabled ? Color.accent : Color.sunken, in: .tile)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// An action next to the main one.
struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .frame(minHeight: 54)
            .padding(.horizontal, 18)
            .foregroundStyle(isEnabled ? Color.ink : Color.inkMuted)
            .background(.surface, in: .tile)
            .overlay { RoundedRectangle.tile.strokeBorder(.line) }
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

extension ButtonStyle where Self == SecondaryButtonStyle {
    static var secondary: SecondaryButtonStyle { SecondaryButtonStyle() }
}

/// The bar at the bottom of a screen that holds its everyday actions under the thumb.
struct BottomBar<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        HStack(spacing: 10) { content }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 6)
            .background(.paper)
    }
}

/// A number with minus and plus, large enough for a thumb.
struct QuantityPicker: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    var caption: String?

    var body: some View {
        HStack(spacing: 24) {
            round("minus", enabled: value > range.lowerBound) { value -= 1 }
                .accessibilityIdentifier("quantity-less")
            VStack(spacing: 0) {
                Text("\(value)").brandFont(size: 52, relativeTo: .largeTitle).foregroundStyle(.ink)
                    .contentTransition(.numericText())
                if let caption {
                    Text(caption).font(.subheadline).foregroundStyle(.inkMuted)
                }
            }
            .frame(minWidth: 96)
            round("plus", enabled: value < range.upperBound) { value += 1 }
                .accessibilityIdentifier("quantity-more")
        }
        .frame(maxWidth: .infinity)
        .sensoryFeedback(.selection, trigger: value)
    }

    private func round(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: { withAnimation(.snappy) { action() } }) {
            Image(systemName: symbol).font(.title2.weight(.semibold))
                .frame(width: 56, height: 56)
                .foregroundStyle(enabled ? Color.ink : Color.inkMuted.opacity(0.4))
                .background(.surface, in: .circle)
                .overlay(Circle().strokeBorder(.line))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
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
            .background(isOut ? Color.outSoft : Color.sunken, in: .field)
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
            .font(.subheadline.weight(isOn ? .semibold : .regular))
            .padding(.horizontal, 14)
            .frame(minHeight: 40)
            .foregroundStyle(isOn ? Color.accentDeep : Color.ink)
            .background(isOn ? Color.accentSoft : Color.surface, in: .capsule)
            .overlay(Capsule().strokeBorder(isOn ? Color.accent : Color.line))
            .opacity(configuration.isPressed ? 0.7 : 1)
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

    /// The look of the app's sheets: paper, a grabber, and as tall as their content.
    func organizerSheet() -> some View {
        padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity)
            .background(.paper)
            .presentationDragIndicator(.visible)
            .presentationBackground(.paper)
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
        .background(.paper)
        .presentationDetents([.height(height)])
    }
}
