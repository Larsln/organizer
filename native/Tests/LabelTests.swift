import Testing
import UIKit
import Vision
@testable import Organizer

/// Reads the codes in an image with the system's barcode reader.
///
/// Returns nil where the reader does not exist: the simulator has none. The labels are then
/// only saved, and `Scripts/verify-labels.swift` reads them on the Mac.
private func decode(_ image: CGImage) -> [(symbology: VNBarcodeSymbology, text: String)]? {
    let request = VNDetectBarcodesRequest()
    request.symbologies = [.qr, .dataMatrix]
    do {
        try VNImageRequestHandler(cgImage: image).perform([request])
    } catch {
        return nil
    }
    return (request.results ?? []).compactMap { result in
        result.payloadStringValue.map { (result.symbology, $0) }
    }
}

/// Saves a label for looking at it, when the test run asks for that.
private func save(_ image: CGImage, as name: String) {
    guard let directory = ProcessInfo.processInfo.environment["LABEL_SHOT_DIR"] else { return }
    try? UIImage(cgImage: image).pngData()?.write(to: URL(fileURLWithPath: directory).appendingPathComponent("\(name).png"))
}

@MainActor
struct LabelTests {
    static let payloads = ["ORG:B:1", "ORG:C:42", "ORG:I:1234", "ORG:I:1679615", "ORG:B:98765432"]

    @Test func heightMatchesThePrintableDotsOfTheTape() {
        #expect(LabelRenderer.height(forTape: 36) == 454)
        #expect(LabelRenderer.height(forTape: 12) == 150)
        // Unknown width: nearest narrower tape, so nothing is cut off.
        #expect(LabelRenderer.height(forTape: 20) == 234)
        #expect(LabelRenderer.height(forTape: 1) == 48)
    }

    @Test(arguments: [36, 24, 18, 12, 9, 6], LabelFormat.allCases)
    func everyLabelIsReadable(tape: Int, format: LabelFormat) throws {
        for payload in Self.payloads {
            let content = LabelContent(data: payload, code: "2S", title: "Werkzeugkiste Keller")
            let image = try #require(LabelRenderer.render(content, tapeMm: tape, format: format))
            #expect(image.height == LabelRenderer.height(forTape: tape))
            save(image, as: "\(format.rawValue)_\(tape)_\(payload.replacingOccurrences(of: ":", with: "-"))")

            let wantsQR = format != .mini && tape >= LabelRenderer.wideTapeMm
            // Without a title the QR label is no wider than the tape; the Data Matrix label
            // has the short code next to it.
            if format == .code { #expect((image.width <= image.height) == wantsQR) }
            if format == .mini { #expect(image.width <= image.height) }
            guard let found = decode(image) else { continue }
            #expect(found.map(\.text) == [payload], "tape \(tape) mm, \(format), \(payload)")
            #expect(found.first?.symbology == (wantsQR ? .qr : .dataMatrix))
        }
    }

    @Test func aLongShortCodeStillLeavesTheQRReadable() throws {
        let content = LabelContent(data: "ORG:I:1679615", code: "ZZZZ", title: "")
        let image = try #require(LabelRenderer.render(content, tapeMm: 18, format: .code))
        save(image, as: "longcode_18_ORG-I-1679615")
        if let found = decode(image) { #expect(found.map(\.text) == ["ORG:I:1679615"]) }
    }

    @Test func textTooLongForTheFixedQRFallsBackToDataMatrix() throws {
        let content = LabelContent(data: "ORG:B:" + String(repeating: "7", count: 30), code: "X", title: "")
        let image = try #require(LabelRenderer.render(content, tapeMm: 36, format: .code))
        // Long, like every Data Matrix label with text; the QR label would be about square.
        #expect(image.width > image.height)
        if let found = decode(image) { #expect(found.first?.symbology == .dataMatrix) }
    }
}

struct CodeTests {
    @Test func numbersBecomeBase36() {
        #expect(ShortCode.encode(1) == "1")
        #expect(ShortCode.encode(35) == "Z")
        #expect(ShortCode.encode(36) == "10")
        #expect(ShortCode.encode(100) == "2S")
        #expect(ShortCode.decode("2s") == 100)
        #expect(ShortCode.decode("") == nil)
        #expect(ShortCode.decode("A-1") == nil)
        #expect(ShortCode.container("100") == "2S")
        #expect(ShortCode.container("keller") == "KELLER")
    }

    @Test func labelCodesAreParsed() {
        #expect(EntityCode("ORG:B:42") == EntityCode(kind: .box, number: "42"))
        #expect(EntityCode("ORG:I:7")?.text == "ORG:I:7")
        #expect(EntityCode("4006381333931") == nil)
        #expect(EntityCode("ORG:X:1") == nil)
        #expect(EntityCode("ORG:B:") == nil)
    }

    @Test func aBoxCannotMoveIntoItselfOrItsContents() throws {
        func box(_ id: String, parent: String? = nil) throws -> Box {
            let json = """
                {"id": "\(id)", "household_id": "h", "number": 1, "title": "\(id)", "description": "", \
                "categories": [], "cabinet_id": null, "parent_box_id": \(parent.map { "\"\($0)\"" } ?? "null")}
                """
            return try Backend.decoder.decode(Box.self, from: Data(json.utf8))
        }
        let boxes = [try box("crate"), try box("tray", parent: "crate"), try box("tin", parent: "tray"), try box("other")]
        #expect(InventoryAPI.targets(for: nil, among: boxes).count == 4)
        #expect(InventoryAPI.targets(for: "crate", among: boxes).map(\.id) == ["other"])
        #expect(InventoryAPI.targets(for: "tray", among: boxes).map(\.id) == ["crate", "other"])
    }

    @Test func answersOfTheServerAreRead() throws {
        let item = try Backend.decoder.decode(Item.self, from: Data("""
            {"id": "i", "household_id": "h", "number": 100, "title": "Hammer", "description": "", \
            "external_barcode": "", "categories": ["Werkzeug"], "tags": [], "quantity": 3, \
            "cabinet_id": "c", "box_id": null, "place_quantity": null, "hide_when_empty": true}
            """.utf8))
        #expect(item.code == "2S")
        #expect(item.quantity == 3)
        #expect(item.hideWhenEmpty)
        #expect(!item.hasLeftTheLists, "it still has pieces")
        #expect(item.cabinetId == "c")
        #expect(item.placeQuantity == nil)

        let history = try Backend.decoder.decode([HistoryEntry].self, from: Data("""
            [{"kind": "gone", "at": "2026-11-29T05:45:29.000000Z", "quantity": 2, "reason": "gifted", "note": "Anna"},
             {"kind": "taken_out", "at": "2026-11-28T05:45:29Z", "quantity": 2, "reason": null, "note": ""},
             {"kind": "gone", "at": "2026-11-27T05:45:29Z", "quantity": 1, "reason": "recycled", "note": ""}]
            """.utf8))
        #expect(history.map(\.kind) == [.gone, .takenOut, .gone])
        #expect(history[0].reason == .gifted)
        #expect(history[0].note == "Anna")
        // A reason a newer server knows and this app does not is shown without one.
        #expect(history[2].reason == nil)

        let expiring = try Backend.decoder.decode([ExpiringItem].self, from: Data("""
            [{"item_id": "i", "title": "Milch", "date": "2027-03-14"}]
            """.utf8))
        #expect(Timestamps.dayText(expiring[0].date) == "2027-03-14")
    }

    @Test func enteredValuesBecomeWhatTheServerStores() {
        #expect(FieldInput.text("  Ocker ").value == .string("Ocker"))
        #expect(FieldInput.text("   ").value == nil)
        #expect(FieldInput.number("2,5").value == .double(2.5))
        #expect(FieldInput.number("viel").value == nil)
        #expect(FieldInput.boolean(false).value == .bool(false))
        #expect(Place(cabinetId: "c").row == ["cabinet_id": .string("c"), "box_id": .null])
    }
}

struct ScannerTests {
    @Test func theFrameIsACentredSquare() {
        let frame = ScanFrame.rect(in: CGSize(width: 400, height: 800))
        #expect(frame == CGRect(x: 60, y: 260, width: 280, height: 280))
    }

    @Test func theScannerZoomsOnlyAsFarAsTheLensNeeds() {
        // A lens that is sharp from 20 cm on, 70° wide, 16:9: a 9-mm code spans a fifth of the
        // shorter side at 57 mm, so the picture is enlarged 3.5 times, which is over the limit.
        #expect(ScanZoom.factor(nearestSharpMm: 200, fieldOfViewDegrees: 70, shortToLongSide: 9.0 / 16) == ScanZoom.most)
        let moderate = ScanZoom.factor(nearestSharpMm: 120, fieldOfViewDegrees: 70, shortToLongSide: 9.0 / 16)
        #expect(abs(moderate - 2.1) < 0.01)
        // Sharp near enough, or the lens does not say: no zoom.
        #expect(ScanZoom.factor(nearestSharpMm: 50, fieldOfViewDegrees: 70, shortToLongSide: 9.0 / 16) == 1)
        #expect(ScanZoom.factor(nearestSharpMm: -1, fieldOfViewDegrees: 70, shortToLongSide: 9.0 / 16) == 1)
    }
}
