import SwiftUI
import UIKit

/// Prints labels on a Brother label printer: one label once or several times, or the labels of
/// several things in one go.
///
/// Shows the label in the chosen format. On "print" it connects to the remembered printer (or
/// searches for one), reads which tape is loaded, draws the labels for that tape and prints
/// them as one job, because every job of its own costs a piece of blank tape.
struct PrintSheet: View {
    /// What is printed, and how often each. With one entry the number can be changed here.
    private let batch: [(content: LabelContent, copies: Int)]
    /// Items remember their own format and start without the title.
    let isItem: Bool

    /// Starts with as many labels as asked for: an item of three pieces needs three.
    init(content: LabelContent, isItem: Bool, copies: Int = 1) {
        self.init(batch: [(content, copies)], isItem: isItem)
    }

    /// The labels of several things, printed together.
    init(batch: [(content: LabelContent, copies: Int)], isItem: Bool) {
        self.batch = batch
        self.isItem = isItem
        _copies = State(initialValue: min(max(batch.first?.copies ?? 1, 1), Self.mostCopies))
    }

    /// The label the sheet shows.
    private var content: LabelContent { batch[0].content }

    /// How many labels come out of the printer.
    private var total: Int { batch.count == 1 ? copies : batch.reduce(0) { $0 + max(1, $1.copies) } }

    private static let mostCopies = 50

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
    @State private var copies: Int
    /// Leaves the last label in the printer, so the next job needs no blank lead.
    @AppStorage("brother_keep_last_label") private var keepsLast = false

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

                if batch.count == 1 {
                    Stepper(value: $copies, in: 1...Self.mostCopies) {
                        HStack {
                            Text("Anzahl")
                            Spacer()
                            Text("\(copies)").fontWeight(.semibold).monospacedDigit()
                                .contentTransition(.numericText())
                                .accessibilityIdentifier("print-copies")
                        }
                    }
                    .disabled(isBusy)
                } else {
                    Text("\(total) Etiketten für \(batch.count) Gegenstände")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Toggle(isOn: $keepsLast) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Band sparen")
                        Text("Das letzte Etikett bleibt im Drucker, bis du weiterdruckst oder am Drucker schneidest. Der leere Vorlauf fällt dann nicht bei jedem Druck an.")
                            .font(.footnote).foregroundStyle(.inkMuted)
                    }
                }
                .disabled(isBusy)
                .accessibilityIdentifier("print-save-tape")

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
            progress(total > 1 ? "Drucke \(total) Etiketten auf \(mm)-mm-Band …" : "Drucke auf \(mm)-mm-Band …")
        case .done:
            VStack(alignment: .leading, spacing: 4) {
                Label(total > 1 ? "\(total) Etiketten gedruckt" : "Etikett gedruckt", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.herb)
                if keepsLast {
                    Text("Das letzte Etikett steckt noch im Drucker.").font(.subheadline).foregroundStyle(.inkMuted)
                }
            }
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
            Button(total > 1 ? "\(total) Etiketten drucken" : "Drucken", systemImage: "printer", action: start)
                .buttonStyle(.primary)
                .accessibilityIdentifier("print-submit")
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
                let pages = pages(tapeMm: state.tapeMm)
                guard let first = pages.first, pages.count == batch.count else { throw PrintFailure.other }
                preview = UIImage(cgImage: first.image)
                phase = .printing(state.tapeMm)
                try await BrotherPrinter.shared.print(pages, keepingLastInPrinter: keepsLast, on: target)
                BrotherPrinter.shared.remember(target)
                UserDefaults.standard.set(format.rawValue, forKey: formatKey)
                UserDefaults.standard.set(state.tapeMm, forKey: "brother_tape_mm")
                phase = .done
                // Longer when a label stays inside: that is worth reading.
                try? await Task.sleep(for: .seconds(keepsLast ? 3 : 1.1))
                dismiss()
            } catch let failure as PrintFailure {
                phase = .failed(failure)
            } catch {
                phase = .failed(.other)
            }
        }
    }

    /// Every label of the batch, drawn for the tape, with how often it is wanted.
    private func pages(tapeMm: Int) -> [LabelPage] {
        batch.compactMap { entry in
            LabelRenderer.render(entry.content, tapeMm: tapeMm, format: format).map {
                LabelPage(image: $0, copies: batch.count == 1 ? copies : max(1, entry.copies))
            }
        }
    }

    /// Hands the labels to the system's print dialog, for any other printer.
    private func printWithSystem() {
        let pages = pages(tapeMm: 36)
        guard !pages.isEmpty else { return }
        let controller = UIPrintInteractionController.shared
        let info = UIPrintInfo(dictionary: nil)
        info.outputType = .grayscale
        info.jobName = content.title.isEmpty ? content.code : content.title
        controller.printInfo = info
        controller.printingItems = pages.flatMap { Array(repeating: UIImage(cgImage: $0.image), count: $0.copies) }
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
