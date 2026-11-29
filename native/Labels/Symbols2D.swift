import Foundation

/// A square 2D code as a grid of dark and light modules, without quiet zone.
struct ModuleGrid: Equatable, Sendable {
    let size: Int
    private(set) var dark: [Bool]

    init(size: Int) {
        self.size = size
        dark = Array(repeating: false, count: size * size)
    }

    subscript(row: Int, column: Int) -> Bool {
        get { dark[row * size + column] }
        set { dark[row * size + column] = newValue }
    }
}

/// Arithmetic in GF(256) and Reed-Solomon check words, as both codes use them.
struct GaloisField: Sendable {
    private let exp: [Int]
    private let log: [Int]

    /// - Parameter polynomial: The field's primitive polynomial (0x12D for Data Matrix, 0x11D for QR).
    init(polynomial: Int) {
        var exp = Array(repeating: 0, count: 512)
        var log = Array(repeating: 0, count: 256)
        var value = 1
        for power in 0..<255 {
            exp[power] = value
            log[value] = power
            value <<= 1
            if value & 0x100 != 0 { value ^= polynomial }
        }
        for power in 255..<512 { exp[power] = exp[power - 255] }
        self.exp = exp
        self.log = log
    }

    func multiply(_ a: Int, _ b: Int) -> Int {
        a == 0 || b == 0 ? 0 : exp[log[a] + log[b]]
    }

    /// The check words for `data`, with generator roots α^firstRoot … α^(firstRoot + count − 1).
    func checkWords(for data: [Int], count: Int, firstRoot: Int) -> [Int] {
        // Generator polynomial, constant term first, without the leading 1.
        var generator = [1]
        for index in 0..<count {
            let root = exp[firstRoot + index]
            var next = Array(repeating: 0, count: generator.count + 1)
            for (power, coefficient) in generator.enumerated() {
                next[power + 1] ^= coefficient
                next[power] ^= multiply(coefficient, root)
            }
            generator = next
        }
        var remainder = Array(repeating: 0, count: count)
        for word in data {
            let factor = remainder[count - 1] ^ word
            for index in stride(from: count - 1, to: 0, by: -1) {
                remainder[index] = remainder[index - 1] ^ multiply(factor, generator[index])
            }
            remainder[0] = multiply(factor, generator[0])
        }
        return remainder.reversed()
    }
}

/// Encodes text as a Data Matrix code (ECC 200, square, ASCII encodation).
///
/// Covers the symbols up to 26 × 26 modules, which hold 44 code words: far more than a label's
/// `ORG:B:1234` needs. Longer text returns nil.
enum DataMatrix {
    /// Symbol size, data code words, check words.
    private static let symbols: [(size: Int, data: Int, check: Int)] = [
        (10, 3, 5), (12, 5, 7), (14, 8, 10), (16, 12, 12), (18, 18, 14),
        (20, 22, 18), (22, 30, 20), (24, 36, 24), (26, 44, 28),
    ]

    private static let field = GaloisField(polynomial: 0x12D)

    static func encode(_ text: String) -> ModuleGrid? {
        var words = codeWords(for: Array(text.utf8))
        guard let symbol = symbols.first(where: { $0.data >= words.count }) else { return nil }

        // Padding: one plain pad word, then pad words scrambled by their position.
        if words.count < symbol.data { words.append(129) }
        while words.count < symbol.data {
            let scrambled = 129 + (149 * (words.count + 1)) % 253 + 1
            words.append(scrambled > 254 ? scrambled - 254 : scrambled)
        }
        words += field.checkWords(for: words, count: symbol.check, firstRoot: 1)

        let inner = symbol.size - 2
        let placement = Placement(rows: inner, columns: inner).cells
        var grid = ModuleGrid(size: symbol.size)
        for row in 0..<inner {
            for column in 0..<inner {
                let cell = placement[row * inner + column]
                if cell == 1 {
                    grid[row + 1, column + 1] = true
                } else if cell >= 10 {
                    let word = words[cell / 10 - 1]
                    grid[row + 1, column + 1] = word & (1 << (8 - cell % 10)) != 0
                }
            }
        }
        // Finder: solid left and bottom edge, alternating top and right edge.
        for index in 0..<symbol.size {
            grid[index, 0] = true
            grid[symbol.size - 1, index] = true
            grid[0, index] = index % 2 == 0
            grid[index, symbol.size - 1] = index % 2 == 1
        }
        return grid
    }

    /// ASCII encodation: two digits share a word, everything else takes one or two.
    private static func codeWords(for bytes: [UInt8]) -> [Int] {
        var words: [Int] = []
        var index = 0
        func isDigit(_ byte: UInt8) -> Bool { byte >= 48 && byte <= 57 }
        while index < bytes.count {
            let byte = bytes[index]
            if isDigit(byte), index + 1 < bytes.count, isDigit(bytes[index + 1]) {
                words.append(130 + Int(byte - 48) * 10 + Int(bytes[index + 1] - 48))
                index += 2
            } else if byte < 128 {
                words.append(Int(byte) + 1)
                index += 1
            } else {
                words.append(235)
                words.append(Int(byte) - 127)
                index += 1
            }
        }
        return words
    }

    /// Where each bit of each code word goes in the data region (the standard's "utah" layout).
    /// A cell holds `10 × word + bit` (bit 1 is the most significant), 1 for a fixed dark module
    /// or 0 for a light one.
    private struct Placement {
        let rows: Int
        let columns: Int
        var cells: [Int]

        init(rows: Int, columns: Int) {
            self.rows = rows
            self.columns = columns
            cells = Array(repeating: 0, count: rows * columns)
            fill()
        }

        private mutating func module(_ row: Int, _ column: Int, _ word: Int, _ bit: Int) {
            var row = row, column = column
            if row < 0 {
                row += rows
                column += 4 - (rows + 4) % 8
            }
            if column < 0 {
                column += columns
                row += 4 - (columns + 4) % 8
            }
            cells[row * columns + column] = 10 * word + bit
        }

        private mutating func utah(_ row: Int, _ column: Int, _ word: Int) {
            module(row - 2, column - 2, word, 1)
            module(row - 2, column - 1, word, 2)
            module(row - 1, column - 2, word, 3)
            module(row - 1, column - 1, word, 4)
            module(row - 1, column, word, 5)
            module(row, column - 2, word, 6)
            module(row, column - 1, word, 7)
            module(row, column, word, 8)
        }

        private mutating func corner(_ kind: Int, _ word: Int) {
            let r = rows, c = columns
            let positions: [(Int, Int)]
            switch kind {
            case 1: positions = [(r - 1, 0), (r - 1, 1), (r - 1, 2), (0, c - 2), (0, c - 1), (1, c - 1), (2, c - 1), (3, c - 1)]
            case 2: positions = [(r - 3, 0), (r - 2, 0), (r - 1, 0), (0, c - 4), (0, c - 3), (0, c - 2), (0, c - 1), (1, c - 1)]
            case 3: positions = [(r - 3, 0), (r - 2, 0), (r - 1, 0), (0, c - 2), (0, c - 1), (1, c - 1), (2, c - 1), (3, c - 1)]
            default: positions = [(r - 1, 0), (r - 1, c - 1), (0, c - 3), (0, c - 2), (0, c - 1), (1, c - 3), (1, c - 2), (1, c - 1)]
            }
            for (bit, position) in positions.enumerated() {
                module(position.0, position.1, word, bit + 1)
            }
        }

        private mutating func fill() {
            var word = 1, row = 4, column = 0
            repeat {
                if row == rows, column == 0 { corner(1, word); word += 1 }
                if row == rows - 2, column == 0, columns % 4 != 0 { corner(2, word); word += 1 }
                if row == rows - 2, column == 0, columns % 8 == 4 { corner(3, word); word += 1 }
                if row == rows + 4, column == 2, columns % 8 == 0 { corner(4, word); word += 1 }
                repeat {
                    if row < rows, column >= 0, cells[row * columns + column] == 0 {
                        utah(row, column, word)
                        word += 1
                    }
                    row -= 2
                    column += 2
                } while row >= 0 && column < columns
                row += 1
                column += 3
                repeat {
                    if row >= 0, column < columns, cells[row * columns + column] == 0 {
                        utah(row, column, word)
                        word += 1
                    }
                    row += 2
                    column -= 2
                } while row < rows && column >= 0
                row += 3
                column += 1
            } while row < rows || column < columns
            if cells[rows * columns - 1] == 0 {
                cells[rows * columns - 1] = 1
                cells[rows * columns - columns - 2] = 1
            }
        }
    }
}

/// Encodes text as a QR code of version 3 with the highest error correction (H).
///
/// The version is fixed on purpose: version 3-H can lose 22 of its 70 code words, which leaves
/// room for the short code that labels print into the middle of the symbol, and its alignment
/// pattern sits outside the middle. It holds 24 bytes; longer text returns nil.
enum QRCode {
    static let size = 29
    private static let dataWords = 26
    private static let blocks = 2
    private static let checkPerBlock = 22
    private static let field = GaloisField(polynomial: 0x11D)

    static func encode(_ text: String) -> ModuleGrid? {
        let bytes = Array(text.utf8)
        guard bytes.count <= 24 else { return nil }

        // Byte mode: mode 0100, 8-bit count, the bytes, terminator, padding.
        var bits: [Bool] = []
        func append(_ value: Int, _ count: Int) {
            for shift in stride(from: count - 1, through: 0, by: -1) { bits.append(value >> shift & 1 == 1) }
        }
        append(0b0100, 4)
        append(bytes.count, 8)
        bytes.forEach { append(Int($0), 8) }
        append(0, min(4, dataWords * 8 - bits.count))
        while bits.count % 8 != 0 { bits.append(false) }
        var words = stride(from: 0, to: bits.count, by: 8).map { start in
            bits[start..<start + 8].reduce(0) { $0 << 1 | ($1 ? 1 : 0) }
        }
        var pad = 0xEC
        while words.count < dataWords {
            words.append(pad)
            pad = pad == 0xEC ? 0x11 : 0xEC
        }

        // Two blocks, each with its own check words, interleaved word by word.
        let perBlock = dataWords / blocks
        let dataBlocks = (0..<blocks).map { Array(words[$0 * perBlock..<($0 + 1) * perBlock]) }
        let checkBlocks = dataBlocks.map { field.checkWords(for: $0, count: checkPerBlock, firstRoot: 0) }
        var stream: [Int] = []
        for index in 0..<perBlock { dataBlocks.forEach { stream.append($0[index]) } }
        for index in 0..<checkPerBlock { checkBlocks.forEach { stream.append($0[index]) } }
        var streamBits: [Bool] = []
        for word in stream {
            for shift in stride(from: 7, through: 0, by: -1) { streamBits.append(word >> shift & 1 == 1) }
        }

        var base = ModuleGrid(size: size)
        var reserved = Array(repeating: false, count: size * size)
        drawFunctionPatterns(into: &base, reserved: &reserved)
        placeData(streamBits, into: &base, reserved: reserved)

        // Try all eight masks and keep the one that scanners find easiest.
        var best: (penalty: Int, grid: ModuleGrid)?
        for mask in 0..<8 {
            var candidate = base
            apply(mask: mask, to: &candidate, reserved: reserved)
            drawFormat(mask: mask, into: &candidate)
            let penalty = penalty(of: candidate)
            if best == nil || penalty < best!.penalty { best = (penalty, candidate) }
        }
        return best?.grid
    }

    private static func drawFunctionPatterns(into grid: inout ModuleGrid, reserved: inout [Bool]) {
        func set(_ row: Int, _ column: Int, _ dark: Bool) {
            guard row >= 0, row < size, column >= 0, column < size else { return }
            grid[row, column] = dark
            reserved[row * size + column] = true
        }
        // Finder patterns with their separators.
        for (top, left) in [(0, 0), (0, size - 7), (size - 7, 0)] {
            for row in -1...7 {
                for column in -1...7 {
                    let inside = row >= 0 && row <= 6 && column >= 0 && column <= 6
                    let ring = row == 0 || row == 6 || column == 0 || column == 6
                    let core = row >= 2 && row <= 4 && column >= 2 && column <= 4
                    set(top + row, left + column, inside && (ring || core))
                }
            }
        }
        // Alignment pattern of version 3, centred on (22, 22).
        for row in -2...2 {
            for column in -2...2 {
                set(22 + row, 22 + column, max(abs(row), abs(column)) != 1)
            }
        }
        // Timing patterns.
        for index in 8..<size - 8 {
            set(6, index, index % 2 == 0)
            set(index, 6, index % 2 == 0)
        }
        // Format information areas and the dark module.
        for index in 0..<9 {
            if !reserved[8 * size + index] { set(8, index, false) }
            if !reserved[index * size + 8] { set(index, 8, false) }
        }
        for index in 0..<8 {
            set(8, size - 1 - index, false)
            set(size - 1 - index, 8, false)
        }
        set(size - 8, 8, true)
    }

    private static func placeData(_ bits: [Bool], into grid: inout ModuleGrid, reserved: [Bool]) {
        var index = 0
        var column = size - 1
        var upward = true
        while column > 0 {
            if column == 6 { column -= 1 }
            for step in 0..<size {
                let row = upward ? size - 1 - step : step
                for offset in 0..<2 {
                    let c = column - offset
                    guard !reserved[row * size + c] else { continue }
                    grid[row, c] = index < bits.count ? bits[index] : false
                    index += 1
                }
            }
            upward.toggle()
            column -= 2
        }
    }

    private static func apply(mask: Int, to grid: inout ModuleGrid, reserved: [Bool]) {
        for row in 0..<size {
            for column in 0..<size where !reserved[row * size + column] {
                let flip: Bool
                switch mask {
                case 0: flip = (row + column) % 2 == 0
                case 1: flip = row % 2 == 0
                case 2: flip = column % 3 == 0
                case 3: flip = (row + column) % 3 == 0
                case 4: flip = (row / 2 + column / 3) % 2 == 0
                case 5: flip = row * column % 2 + row * column % 3 == 0
                case 6: flip = (row * column % 2 + row * column % 3) % 2 == 0
                default: flip = ((row + column) % 2 + row * column % 3) % 2 == 0
                }
                if flip { grid[row, column].toggle() }
            }
        }
    }

    /// Writes the 15 format bits (level H and the mask, protected by a BCH code) into both copies.
    private static func drawFormat(mask: Int, into grid: inout ModuleGrid) {
        let data = 0b10 << 3 | mask
        var remainder = data << 10
        for shift in stride(from: 14, through: 10, by: -1) where remainder >> shift & 1 == 1 {
            remainder ^= 0x537 << (shift - 10)
        }
        let format = (data << 10 | remainder) ^ 0x5412
        func bit(_ index: Int) -> Bool { format >> index & 1 == 1 }

        // First copy, around the top-left finder.
        for index in 0...5 { grid[index, 8] = bit(index) }
        grid[7, 8] = bit(6)
        grid[8, 8] = bit(7)
        grid[8, 7] = bit(8)
        for index in 9...14 { grid[8, 14 - index] = bit(index) }
        // Second copy, split between the other two finders.
        for index in 0...7 { grid[8, size - 1 - index] = bit(index) }
        for index in 8...14 { grid[size - 15 + index, 8] = bit(index) }
    }

    /// How hard a grid is to read: long runs of one colour and an uneven share of dark modules.
    private static func penalty(of grid: ModuleGrid) -> Int {
        var penalty = 0
        for line in 0..<size {
            for horizontal in [true, false] {
                var run = 1
                for index in 1..<size {
                    let current = horizontal ? grid[line, index] : grid[index, line]
                    let previous = horizontal ? grid[line, index - 1] : grid[index - 1, line]
                    if current == previous {
                        run += 1
                        if run == 5 { penalty += 3 } else if run > 5 { penalty += 1 }
                    } else {
                        run = 1
                    }
                }
            }
        }
        for row in 0..<size - 1 {
            for column in 0..<size - 1 {
                let value = grid[row, column]
                if grid[row, column + 1] == value, grid[row + 1, column] == value, grid[row + 1, column + 1] == value {
                    penalty += 3
                }
            }
        }
        let darkShare = grid.dark.filter { $0 }.count * 100 / (size * size)
        penalty += abs(darkShare - 50) / 5 * 10
        return penalty
    }
}
