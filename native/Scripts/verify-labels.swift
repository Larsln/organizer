#!/usr/bin/env swift
// Reads the labels the unit tests saved and checks that each one scans to the content in its
// file name. The simulator has no barcode reader, so this runs on the Mac.
//
// Usage: TEST_RUNNER_LABEL_SHOT_DIR=<dir> xcodebuild … test, then
//        swift Scripts/verify-labels.swift <dir>

import AppKit
import Foundation
import Vision

let directory = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? ".")
let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil))?
    .filter { $0.pathExtension == "png" }.sorted { $0.lastPathComponent < $1.lastPathComponent } ?? []
var failures = 0
for file in files {
    // <format>_<tape>_<content with ':' written as '-'>.png
    let parts = file.deletingPathExtension().lastPathComponent.split(separator: "_", maxSplits: 2)
    guard parts.count == 3, let tape = Int(parts[1]),
          let image = NSImage(contentsOf: file)?.cgImage(forProposedRect: nil, context: nil, hints: nil)
    else { continue }
    let expected = parts[2].replacingOccurrences(of: "-", with: ":")
    let wantsQR = parts[0] != "mini" && tape >= 18 && expected.utf8.count <= 24
    let request = VNDetectBarcodesRequest()
    request.symbologies = [.qr, .dataMatrix]
    try? VNImageRequestHandler(cgImage: image).perform([request])
    let found = request.results ?? []
    let ok = found.count == 1 && found[0].payloadStringValue == expected
        && found[0].symbology == (wantsQR ? .qr : .dataMatrix)
    if !ok {
        failures += 1
        print("FAILED \(file.lastPathComponent): \(found.map { "\($0.symbology.rawValue) \($0.payloadStringValue ?? "?")" })")
    }
}
print("\(files.count - failures) of \(files.count) labels read correctly")
exit(failures == 0 && !files.isEmpty ? 0 : 1)
