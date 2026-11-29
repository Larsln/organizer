import UIKit

/// What a printed label shows.
enum LabelFormat: String, CaseIterable, Sendable {
    /// Code with the short code and the title.
    case full
    /// Code with the short code, no title.
    case code
    /// Only a Data Matrix code, as small as the tape allows.
    case mini
}

/// What goes on a label.
struct LabelContent: Sendable {
    /// The content of the scannable code, such as `ORG:B:42`.
    let data: String
    /// The short code a person reads and types.
    let code: String
    /// Printed only with `LabelFormat.full`.
    let title: String
}

/// Draws the label for a Brother TZe tape as a black-and-white bitmap.
///
/// The design depends on the tape that is loaded. A wide tape (18 mm and up) has room for a QR
/// code whose error correction survives the short code printed into its middle, with the title
/// below it. On a narrow tape that number would be unreadably small, so it goes next to a Data
/// Matrix code, which needs fewer and therefore larger modules.
///
/// The bitmap is as high as the tape's printable area on a 360 dpi print head (PT-E920BT,
/// PT-P910BT, PT-P900 family), so those printers do not rescale it and the modules stay sharp.
/// Its width runs along the tape.
@MainActor
enum LabelRenderer {
    /// Tapes from this width on get the QR design.
    static let wideTapeMm = 18

    /// Printable dots across the tape for each TZe width in millimetres.
    private static let printableDots: [(mm: Int, dots: Int)] = [
        (4, 48), (6, 64), (9, 106), (12, 150), (18, 234), (24, 320), (36, 454),
    ]

    /// Dots across the tape, falling back to the nearest narrower tape so nothing is cut off.
    static func height(forTape mm: Int) -> Int {
        printableDots.last { $0.mm <= mm }?.dots ?? printableDots[0].dots
    }

    static func render(_ content: LabelContent, tapeMm: Int, format: LabelFormat) -> CGImage? {
        let height = CGFloat(height(forTape: tapeMm))
        let title = format == .full && !content.title.isEmpty ? content.title : nil

        if format != .mini, tapeMm >= wideTapeMm, let qr = QRCode.encode(content.data) {
            return wide(qr, code: content.code, title: title, height: height)
        }
        guard let matrix = DataMatrix.encode(content.data) else { return nil }
        if format == .mini { return mini(matrix, height: height) }
        return narrow(matrix, code: content.code, title: title, height: height)
    }

    // MARK: Layouts

    /// Only the Data Matrix code.
    private static func mini(_ grid: ModuleGrid, height: CGFloat) -> CGImage? {
        let symbol = Symbol2D(grid, quiet: 1, fitting: height)
        return draw(width: symbol.side, height: height) { _ in
            symbol.draw(at: CGPoint(x: 0, y: floor((height - symbol.side) / 2)))
        }
    }

    /// QR code with the short code in its middle, title underneath.
    private static func wide(_ grid: ModuleGrid, code: String, title: String?, height: CGFloat) -> CGImage? {
        let titleFont = UIFont.systemFont(ofSize: (height * 0.15).rounded(), weight: .bold)
        let titleHeight = title == nil ? 0 : ceil(titleFont.lineHeight * 1.1)
        let symbol = Symbol2D(grid, quiet: 2, fitting: height - titleHeight)
        let titleText = title.map { fitted($0, font: titleFont, maxWidth: symbol.side * 2.2) }
        let width = max(symbol.side, ceil(titleText?.size().width ?? 0))

        return draw(width: width, height: height) { context in
            let origin = CGPoint(
                x: floor((width - symbol.side) / 2), y: floor((height - titleHeight - symbol.side) / 2))
            symbol.draw(at: origin)

            // The badge covers whole modules in the middle of the symbol.
            let badge = symbol.centreBadge.offsetBy(dx: origin.x, dy: origin.y)
            context.setFillColor(UIColor.white.cgColor)
            context.fill(badge)
            var font = UIFont.monospacedSystemFont(ofSize: badge.height * 0.86, weight: .bold)
            var text = NSAttributedString(string: code, attributes: [.font: font, .foregroundColor: UIColor.black])
            if text.size().width > badge.width * 0.92 {
                font = font.withSize(font.pointSize * badge.width * 0.92 / text.size().width)
                text = NSAttributedString(string: code, attributes: [.font: font, .foregroundColor: UIColor.black])
            }
            let size = text.size()
            text.draw(at: CGPoint(x: badge.midX - size.width / 2, y: badge.midY - size.height / 2))

            if let titleText {
                titleText.draw(at: CGPoint(x: (width - titleText.size().width) / 2, y: height - titleHeight))
            }
        }
    }

    /// Data Matrix code, short code and title next to each other.
    private static func narrow(_ grid: ModuleGrid, code: String, title: String?, height: CGFloat) -> CGImage? {
        let symbol = Symbol2D(grid, quiet: 1, fitting: height)
        let gap = (height * 0.14).rounded()
        let codeText = NSAttributedString(string: code, attributes: [
            .font: UIFont.monospacedSystemFont(ofSize: height * 0.6, weight: .bold),
            .foregroundColor: UIColor.black,
        ])
        let titleText = title.map {
            fitted($0, font: .systemFont(ofSize: height * 0.44, weight: .bold), maxWidth: height * 7)
        }
        let width = ceil(symbol.side + gap + codeText.size().width
            + (titleText.map { gap + $0.size().width } ?? 0) + gap)

        return draw(width: width, height: height) { _ in
            symbol.draw(at: CGPoint(x: 0, y: floor((height - symbol.side) / 2)))
            var x = symbol.side + gap
            codeText.draw(at: CGPoint(x: x, y: (height - codeText.size().height) / 2))
            if let titleText {
                x += codeText.size().width + gap
                titleText.draw(at: CGPoint(x: x, y: (height - titleText.size().height) / 2))
            }
        }
    }

    // MARK: Drawing

    /// Text in one line, shortened with an ellipsis when it is wider than `maxWidth`.
    private static func fitted(_ text: String, font: UIFont, maxWidth: CGFloat) -> NSAttributedString {
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.black]
        var shown = text
        var result = NSAttributedString(string: shown, attributes: attributes)
        while result.size().width > maxWidth, shown.count > 1 {
            shown = String(shown.dropLast(2)).trimmingCharacters(in: .whitespaces) + "…"
            result = NSAttributedString(string: shown, attributes: attributes)
        }
        return result
    }

    private static func draw(width: CGFloat, height: CGFloat, _ body: (CGContext) -> Void) -> CGImage? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let size = CGSize(width: max(1, ceil(width)), height: max(1, ceil(height)))
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            UIColor.white.setFill()
            renderer.fill(CGRect(origin: .zero, size: size))
            body(renderer.cgContext)
        }.cgImage
    }
}

/// A 2D code laid out on whole printer dots, quiet zone included.
@MainActor
private struct Symbol2D {
    let grid: ModuleGrid
    let dotsPerModule: CGFloat
    let quiet: CGFloat

    /// Edge length in dots including the quiet zone.
    var side: CGFloat { CGFloat(grid.size) * dotsPerModule + 2 * quiet }

    init(_ grid: ModuleGrid, quiet modules: Int, fitting maxSide: CGFloat) {
        self.grid = grid
        dotsPerModule = max(1, floor(maxSide / CGFloat(grid.size + 2 * modules)))
        quiet = CGFloat(modules) * dotsPerModule
    }

    func draw(at origin: CGPoint) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        context.saveGState()
        context.setShouldAntialias(false)
        context.setFillColor(UIColor.black.cgColor)
        for row in 0..<grid.size {
            for column in 0..<grid.size where grid[row, column] {
                context.fill(CGRect(
                    x: origin.x + quiet + CGFloat(column) * dotsPerModule,
                    y: origin.y + quiet + CGFloat(row) * dotsPerModule,
                    width: dotsPerModule, height: dotsPerModule))
            }
        }
        context.restoreGState()
    }

    /// The area in the middle that may be covered: about 38 % of the width and 24 % of the
    /// height, snapped to whole modules.
    var centreBadge: CGRect {
        func odd(_ value: Double) -> Int {
            let rounded = Int(value.rounded())
            return rounded % 2 == 1 ? rounded : rounded + 1
        }
        let width = odd(Double(grid.size) * 0.38), height = odd(Double(grid.size) * 0.24)
        return CGRect(
            x: quiet + CGFloat((grid.size - width) / 2) * dotsPerModule,
            y: quiet + CGFloat((grid.size - height) / 2) * dotsPerModule,
            width: CGFloat(width) * dotsPerModule, height: CGFloat(height) * dotsPerModule)
    }
}
