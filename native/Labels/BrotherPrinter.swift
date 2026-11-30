@preconcurrency import BRLMPrinterKit
import Foundation
import UIKit

/// A Brother printer as the search found it.
struct LabelPrinter: Codable, Hashable, Sendable, Identifiable {
    enum Link: String, Codable, Sendable { case bluetooth, ble, wifi }

    let link: Link
    /// Serial number, BLE name or IP address, depending on the link.
    let address: String
    let model: String
    let name: String

    var id: String { "\(link.rawValue)|\(address)" }
}

/// Why printing did not work, in terms a person can act on.
enum PrintFailure: Error, Sendable {
    case connect, noTape, coverOpen, busy, jam, battery, unknownTape, unsupportedModel, canceled, other
}

/// One label and how often it is printed.
struct LabelPage: Sendable {
    let image: CGImage
    let copies: Int
}

/// What the printer reports about itself before printing.
struct PrinterState: Sendable {
    let tapeMm: Int
}

/// Talks to Brother P-touch label printers through the Brother Print SDK.
///
/// Every SDK call blocks while it talks to the printer, so all of them run on one background
/// queue, one after the other.
actor BrotherPrinter {
    static let shared = BrotherPrinter()

    private static let savedKey = "brother_printer"

    // MARK: Remembered printer

    nonisolated var saved: LabelPrinter? {
        UserDefaults.standard.data(forKey: Self.savedKey).flatMap { try? JSONDecoder().decode(LabelPrinter.self, from: $0) }
    }

    nonisolated func remember(_ printer: LabelPrinter?) {
        if let printer, let data = try? JSONEncoder().encode(printer) {
            UserDefaults.standard.set(data, forKey: Self.savedKey)
        } else {
            UserDefaults.standard.removeObject(forKey: Self.savedKey)
        }
    }

    // MARK: Search

    /// Printers that are reachable right now: paired Bluetooth printers that are switched on,
    /// plus a BLE scan.
    func search(bleSeconds: TimeInterval = 4) -> [LabelPrinter] {
        var found = BRLMPrinterSearcher.startBluetoothSearch().channels.map(Self.describe)
        let option = BRLMBLESearchOption()
        option.searchDuration = bleSeconds
        found += BRLMPrinterSearcher.startBLESearch(option, callback: nil).channels.map(Self.describe)
        var seen = Set<String>()
        return found.filter { seen.insert($0.id).inserted }
    }

    /// Opens the system dialog for pairing a Bluetooth printer.
    @MainActor
    static func pair() async -> [LabelPrinter] {
        await withCheckedContinuation { continuation in
            BRLMPrinterSearcher.startBluetoothAccessorySearch { result in
                continuation.resume(returning: result.channels.map(describe))
            }
        }
    }

    private static func describe(_ channel: BRLMChannel) -> LabelPrinter {
        let extra = channel.extraInfo as? [String: String] ?? [:]
        let model = extra[BRLMChannelExtraInfoKeyModelName as String] ?? ""
        let localName = extra[BRLMChannelExtraInfoKeyAdvertiseLocalName as String] ?? ""
        let link: LabelPrinter.Link = switch channel.channelType {
        case .bluetoothMFi: .bluetooth
        case .bluetoothLowEnergy: .ble
        default: .wifi
        }
        return LabelPrinter(
            link: link, address: channel.channelInfo, model: model,
            name: !model.isEmpty ? model : (!localName.isEmpty ? localName : channel.channelInfo))
    }

    // MARK: Printing

    /// Reads which tape is loaded.
    func state(of printer: LabelPrinter) throws -> PrinterState {
        try withDriver(printer) { driver in
            PrinterState(tapeMm: try load(driver, hint: printer.model).tapeMm)
        }
    }

    /// Prints label bitmaps on the tape that is loaded, all of them in one job.
    ///
    /// Before the first label of a job the printer pushes out the blank tape that lies between
    /// its print head and its cutter. Labels printed together share that lead, so one job wastes
    /// the least tape. With `keepingLastInPrinter` the last label is not pushed out and cut
    /// either: it waits in the printer and the next job continues right behind it.
    func print(_ pages: [LabelPage], keepingLastInPrinter: Bool = false, on printer: LabelPrinter) throws {
        guard let first = pages.first else { return }
        try withDriver(printer) { driver in
            let loaded = try load(driver, hint: printer.model)
            guard BRLMPrinterClassifier.classifyPrinterSeriese(from: loaded.model) == .PT,
                  let settings = BRLMPTPrintSettings(defaultPrintSettingsWith: loaded.model)
            else { throw PrintFailure.unsupportedModel }
            settings.labelSize = loaded.labelSize
            // The image is drawn lengthwise: its width runs along the tape.
            settings.printOrientation = .landscape
            settings.scaleMode = .fitPageAspect
            settings.halftone = .threshold
            settings.autoCut = true
            settings.halfCut = false
            settings.chainPrint = keepingLastInPrinter

            let error: BRLMPrintError
            if pages.count == 1 {
                settings.numCopies = UInt(max(1, first.copies))
                error = driver.printImage(with: first.image, settings: settings)
            } else {
                // Several different labels go to the printer as files, each as often as wanted.
                let folder = FileManager.default.temporaryDirectory
                    .appendingPathComponent("labels-\(UUID().uuidString)", isDirectory: true)
                try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                defer { try? FileManager.default.removeItem(at: folder) }
                var files: [URL] = []
                for (index, page) in pages.enumerated() {
                    let file = folder.appendingPathComponent("\(index).png")
                    guard let data = UIImage(cgImage: page.image).pngData(), (try? data.write(to: file)) != nil else {
                        throw PrintFailure.other
                    }
                    files += Array(repeating: file, count: max(1, page.copies))
                }
                error = driver.printImage(with: files, settings: settings)
            }
            switch error.code {
            case .noError: return
            case .printerStatusErrorPaperEmpty: throw PrintFailure.noTape
            case .printerStatusErrorCoverOpen: throw PrintFailure.coverOpen
            case .printerStatusErrorBusy: throw PrintFailure.busy
            case .printerStatusErrorPaperJam, .printerStatusErrorMediaCannotBeFed: throw PrintFailure.jam
            case .printerStatusErrorBatteryWeak: throw PrintFailure.battery
            case .printerStatusErrorPrinterTurnedOff, .printerStatusErrorCommunicationError,
                 .channelTimeout, .channelErrorStreamStatusError:
                throw PrintFailure.connect
            case .setLabelSizeError: throw PrintFailure.unknownTape
            case .canceled: throw PrintFailure.canceled
            default: throw PrintFailure.other
            }
        }
    }

    private struct Loaded {
        let model: BRLMPrinterModel
        let labelSize: BRLMPTPrintSettingsLabelSize
        let tapeMm: Int
    }

    private func load(_ driver: BRLMPrinterDriver, hint: String) throws -> Loaded {
        let result = driver.getPrinterStatus()
        guard result.error.code == .noError, let status = result.status else { throw PrintFailure.connect }
        switch status.errorCode {
        case .noError: break
        case .noPaper: throw PrintFailure.noTape
        case .coverOpen: throw PrintFailure.coverOpen
        case .busy: throw PrintFailure.busy
        case .paperJam: throw PrintFailure.jam
        case .batteryEmpty, .batteryTrouble: throw PrintFailure.battery
        default: throw PrintFailure.other
        }
        var model = status.model
        if model == .unknown, !hint.isEmpty { model = BRLMPrinterClassifier.transferEnum(from: hint) }
        guard BRLMPrinterClassifier.classifyPrinterSeriese(from: model) == .PT else {
            throw PrintFailure.unsupportedModel
        }
        guard let media = status.mediaInfo else { throw PrintFailure.unknownTape }
        var succeeded = false
        let labelSize = media.getPTLabelSize(&succeeded)
        guard succeeded else { throw PrintFailure.unknownTape }
        return Loaded(model: model, labelSize: labelSize, tapeMm: Int(media.width_mm))
    }

    /// Opens the connection, hands the driver to `body` and always closes it again.
    private func withDriver<T>(_ printer: LabelPrinter, _ body: (BRLMPrinterDriver) throws -> T) throws -> T {
        let channel: BRLMChannel = switch printer.link {
        case .bluetooth: BRLMChannel(bluetoothSerialNumber: printer.address)
        case .ble: BRLMChannel(bleLocalName: printer.address)
        case .wifi: BRLMChannel(wifiIPAddress: printer.address)
        }
        let opened = BRLMPrinterDriverGenerator.open(channel)
        guard opened.error.code == .noError, let driver = opened.driver else { throw PrintFailure.connect }
        defer { driver.closeChannel() }
        return try body(driver)
    }
}
