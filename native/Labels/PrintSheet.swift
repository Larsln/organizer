import SwiftUI
import UIKit

/// Prints one label on a Brother label printer.
///
/// Shows the label in the chosen format. On "print" it connects to the remembered printer (or
/// searches for one), reads which tape is loaded, draws the label for that tape and prints it.
struct PrintSheet: View {
    let content: LabelContent
    /// Items remember their own format and start without the title.
    let isItem: Bool

    @Environment(\.dismiss) private var dismiss

    private enum Phase: Equatable {
        case ready, searching, picking([LabelPrinter]), connecting(String), printing(Int), done, notFound
        case failed(PrintFailure)
    }

    @State private var phase: Phase = .ready
    @State private var format: LabelFormat = .full
    @State private var tapeMm = 24
    @State private var preview: UIImage?
    @State private var printer: LabelPrinter?

    private var formatKey: String { isItem ? "brother_format_item" : "brother_format_container" }

    private var isBusy: Bool {
        switch phase {
        case .searching, .connecting, .printing, .done: true
        default: false
        }
    }

    var body: some View {
        FittedSheet {
            VStack(alignment: .leading, spacing: 16) {
                SheetHeader(title: String(localized: "Etikett drucken"))

                if let preview {
                    Image(uiImage: preview)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 76)
                        .padding(8)
                        .background(.white, in: .field)
                        .overlay { RoundedRectangle.field.strokeBorder(.line) }
                        .accessibilityLabel("Vorschau des Etiketts")
                }

                Picker("Format", selection: $format) {
                    Text("Code + Text").tag(LabelFormat.full)
                    Text("Nur Code").tag(LabelFormat.code)
                    Text("Mini").tag(LabelFormat.mini)
                }
                .pickerStyle(.segmented)
                .disabled(isBusy)

                status

                actions
            }
        }
        .task {
            format = UserDefaults.standard.string(forKey: formatKey).flatMap(LabelFormat.init)
                ?? (isItem ? .code : .full)
            // Until the printer answers, preview on the tape used last time.
            let last = UserDefaults.standard.integer(forKey: "brother_tape_mm")
            tapeMm = last > 0 ? last : (isItem ? 12 : 24)
            renderPreview()
        }
        .onChange(of: format) { renderPreview() }
    }

    @ViewBuilder private var status: some View {
        switch phase {
        case .ready:
            EmptyView()
        case .searching:
            progress("Suche Brother-Drucker …")
        case .connecting(let name):
            progress("Verbinde mit \(name) …")
        case .printing(let mm):
            progress("Drucke auf \(mm)-mm-Band …")
        case .done:
            Label("Etikett gedruckt", systemImage: "checkmark.circle.fill").foregroundStyle(.herb)
        case .notFound:
            Label("Kein Brother-Drucker gefunden. Schalte den Drucker ein und kopple ihn per Bluetooth.",
                  systemImage: "printer.dotmatrix").foregroundStyle(.inkMuted)
        case .picking(let printers):
            VStack(alignment: .leading, spacing: 4) {
                Text("Mehrere Drucker gefunden. Welcher soll drucken?").font(.subheadline)
                ForEach(printers) { candidate in
                    Button {
                        print(on: candidate)
                    } label: {
                        Label(candidate.name, systemImage: candidate.link == .wifi ? "wifi" : "dot.radiowaves.left.and.right")
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    }
                }
            }
        case .failed(let failure):
            Label(Self.text(for: failure, printer: printer?.name), systemImage: "exclamationmark.triangle")
                .foregroundStyle(.danger)
        }
    }

    @ViewBuilder private var actions: some View {
        switch phase {
        case .ready:
            Button("Drucken", systemImage: "printer", action: start).buttonStyle(.primary)
            Button("Über AirDrop oder AirPrint …", action: printWithSystem)
                .font(.subheadline)
                .frame(maxWidth: .infinity)
        case .notFound:
            Button("Drucker koppeln", systemImage: "dot.radiowaves.left.and.right", action: pair).buttonStyle(.primary)
            Button("Erneut suchen", action: search).buttonStyle(.secondary).frame(maxWidth: .infinity)
        case .failed:
            if let printer {
                Button("Erneut versuchen") { print(on: printer) }.buttonStyle(.primary)
            }
            Button("Anderen Drucker suchen") {
                BrotherPrinter.shared.remember(nil)
                search()
            }
            .buttonStyle(.secondary)
            .frame(maxWidth: .infinity)
        default:
            EmptyView()
        }
    }

    private func progress(_ text: LocalizedStringKey) -> some View {
        HStack(spacing: 12) {
            ProgressView()
            Text(text)
        }
    }

    private func renderPreview() {
        preview = LabelRenderer.render(content, tapeMm: tapeMm, format: format).map { UIImage(cgImage: $0) }
    }

    private func start() {
        if let saved = BrotherPrinter.shared.saved {
            print(on: saved)
        } else {
            search()
        }
    }

    private func search() {
        phase = .searching
        Task {
            use(await BrotherPrinter.shared.search())
        }
    }

    private func pair() {
        Task {
            let paired = await BrotherPrinter.pair()
            if paired.isEmpty { search() } else { use(paired) }
        }
    }

    private func use(_ found: [LabelPrinter]) {
        switch found.count {
        case 0: phase = .notFound
        case 1: print(on: found[0])
        default: phase = .picking(found)
        }
    }

    private func print(on target: LabelPrinter) {
        printer = target
        phase = .connecting(target.name)
        Task {
            do {
                let state = try await BrotherPrinter.shared.state(of: target)
                tapeMm = state.tapeMm
                guard let image = LabelRenderer.render(content, tapeMm: state.tapeMm, format: format) else {
                    throw PrintFailure.other
                }
                preview = UIImage(cgImage: image)
                phase = .printing(state.tapeMm)
                try await BrotherPrinter.shared.print(image, on: target)
                BrotherPrinter.shared.remember(target)
                UserDefaults.standard.set(format.rawValue, forKey: formatKey)
                UserDefaults.standard.set(state.tapeMm, forKey: "brother_tape_mm")
                phase = .done
                try? await Task.sleep(for: .seconds(1.1))
                dismiss()
            } catch let failure as PrintFailure {
                phase = .failed(failure)
            } catch {
                phase = .failed(.other)
            }
        }
    }

    /// Hands the label to the system's print dialog, for any other printer.
    private func printWithSystem() {
        guard let image = LabelRenderer.render(content, tapeMm: 36, format: format) else { return }
        let controller = UIPrintInteractionController.shared
        let info = UIPrintInfo(dictionary: nil)
        info.outputType = .grayscale
        info.jobName = content.title.isEmpty ? content.code : content.title
        controller.printInfo = info
        controller.printingItem = UIImage(cgImage: image)
        controller.present(animated: true)
    }

    private static func text(for failure: PrintFailure, printer: String?) -> String {
        switch failure {
        case .connect:
            String(localized: "Keine Verbindung zu \(printer ?? "Brother"). Ist der Drucker eingeschaltet und in der Nähe?")
        case .noTape: String(localized: "Im Drucker ist kein Band eingelegt.")
        case .coverOpen: String(localized: "Die Abdeckung des Druckers ist offen.")
        case .busy: String(localized: "Der Drucker ist gerade beschäftigt.")
        case .jam: String(localized: "Das Band klemmt oder lässt sich nicht einziehen.")
        case .battery: String(localized: "Der Akku des Druckers ist zu schwach.")
        case .unknownTape: String(localized: "Der Drucker meldet kein Band, das sich bedrucken lässt.")
        case .unsupportedModel:
            String(localized: "Dieser Drucker wird nicht unterstützt. Es funktionieren Brother-P-touch-Drucker (PT-Serie).")
        case .canceled: String(localized: "Der Druck wurde abgebrochen.")
        case .other: String(localized: "Das Etikett konnte nicht gedruckt werden.")
        }
    }
}
