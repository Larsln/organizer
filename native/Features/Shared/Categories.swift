import SwiftUI

/// The household's categories as chips to tick, with one more chip that adds a new one.
struct CategoryChips: View {
    @Binding var selection: Set<String>

    @Environment(Session.self) private var session
    @State private var isAdding = false

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(session.categories) { entry in
                Button(entry.name) {
                    if !selection.insert(entry.name).inserted { selection.remove(entry.name) }
                }
                .buttonStyle(ChipButtonStyle(isOn: selection.contains(entry.name)))
            }
            // Not a Label: inside a form it would show the mark alone, larger than the chips.
            Button { isAdding = true } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus").font(.footnote.weight(.semibold))
                    Text("Neu")
                }
            }
            .buttonStyle(ChipButtonStyle(isOn: false))
                .accessibilityIdentifier("category-new")
        }
        .padding(.vertical, 4)
        .newCategoryPrompt(isPresented: $isAdding) { selection.insert($0) }
    }
}

/// The categories of a thing behind one chip: a menu to tick several of them. A missing one is
/// added through `onNew`; the sheet that shows the chip presents the prompt for it.
struct CategoryMenu: View {
    @Binding var selection: Set<String>
    let onNew: () -> Void

    @Environment(Session.self) private var session

    var body: some View {
        Menu {
            // First, so it shows without scrolling however many categories there are.
            Section {
                Button("Neue Kategorie …", systemImage: "plus", action: onNew)
            }
            ForEach(session.categories) { entry in
                Toggle(entry.name, isOn: Binding(
                    get: { selection.contains(entry.name) },
                    set: { isOn in
                        if isOn { selection.insert(entry.name) } else { selection.remove(entry.name) }
                    }))
                    // Several can be ticked without opening the menu again.
                    .menuActionDismissBehavior(.disabled)
            }
        } label: {
            Label(selection.isEmpty ? String(localized: "Kategorie") : selection.sorted().joined(separator: ", "),
                  systemImage: "square.grid.2x2")
                .lineLimit(1)
                .padding(.horizontal, 14)
                .chip(isOn: !selection.isEmpty)
        }
        .accessibilityIdentifier("place-category")
    }
}

/// The household's tags as chips to tick, with one more chip that adds a new one.
struct TagChips: View {
    @Binding var selection: Set<String>

    @Environment(Session.self) private var session
    @State private var tags: [LabelEntry] = []
    @State private var isAdding = false
    @State private var name = ""
    @State private var hasFailed = false

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(tags) { entry in
                Button(entry.name) {
                    if !selection.insert(entry.name).inserted { selection.remove(entry.name) }
                }
                .buttonStyle(ChipButtonStyle(isOn: selection.contains(entry.name)))
            }
            // Not a Label: inside a form it would show the mark alone, larger than the chips.
            Button { isAdding = true } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus").font(.footnote.weight(.semibold))
                    Text("Neu")
                }
            }
            .buttonStyle(ChipButtonStyle(isOn: false))
                .accessibilityIdentifier("tag-new")
        }
        .padding(.vertical, 4)
        .task { await load() }
        .alert("Neues Schlagwort", isPresented: $isAdding) {
            TextField("Name", text: $name)
            Button("Abbrechen", role: .cancel) { name = "" }
            Button("Hinzufügen", action: add)
        }
        .alert("Das Schlagwort konnte nicht angelegt werden.", isPresented: $hasFailed) {
            Button("OK", role: .cancel) {}
        }
    }

    private func load() async {
        guard let household = session.household else { return }
        tags = (try? await InventoryAPI.tags(household: household.id)) ?? tags
    }

    private func add() {
        let wanted = name.trimmingCharacters(in: .whitespaces)
        name = ""
        guard !wanted.isEmpty, let household = session.household else { return }
        // A name the household already has is ticked as it is written there.
        if let known = tags.first(where: { $0.name.caseInsensitiveCompare(wanted) == .orderedSame }) {
            selection.insert(known.name)
            return
        }
        Task {
            do {
                try await InventoryAPI.createTag(household: household.id, name: wanted)
                await load()
                selection.insert(wanted)
            } catch {
                hasFailed = true
            }
        }
    }
}

extension View {
    /// Asks for the name of a new category, adds it to the household and hands it back.
    /// A name the household already has is handed back as it is written there.
    func newCategoryPrompt(isPresented: Binding<Bool>, onAdded: @escaping (String) -> Void) -> some View {
        modifier(NewCategoryPrompt(isPresented: isPresented, onAdded: onAdded))
    }
}

private struct NewCategoryPrompt: ViewModifier {
    @Binding var isPresented: Bool
    let onAdded: (String) -> Void

    @Environment(Session.self) private var session
    @State private var name = ""
    @State private var hasFailed = false

    func body(content: Content) -> some View {
        content
            .alert("Neue Kategorie", isPresented: $isPresented) {
                TextField("Name", text: $name)
                Button("Abbrechen", role: .cancel) { name = "" }
                Button("Hinzufügen", action: add)
            }
            .alert("Die Kategorie konnte nicht angelegt werden.", isPresented: $hasFailed) {
                Button("OK", role: .cancel) {}
            }
    }

    private func add() {
        let wanted = name.trimmingCharacters(in: .whitespaces)
        name = ""
        guard !wanted.isEmpty, let household = session.household else { return }
        if let known = session.categories.first(where: { $0.name.caseInsensitiveCompare(wanted) == .orderedSame }) {
            onAdded(known.name)
            return
        }
        Task {
            do {
                try await InventoryAPI.createCategory(household: household.id, name: wanted)
                await session.reloadCategories()
                onAdded(wanted)
            } catch {
                hasFailed = true
            }
        }
    }
}
