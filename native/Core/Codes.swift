import Foundation

/// The short codes printed on labels: entity numbers written in base 36.
enum ShortCode {
    private static let digits = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ")

    /// `100` becomes `2S`.
    static func encode(_ number: Int) -> String {
        guard number > 0 else { return "0" }
        var rest = number
        var text = ""
        while rest > 0 {
            text.insert(digits[rest % 36], at: text.startIndex)
            rest /= 36
        }
        return text
    }

    /// `2S` becomes `100`; nil for anything that is not a positive base-36 number.
    static func decode(_ code: String) -> Int? {
        guard !code.isEmpty else { return nil }
        var result = 0
        for character in code.uppercased() {
            guard let index = digits.firstIndex(of: character) else { return nil }
            let (product, overflowed) = result.multipliedReportingOverflow(by: 36)
            guard !overflowed else { return nil }
            result = product + index
        }
        return result > 0 ? result : nil
    }

    /// The code of a cabinet or box. Their numbers are stored as text; one that is not a number
    /// was entered by hand and is shown as it is.
    static func container(_ number: String) -> String {
        Int(number).map(encode) ?? number.uppercased()
    }
}

/// What a label's code stands for.
enum EntityKind: String, Sendable, CaseIterable {
    case cabinet = "C"
    case box = "B"
    case item = "I"
}

/// The content of a label's code, such as `ORG:B:42`.
struct EntityCode: Equatable, Sendable {
    let kind: EntityKind
    let number: String

    var text: String { "ORG:\(kind.rawValue):\(number)" }

    init(kind: EntityKind, number: String) {
        self.kind = kind
        self.number = number
    }

    /// Nil for anything that is not one of the app's own codes, e.g. a product barcode.
    init?(_ text: String) {
        let parts = text.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0] == "ORG", let kind = EntityKind(rawValue: String(parts[1])),
              !parts[2].isEmpty
        else { return nil }
        self.kind = kind
        self.number = String(parts[2])
    }
}
