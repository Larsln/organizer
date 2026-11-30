@preconcurrency import AVFoundation
import SwiftUI

/// The camera reading codes inside a square frame.
///
/// Where the phone has a lens for close-ups, the camera changes to it by itself when a label
/// comes near: very small codes are only sharp that close. On a phone with one lens the picture
/// is zoomed in instead, just far enough that a small label is sharp where it fills a good part
/// of the frame. Only a code whose middle lies inside the frame counts, so a neighbouring label
/// is not read by accident.
struct CodeScanner: UIViewControllerRepresentable {
    /// Called once for every code that comes into the frame.
    let onCode: (String) -> Void

    /// False where there is no camera, as in the simulator.
    static var isAvailable: Bool { Camera.lens != nil }

    func makeUIViewController(context: Context) -> ScannerViewController {
        ScannerViewController(onCode: onCode)
    }

    func updateUIViewController(_ scanner: ScannerViewController, context: Context) {
        scanner.onCode = onCode
    }
}

enum ScanFrame {
    /// The share of the shorter side of the camera picture that the frame takes.
    static let share: CGFloat = 0.7

    /// The frame inside a picture of the given size: a centred square.
    static func rect(in size: CGSize) -> CGRect {
        let side = min(size.width, size.height) * share
        return CGRect(x: (size.width - side) / 2, y: (size.height - side) / 2, width: side, height: side)
    }
}

/// Shows the camera picture and reports the code in the frame.
final class ScannerViewController: UIViewController {
    var onCode: (String) -> Void

    private let camera = Camera()
    private var last: (text: String, at: Date)?

    init(onCode: @escaping (String) -> Void) {
        self.onCode = onCode
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    private var preview: AVCaptureVideoPreviewLayer { (view as! PreviewView).previewLayer }

    override func loadView() {
        let view = PreviewView()
        view.backgroundColor = .black
        view.previewLayer.videoGravity = .resizeAspectFill
        view.previewLayer.session = camera.session
        self.view = view
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        camera.start(reportingTo: self)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        camera.stop()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        turnPicture()
    }

    /// Keeps the picture upright when the device is turned (iPad).
    fileprivate func turnPicture() {
        guard let connection = preview.connection, let scene = view.window?.windowScene else { return }
        let angle: CGFloat = switch scene.effectiveGeometry.interfaceOrientation {
        case .landscapeRight: 0
        case .portraitUpsideDown: 270
        case .landscapeLeft: 180
        default: 90
        }
        if connection.isVideoRotationAngleSupported(angle) { connection.videoRotationAngle = angle }
    }

    private final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}

extension ScannerViewController: @preconcurrency AVCaptureMetadataOutputObjectsDelegate {
    func metadataOutput(
        _ output: AVCaptureMetadataOutput, didOutput objects: [AVMetadataObject], from connection: AVCaptureConnection
    ) {
        let frame = ScanFrame.rect(in: view.bounds.size)
        let middle = CGPoint(x: frame.midX, y: frame.midY)

        // Of the codes whose middle lies in the frame, the one nearest to its centre.
        var best: (text: String, distance: CGFloat)?
        for object in objects {
            guard let code = preview.transformedMetadataObject(for: object) as? AVMetadataMachineReadableCodeObject,
                  let text = code.stringValue, !text.isEmpty
            else { continue }
            let centre = CGPoint(x: code.bounds.midX, y: code.bounds.midY)
            guard frame.contains(centre) else { continue }
            let distance = hypot(centre.x - middle.x, centre.y - middle.y)
            if best == nil || distance < best!.distance { best = (text, distance) }
        }
        guard let text = best?.text else { return }

        // The same label stays in view for a moment; report it once.
        if let last, last.text == text, Date.now.timeIntervalSince(last.at) < 2 { return }
        last = (text, .now)
        onCode(text)
    }
}

/// The capture session. Its set-up and its start block, so they run on a queue of their own.
private final class Camera: @unchecked Sendable {
    let session = AVCaptureSession()

    private let output = AVCaptureMetadataOutput()
    private let queue = DispatchQueue(label: "de.larsln.organizer.scanner")

    /// The camera on the back: the group of lenses that includes the one for close-ups where
    /// the phone has it, the main lens alone otherwise.
    static var lens: AVCaptureDevice? {
        AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInTripleCamera, .builtInDualWideCamera, .builtInWideAngleCamera],
            mediaType: .video, position: .back
        ).devices.first
    }

    /// The codes on the app's own labels and the common product codes.
    private static let wanted: [AVMetadataObject.ObjectType] = [
        .dataMatrix, .qr, .ean13, .ean8, .upce, .code128, .code39, .code93, .itf14, .interleaved2of5, .pdf417, .aztec,
    ]

    func start(reportingTo delegate: ScannerViewController) {
        queue.async { [self] in
            if session.inputs.isEmpty { setUp(reportingTo: delegate) }
            if !session.inputs.isEmpty, !session.isRunning { session.startRunning() }
            Task { @MainActor in delegate.turnPicture() }
        }
    }

    func stop() {
        queue.async { [self] in
            if session.isRunning { session.stopRunning() }
        }
    }

    private func setUp(reportingTo delegate: ScannerViewController) {
        guard let lens = Self.lens, let input = try? AVCaptureDeviceInput(device: lens) else { return }
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        // More pixels per label: small codes are read from further away.
        if session.canSetSessionPreset(.hd4K3840x2160) { session.sessionPreset = .hd4K3840x2160 }
        guard session.canAddInput(input), session.canAddOutput(output) else { return }
        session.addInput(input)
        session.addOutput(output)
        output.setMetadataObjectsDelegate(delegate, queue: .main)
        output.metadataObjectTypes = Self.wanted.filter(output.availableMetadataObjectTypes.contains)
        prepare(lens)
    }

    /// Focus for what is near, and enough zoom that a small label can be read where it is sharp.
    private func prepare(_ lens: AVCaptureDevice) {
        guard (try? lens.lockForConfiguration()) != nil else { return }
        defer { lens.unlockForConfiguration() }
        if lens.isFocusModeSupported(.continuousAutoFocus) { lens.focusMode = .continuousAutoFocus }
        if lens.isAutoFocusRangeRestrictionSupported { lens.autoFocusRangeRestriction = .near }
        if lens.isVirtualDevice {
            // The picture of the main lens; the system changes to the close-up lens when the
            // label is nearer than the main lens can focus, and keeps the framing.
            if lens.primaryConstituentDeviceSwitchingBehavior != .unsupported {
                lens.setPrimaryConstituentDeviceSwitchingBehavior(.auto, restrictedSwitchingBehaviorConditions: [])
            }
            let main = lens.virtualDeviceSwitchOverVideoZoomFactors.first.map { CGFloat(truncating: $0) } ?? 1
            lens.videoZoomFactor = min(max(main, lens.minAvailableVideoZoomFactor), lens.maxAvailableVideoZoomFactor)
            return
        }
        let size = lens.activeFormat.formatDescription.dimensions
        let zoom = ScanZoom.factor(
            nearestSharpMm: lens.minimumFocusDistance, fieldOfViewDegrees: Double(lens.activeFormat.videoFieldOfView),
            shortToLongSide: Double(min(size.width, size.height)) / Double(max(size.width, size.height)))
        lens.videoZoomFactor = min(max(CGFloat(zoom), lens.minAvailableVideoZoomFactor), lens.maxAvailableVideoZoomFactor)
    }
}

/// How far the scanner zooms in on a phone that has no lens for close-ups.
enum ScanZoom {
    /// The side of the code on a 12-mm label, the usual tape for items, in millimetres.
    static let smallestCodeMm = 9.0
    /// How much of the picture's shorter side such a code should span where the lens is sharp.
    static let wantedShare = 0.2
    /// Beyond this the picture shakes too much to aim.
    static let most = 3.0

    /// The zoom at which a code of `smallestCodeMm` spans `wantedShare` of the picture's shorter
    /// side when it is held at the nearest distance the lens can focus on. 1 when the lens can
    /// focus near enough anyway, or does not say how near it can.
    static func factor(nearestSharpMm: Int, fieldOfViewDegrees: Double, shortToLongSide: Double) -> Double {
        guard nearestSharpMm > 0, fieldOfViewDegrees > 0, shortToLongSide > 0 else { return 1 }
        // The shorter side shows this many millimetres per millimetre of distance.
        let shortSidePerDistance = 2 * tan(fieldOfViewDegrees / 2 * .pi / 180) * shortToLongSide
        let distanceWithoutZoom = smallestCodeMm / wantedShare / shortSidePerDistance
        return min(max(Double(nearestSharpMm) / distanceWithoutZoom, 1), most)
    }
}

/// Darkens the camera picture outside the frame and outlines it.
struct ScanFrameOverlay: View {
    var body: some View {
        GeometryReader { geometry in
            let frame = ScanFrame.rect(in: geometry.size)
            ZStack {
                Path { path in
                    path.addRect(CGRect(origin: .zero, size: geometry.size))
                    path.addRoundedRect(in: frame, cornerSize: CGSize(width: 14, height: 14))
                }
                .fill(.black.opacity(0.55), style: FillStyle(eoFill: true))
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(.white, lineWidth: 3)
                    .frame(width: frame.width, height: frame.height)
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
    @State private var access = AVCaptureDevice.authorizationStatus(for: .video)

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black
                if !CodeScanner.isAvailable {
                    ContentUnavailableView(
                        "Keine Kamera verfügbar", systemImage: "camera.slash",
                        description: Text("Tippe den Code vom Etikett unten ein."))
                } else if access == .authorized {
                    CodeScanner { text in handle(text) }
                    ScanFrameOverlay()
                } else if access != .notDetermined {
                    ContentUnavailableView {
                        Label("Kein Zugriff auf die Kamera", systemImage: "camera.slash")
                    } description: {
                        Text("Erlaube Organizer die Kamera in den Einstellungen, oder tippe den Code vom Etikett unten ein.")
                    } actions: {
                        Button("Einstellungen öffnen") {
                            if let settings = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(settings)
                            }
                        }
                    }
                }
            }
            .ignoresSafeArea()
            .task {
                // The first scan asks for the camera; the picture appears once the answer is in.
                guard CodeScanner.isAvailable, access == .notDetermined else { return }
                access = await AVCaptureDevice.requestAccess(for: .video) ? .authorized : .denied
            }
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
