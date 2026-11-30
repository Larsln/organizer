import SwiftUI
import VisionKit

/// The camera reading codes inside a square frame.
///
/// Only what lies inside the frame counts, so a neighbouring label is not read by accident.
struct CodeScanner: UIViewControllerRepresentable {
    /// Called once for every code that comes into the frame.
    let onCode: (String) -> Void

    static var isAvailable: Bool {
        DataScannerViewController.isSupported && DataScannerViewController.isAvailable
    }

    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode()],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isGuidanceEnabled: false,
            isHighlightingEnabled: false
        )
        scanner.delegate = context.coordinator
        try? scanner.startScanning()
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.onCode = onCode
        // The frame of the overlay: a centred square, 70 % of the shorter side.
        let bounds = scanner.view.bounds
        let side = min(bounds.width, bounds.height) * ScanFrame.share
        if side > 0 {
            scanner.regionOfInterest = CGRect(
                x: bounds.midX - side / 2, y: bounds.midY - side / 2, width: side, height: side)
        }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var onCode: (String) -> Void
        private var last: (text: String, at: Date)?

        init(onCode: @escaping (String) -> Void) { self.onCode = onCode }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            for case .barcode(let barcode) in addedItems {
                guard let text = barcode.payloadStringValue, !text.isEmpty else { continue }
                // The same label stays in view for a moment; report it once.
                if let last, last.text == text, Date.now.timeIntervalSince(last.at) < 2 { continue }
                last = (text, .now)
                onCode(text)
            }
        }
    }
}

enum ScanFrame {
    /// The share of the shorter side of the camera picture that the frame takes.
    static let share: CGFloat = 0.7
}

/// Darkens the camera picture outside the frame and outlines it.
struct ScanFrameOverlay: View {
    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height) * ScanFrame.share
            let frame = CGRect(
                x: (geometry.size.width - side) / 2, y: (geometry.size.height - side) / 2, width: side, height: side)
            ZStack {
                Path { path in
                    path.addRect(CGRect(origin: .zero, size: geometry.size))
                    path.addRoundedRect(in: frame, cornerSize: CGSize(width: 14, height: 14))
                }
                .fill(.black.opacity(0.55), style: FillStyle(eoFill: true))
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(.white, lineWidth: 3)
                    .frame(width: side, height: side)
                    .position(x: frame.midX, y: frame.midY)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A screen that reads one code and hands it back. Where there is no camera, or when a label
/// is damaged, the code can be typed instead.
struct ScanSheet: View {
    let title: String
    /// Returns true when the code was what the caller wanted; the sheet then closes.
    let onCode: (String) async -> Bool

    @Environment(\.dismiss) private var dismiss
    @State private var typed = ""
    @State private var isChecking = false
    @State private var rejected = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black
                if CodeScanner.isAvailable {
                    CodeScanner { text in handle(text) }
                    ScanFrameOverlay()
                } else {
                    ContentUnavailableView(
                        "Keine Kamera verfügbar", systemImage: "camera.slash",
                        description: Text("Tippe den Code vom Etikett unten ein."))
                }
            }
            .ignoresSafeArea()
            .safeAreaInset(edge: .bottom) { typing }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Schließen", systemImage: "xmark") { dismiss() }
                }
            }
        }
        // The camera picture is dark; the glass on it reads best in the dark look.
        .environment(\.colorScheme, .dark)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }

    /// The field for typing a code, floating on the camera picture.
    private var typing: some View {
        VStack(spacing: 10) {
            if rejected {
                Text("Dieser Code passt hier nicht.")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .glassEffect(.regular.tint(.danger), in: .capsule)
            }
            GlassEffectContainer(spacing: 10) {
                HStack(spacing: 10) {
                    TextField("Code eintippen", text: $typed)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .submitLabel(.go)
                        .onSubmit(submitTyped)
                        .accessibilityIdentifier("scan-typed")
                        .padding(.horizontal, 20)
                        .frame(height: 52)
                        .glassEffect(.regular.interactive(), in: .capsule)
                    Button("Öffnen", systemImage: "arrow.up", action: submitTyped)
                        .labelStyle(.iconOnly)
                        .font(.headline)
                        .buttonStyle(.glassProminent)
                        .buttonBorderShape(.circle)
                        .controlSize(.large)
                        .disabled(typed.trimmingCharacters(in: .whitespaces).isEmpty || isChecking)
                        .accessibilityIdentifier("scan-submit")
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private func submitTyped() {
        handle(typed.trimmingCharacters(in: .whitespaces))
    }

    private func handle(_ text: String) {
        guard !text.isEmpty, !isChecking else { return }
        isChecking = true
        Task {
            if await onCode(text) {
                dismiss()
            } else {
                rejected = true
                isChecking = false
            }
        }
    }
}
