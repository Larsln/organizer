import BRLMPrinterKit
import Flutter
import UIKit

/// Bridges the Brother Print SDK (BRLMPrinterKit v4) to Dart.
///
/// Channel `de.larsln.organizer/brother`:
/// - `search`  → printers reachable right now (paired Bluetooth + BLE scan)
/// - `pair`    → system Bluetooth accessory picker, then the paired printers
/// - `status`  → model and loaded tape of one printer
/// - `print`   → prints one PNG label on the loaded tape
///
/// Every SDK call blocks while it talks to the printer, so all of them run on
/// a private serial queue and answer on the main queue.
final class BrotherLabelPrinter {
  private let channel: FlutterMethodChannel
  private let queue = DispatchQueue(label: "de.larsln.organizer.brother")

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(
      name: "de.larsln.organizer/brother", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    let reply: (Any?) -> Void = { value in DispatchQueue.main.async { result(value) } }

    switch call.method {
    case "search":
      let bleSeconds = args["bleSeconds"] as? Double ?? 4
      queue.async { reply(self.search(bleSeconds: bleSeconds)) }
    case "pair":
      // The accessory picker is UI and has to start on the main queue.
      BRLMPrinterSearcher.startBluetoothAccessorySearch { searchResult in
        reply(searchResult.channels.map(Self.describe))
      }
    case "status":
      queue.async { reply(self.status(args)) }
    case "print":
      queue.async { reply(self.printLabel(args)) }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - Search

  private func search(bleSeconds: Double) -> [[String: Any]] {
    var found = BRLMPrinterSearcher.startBluetoothSearch().channels.map(Self.describe)

    let option = BRLMBLESearchOption()
    option.searchDuration = bleSeconds
    let ble = BRLMPrinterSearcher.startBLESearch(option, callback: nil)
    found.append(contentsOf: ble.channels.map(Self.describe))

    var seen = Set<String>()
    return found.filter { seen.insert("\($0["type"] ?? "")|\($0["address"] ?? "")").inserted }
  }

  private static func describe(_ channel: BRLMChannel) -> [String: Any] {
    let extra = channel.extraInfo as? [String: String] ?? [:]
    let model = extra[BRLMChannelExtraInfoKeyModelName as String] ?? ""
    let localName = extra[BRLMChannelExtraInfoKeyAdvertiseLocalName as String] ?? ""
    let type: String
    switch channel.channelType {
    case .bluetoothMFi: type = "bluetooth"
    case .bluetoothLowEnergy: type = "ble"
    case .wiFi: type = "wifi"
    @unknown default: type = "unknown"
    }
    return [
      "type": type,
      "address": channel.channelInfo,
      "model": model,
      "name": !model.isEmpty ? model : (!localName.isEmpty ? localName : channel.channelInfo),
    ]
  }

  // MARK: - Connection

  private func makeChannel(_ args: [String: Any]) -> BRLMChannel? {
    guard let address = args["address"] as? String, !address.isEmpty else { return nil }
    switch args["type"] as? String {
    case "bluetooth": return BRLMChannel(bluetoothSerialNumber: address)
    case "ble": return BRLMChannel(bleLocalName: address)
    case "wifi": return BRLMChannel(wifiIPAddress: address)
    default: return nil
    }
  }

  private func failure(_ error: String, _ detail: String = "") -> [String: Any] {
    ["ok": false, "error": error, "detail": detail]
  }

  /// Opens the channel, hands the driver to `body` and always closes again.
  private func withDriver(
    _ args: [String: Any], _ body: (BRLMPrinterDriver) -> [String: Any]
  ) -> [String: Any] {
    guard let channel = makeChannel(args) else { return failure("badArguments") }
    let opened = BRLMPrinterDriverGenerator.open(channel)
    guard opened.error.code == .noError, let driver = opened.driver else {
      return failure("connect", String(describing: opened.error.code.rawValue))
    }
    defer { driver.closeChannel() }
    return body(driver)
  }

  private struct Loaded {
    let model: BRLMPrinterModel
    let labelSize: BRLMPTPrintSettingsLabelSize?
    let tapeMm: Int
    let statusError: String?
  }

  private func load(_ driver: BRLMPrinterDriver, modelHint: String) -> Loaded? {
    let result = driver.getPrinterStatus()
    guard result.error.code == .noError, let status = result.status else { return nil }

    var model = status.model
    if model == .unknown, !modelHint.isEmpty {
      model = BRLMPrinterClassifier.transferEnum(from: modelHint)
    }

    var labelSize: BRLMPTPrintSettingsLabelSize?
    var tapeMm = 0
    if let media = status.mediaInfo {
      tapeMm = Int(media.width_mm)
      var succeeded = false
      let size = media.getPTLabelSize(&succeeded)
      if succeeded { labelSize = size }
    }
    return Loaded(
      model: model, labelSize: labelSize, tapeMm: tapeMm,
      statusError: Self.statusError(status.errorCode))
  }

  private static func statusError(_ code: BRLMPrinterStatusErrorCode) -> String? {
    switch code {
    case .noError: return nil
    case .noPaper: return "noTape"
    case .coverOpen: return "coverOpen"
    case .busy: return "busy"
    case .paperJam: return "jam"
    case .batteryEmpty, .batteryTrouble: return "battery"
    default: return "printer"
    }
  }

  // MARK: - Status

  private func status(_ args: [String: Any]) -> [String: Any] {
    withDriver(args) { driver in
      guard let loaded = load(driver, modelHint: args["model"] as? String ?? "") else {
        return failure("status")
      }
      var answer: [String: Any] = [
        "ok": true,
        "tapeMm": loaded.tapeMm,
        "tapeKnown": loaded.labelSize != nil,
        "isLabelPrinter":
          BRLMPrinterClassifier.classifyPrinterSeriese(from: loaded.model) == .PT,
      ]
      if let error = loaded.statusError { answer["printerError"] = error }
      return answer
    }
  }

  // MARK: - Print

  private func printLabel(_ args: [String: Any]) -> [String: Any] {
    guard let png = (args["png"] as? FlutterStandardTypedData)?.data,
      let image = UIImage(data: png)?.cgImage
    else { return failure("badArguments") }

    return withDriver(args) { driver in
      guard let loaded = load(driver, modelHint: args["model"] as? String ?? "") else {
        return failure("status")
      }
      if let error = loaded.statusError { return failure(error) }
      guard BRLMPrinterClassifier.classifyPrinterSeriese(from: loaded.model) == .PT,
        let settings = BRLMPTPrintSettings(defaultPrintSettingsWith: loaded.model)
      else { return failure("unsupportedModel") }
      guard let labelSize = loaded.labelSize else { return failure("unknownTape") }

      settings.labelSize = labelSize
      // The image is drawn lengthwise: its width runs along the tape.
      settings.printOrientation = .landscape
      settings.scaleMode = .fitPageAspect
      settings.halftone = .threshold
      settings.autoCut = args["autoCut"] as? Bool ?? true
      settings.halfCut = args["halfCut"] as? Bool ?? false
      settings.numCopies = UInt(max(1, args["copies"] as? Int ?? 1))

      let error = driver.printImage(with: image, settings: settings)
      if error.code == .noError { return ["ok": true, "tapeMm": loaded.tapeMm] }
      return failure(Self.printError(error.code), error.errorDescription)
    }
  }

  private static func printError(_ code: BRLMPrintErrorCode) -> String {
    switch code {
    case .printerStatusErrorPaperEmpty: return "noTape"
    case .printerStatusErrorCoverOpen: return "coverOpen"
    case .printerStatusErrorBusy: return "busy"
    case .printerStatusErrorPaperJam, .printerStatusErrorMediaCannotBeFed: return "jam"
    case .printerStatusErrorBatteryWeak: return "battery"
    case .printerStatusErrorPrinterTurnedOff, .printerStatusErrorCommunicationError,
      .channelTimeout, .channelErrorStreamStatusError:
      return "connect"
    case .setLabelSizeError: return "unknownTape"
    case .canceled: return "canceled"
    default: return "print"
    }
  }
}
