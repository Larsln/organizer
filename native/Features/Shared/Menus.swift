import SwiftUI

/// One choice of a menu that opens at a button.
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

/// The entries of a menu, as the system draws them.
struct MenuEntries: View {
    let entries: [MenuEntry]

    var body: some View {
        ForEach(entries) { entry in
            Button(role: entry.isDestructive ? .destructive : nil, action: entry.action) {
                if let symbol = entry.symbol {
                    Label(entry.title, systemImage: symbol)
                } else {
                    Text(entry.title)
                }
            }
            .accessibilityIdentifier(entry.id)
        }
    }
}

/// The plus of a screen: its choices open in a menu right at the button.
struct AddMenu: View {
    let entries: [MenuEntry]

    var body: some View {
        Menu {
            MenuEntries(entries: entries)
        } label: {
            Label("Hinzufügen", systemImage: "plus")
        }
        .accessibilityIdentifier("add-button")
    }
}

/// The label of the main action in the bar at the bottom: symbol and name. The bar reduces a
/// `Label` to its symbol; the name is what makes the action unmistakable.
struct BarLabel: View {
    let title: LocalizedStringKey
    let systemImage: String

    init(_ title: LocalizedStringKey, systemImage: String) {
        self.title = title
        self.systemImage = systemImage
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
            Text(title)
        }
        .fontWeight(.semibold)
    }
}
