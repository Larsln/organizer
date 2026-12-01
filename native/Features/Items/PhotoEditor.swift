import SwiftUI

/// The photos of an item in the form that edits it: small, in their order, with a menu on each
/// to move it or delete it, and a tile that adds one.
///
/// Every change counts at once; it does not wait for the form to be saved.
struct PhotoEditor: View {
    let itemId: String

    @Environment(Session.self) private var session
    @State private var photos: [ItemPhoto] = []
    @State private var isAdding = false
    @State private var toDelete: ItemPhoto?
    @State private var failure: String?

    private static let side: CGFloat = 84

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(Array(photos.enumerated()), id: \.element.id) { index, photo in
                    Menu {
                        if index > 0 {
                            Button("Als erstes Foto", systemImage: "arrow.left.to.line") { move(photo, to: 0) }
                            Button("Nach links", systemImage: "arrow.left") { move(photo, to: index - 1) }
                        }
                        if index < photos.count - 1 {
                            Button("Nach rechts", systemImage: "arrow.right") { move(photo, to: index + 1) }
                        }
                        Section {
                            Button("Foto löschen", systemImage: "trash", role: .destructive) { toDelete = photo }
                        }
                    } label: {
                        PhotoView(photo: photo)
                            .frame(width: Self.side, height: Self.side)
                            .clipShape(.rect(cornerRadius: 14, style: .continuous))
                            .overlay(alignment: .bottomTrailing) {
                                Image(systemName: "ellipsis")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 26, height: 26)
                                    .background(.black.opacity(0.65), in: .circle)
                                    .padding(5)
                            }
                    }
                    .accessibilityLabel("Foto \(index + 1)")
                    .accessibilityIdentifier("edit-photo-\(index)")
                }
                Button { isAdding = true } label: {
                    Image(systemName: "plus")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.accent)
                        .frame(width: Self.side, height: Self.side)
                        .background(.well, in: .rect(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Foto hinzufügen")
                .accessibilityIdentifier("edit-photo-add")
            }
            .padding(.vertical, 4)
        }
        .task { await load() }
        .sheet(isPresented: $isAdding) {
            PhotoSourceSheet { data in
                change(orElse: String(localized: "Das Foto konnte nicht gespeichert werden.")) {
                    try await InventoryAPI.addPhoto(item: itemId, jpeg: data)
                }
            }
        }
        .confirmationDialog(
            "Foto löschen?", isPresented: Binding(get: { toDelete != nil }, set: { if !$0 { toDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("Löschen", role: .destructive) {
                guard let photo = toDelete else { return }
                change(orElse: String(localized: "Das Foto konnte nicht gelöscht werden.")) {
                    try await InventoryAPI.deletePhoto(photo)
                }
            }
        }
        .failureAlert($failure)
    }

    private func move(_ photo: ItemPhoto, to index: Int) {
        var order = photos.filter { $0.id != photo.id }
        order.insert(photo, at: min(max(index, 0), order.count))
        // At once on the screen; the store follows.
        withAnimation { photos = order }
        change(orElse: String(localized: "Die Reihenfolge konnte nicht gespeichert werden.")) {
            try await InventoryAPI.reorderPhotos(item: itemId, ids: order.map(\.id))
        }
    }

    private func change(orElse message: String, _ work: @escaping () async throws -> Void) {
        Task {
            do {
                try await work()
                session.touch()
            } catch {
                failure = message
            }
            await load()
        }
    }

    private func load() async {
        photos = (try? await InventoryAPI.photos(item: itemId)) ?? photos
    }
}
