import SwiftUI

/// What the start screen says about the connection: that the device works on its own copy, what
/// waits for the server, and how many new things can still get a label.
///
/// Shows nothing while everything is in step with the server.
struct SyncNotice: View {
    let status: LocalStore.Status

    static func isNeeded(_ status: LocalStore.Status) -> Bool {
        !status.isOnline || status.pending > 0
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: status.isOnline ? "arrow.triangle.2.circlepath" : "wifi.slash")
                .font(.body.weight(.semibold))
                .foregroundStyle(.inkMuted)
                .frame(width: 40, height: 40)
                .background(.well, in: .tile)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(.ink)
                if !status.isOnline {
                    Text(waiting).font(.subheadline).foregroundStyle(.inkMuted)
                    Text(numbers).font(.subheadline)
                        .foregroundStyle(status.numbersLeft == 0 ? Color.danger : Color.inkMuted)
                }
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("sync-notice")
    }

    private var title: String {
        if !status.isOnline { return String(localized: "Offline") }
        return status.pending == 1
            ? String(localized: "1 Änderung wird übertragen")
            : String(localized: "\(status.pending) Änderungen werden übertragen")
    }

    private var waiting: String {
        switch status.pending {
        case 0: String(localized: "Du siehst den Stand vom letzten Abgleich.")
        case 1: String(localized: "1 Änderung wartet auf den Server.")
        default: String(localized: "\(status.pending) Änderungen warten auf den Server.")
        }
    }

    private var numbers: String {
        switch status.numbersLeft {
        case 0: String(localized: "Keine Nummern mehr für neue Etiketten: Neues anlegen geht erst wieder mit Verbindung.")
        case 1: String(localized: "Noch 1 Nummer für ein neues Etikett.")
        default: String(localized: "Noch \(status.numbersLeft) Nummern für neue Etiketten.")
        }
    }
}

/// Says in the sheets that create things how far the reserve of label numbers still goes while
/// the device is offline. Shows nothing while there is plenty or the server is in reach.
struct NumbersNote: View {
    @Environment(Session.self) private var session

    /// From this many numbers on, the sheets mention the reserve.
    static let fewLeft = 10

    static func isNeeded(_ status: LocalStore.Status) -> Bool {
        !status.isOnline && status.numbersLeft <= fewLeft
    }

    var body: some View {
        let status = session.sync
        if Self.isNeeded(status) {
            Label {
                Text(status.numbersLeft == 0
                    ? String(localized: "Der Vorrat an Nummern für neue Etiketten ist aufgebraucht. Sobald die App den Server wieder erreicht, holt sie sich neue.")
                    : status.numbersLeft == 1
                        ? String(localized: "Offline: Der Vorrat an Nummern reicht noch für 1 neues Etikett.")
                        : String(localized: "Offline: Der Vorrat an Nummern reicht noch für \(status.numbersLeft) neue Etiketten."))
            } icon: {
                Image(systemName: status.numbersLeft == 0 ? "exclamationmark.triangle" : "wifi.slash")
                    .foregroundStyle(status.numbersLeft == 0 ? Color.danger : Color.inkMuted)
            }
            .font(.subheadline)
            .foregroundStyle(.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("numbers-note")
        }
    }
}

extension View {
    /// Reminds the person, right after the last number of the reserve went to a new thing, that
    /// more only come with a connection.
    func numbersUsedUpAlert(isPresented: Binding<Bool>, onDismiss: @escaping () -> Void = {}) -> some View {
        alert("Vorrat an Nummern aufgebraucht", isPresented: isPresented) {
            Button("OK", role: .cancel, action: onDismiss)
        } message: {
            Text("Das war die letzte Nummer, die die App für neue Etiketten vorrätig hatte. Weitere Schränke, Kisten und Gegenstände kannst du erst anlegen, wenn die App den Server wieder erreicht. Neue Nummern holt sie sich dann von selbst.")
        }
    }
}

/// What a sheet says when something new cannot be created because no number is left for it.
enum NumbersMessage {
    static var usedUp: String {
        String(localized: "Der Vorrat an Nummern für neue Etiketten ist aufgebraucht. Neues anlegen geht erst wieder, wenn die App den Server erreicht.")
    }
}

/// A photo of an item: from the device when it holds the picture, fetched and kept otherwise.
struct PhotoView: View {
    let photo: ItemPhoto

    @State private var image: UIImage?

    var body: some View {
        Color.sunken
            .overlay {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                }
            }
            .task(id: photo.id) {
                if let data = await PhotoCache.picture(of: photo) { image = UIImage(data: data) }
            }
    }
}
