import SwiftUI

/// One choice of a small menu that opens at a button.
struct MenuEntry: Identifiable {
    let id: String
    let title: String
    let symbol: String?
    var isDestructive = false
    let action: () -> Void

    init(_ id: String, _ title: String, symbol: String? = nil, isDestructive: Bool = false, action: @escaping () -> Void) {
        self.id = id
        self.title = title
        self.symbol = symbol
        self.isDestructive = isDestructive
        self.action = action
    }
}

extension View {
    /// Opens a few choices in a bubble right at this view, instead of a sheet that covers the
    /// lower part of the screen.
    func menuPopover(isPresented: Binding<Bool>, entries: [MenuEntry]) -> some View {
        popover(isPresented: isPresented) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(entries) { entry in
                        Button {
                            isPresented.wrappedValue = false
                            entry.action()
                        } label: {
                            HStack(spacing: 12) {
                                if let symbol = entry.symbol {
                                    Image(systemName: symbol).frame(width: 24)
                                }
                                Text(entry.title)
                                Spacer(minLength: 0)
                            }
                            .foregroundStyle(entry.isDestructive ? Color.danger : Color.ink)
                            .padding(.horizontal, 16)
                            .frame(minWidth: 220, minHeight: 48, alignment: .leading)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier(entry.id)
                    }
                }
                .padding(.vertical, 6)
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: 360)
            .fixedSize(horizontal: true, vertical: true)
            .presentationCompactAdaptation(.popover)
            .presentationBackground(.surface)
        }
    }
}
