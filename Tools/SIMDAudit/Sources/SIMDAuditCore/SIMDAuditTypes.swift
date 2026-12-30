public import SwiftSIMDMathTestSupport

public struct SIMDAuditRegimeFailure: Sendable, Equatable {
    public let ulp: UInt64
    public let inputBitPatterns: [UInt64]

    public init(ulp: UInt64, inputBitPatterns: [UInt64]) {
        self.ulp = ulp
        self.inputBitPatterns = inputBitPatterns
    }

    public var inputDescription: String {
        let values = inputBitPatterns.map { Double(bitPattern: $0) }
        if values.count == 1 {
            return "x=\(values[0]) (\(formatHexBits(inputBitPatterns[0])))"
        }
        let dec = values.map { "\($0)" }.joined(separator: ", ")
        let hex = inputBitPatterns.map { formatHexBits($0) }.joined(separator: ", ")
        return "(\(dec)) [\(hex)]"
    }
}

public struct SIMDAuditOperationScorecard: Sendable {
    public let operationName: String
    public let qualityBaseline: SIMDQualityBaseline
    public let contractMaxULP: UInt64
    public let totalEvaluations: Int
    public let observedMaxULP: UInt64
    public let exactZeroULPCount: Int
    public let crossWidthMismatchCount: Int
    public let specialValueMismatchCount: Int
    public let worstInputDescription: String
    public let worstInputBitPatterns: [UInt64]
    public let topWorstInputBitPatterns: [[UInt64]]
    public let topWorstRegimes: [SIMDAuditRegimeFailure]

    public init(
        operationName: String,
        qualityBaseline: SIMDQualityBaseline = .mpfr,
        contractMaxULP: UInt64,
        totalEvaluations: Int,
        observedMaxULP: UInt64,
        exactZeroULPCount: Int,
        crossWidthMismatchCount: Int,
        specialValueMismatchCount: Int,
        worstInputDescription: String,
        worstInputBitPatterns: [UInt64],
        topWorstInputBitPatterns: [[UInt64]],
        topWorstRegimes: [SIMDAuditRegimeFailure] = []
    ) {
        self.operationName = operationName
        self.qualityBaseline = qualityBaseline
        self.contractMaxULP = contractMaxULP
        self.totalEvaluations = totalEvaluations
        self.observedMaxULP = observedMaxULP
        self.exactZeroULPCount = exactZeroULPCount
        self.crossWidthMismatchCount = crossWidthMismatchCount
        self.specialValueMismatchCount = specialValueMismatchCount
        self.worstInputDescription = worstInputDescription
        self.worstInputBitPatterns = worstInputBitPatterns
        self.topWorstInputBitPatterns = topWorstInputBitPatterns
        self.topWorstRegimes = topWorstRegimes
    }

    public var failingRegimes: [SIMDAuditRegimeFailure] {
        topWorstRegimes.filter { $0.ulp > contractMaxULP }
    }

    public var passed: Bool {
        totalEvaluations > 0
            && contractMaxULP <= qualityBaseline.maxAllowedContractULP
            && observedMaxULP <= contractMaxULP
            && crossWidthMismatchCount == 0
            && specialValueMismatchCount == 0
    }

    public var exactRoundedPercent: Double {
        guard totalEvaluations > 0 else { return 0.0 }
        return (Double(exactZeroULPCount) / Double(totalEvaluations)) * 100.0
    }
}

func formatHexBits(_ bits: UInt64) -> String {
    let hex = String(bits, radix: 16, uppercase: true)
    let padded = String(repeating: "0", count: Swift.max(0, 16 - hex.count)) + hex
    return "0x" + padded
}

// MARK: - Lock-Free Top-K Distinct-Regime Worst-ULP Tracker for Multi-Million Accuracy Sweeps

/// Tracks up to `capacity` distinct IEEE-754 exponent/sign regimes with the highest observed ULP error.
/// Uses a fast `minThreshold` guard so >99% of low-ULP samples exit in a single branch with zero allocations.
package struct SIMDAuditRegimeWorstTracker: Sendable {
    package struct Entry: Sendable {
        let regimeKey: Int
        let ulp: UInt64
        let b0: UInt64
        let b1: UInt64
        let b2: UInt64
    }

    package static let defaultCapacity = 8

    let capacity: Int
    let arity: Int
    package private(set) var entries: [Entry] = []
    package private(set) var minThreshold: UInt64 = 0

    package init(capacity: Int = Self.defaultCapacity, arity: Int) {
        self.capacity = Swift.max(1, capacity)
        self.arity = arity
        entries.reserveCapacity(self.capacity)
    }

    @inline(__always)
    package static func unaryRegimeKey(_ bits: UInt64) -> Int {
        let sign = Int(bits >> 63)
        let exp = Int((bits >> 52) & 0x7FF)
        return (sign << 9) | (exp >> 2)
    }

    @inline(__always)
    static func binaryRegimeKey(_ aBits: UInt64, _ bBits: UInt64) -> Int {
        let ka = (Int(aBits >> 63) << 7) | Int(((aBits >> 52) & 0x7FF) >> 4)
        let kb = (Int(bBits >> 63) << 7) | Int(((bBits >> 52) & 0x7FF) >> 4)
        return (ka << 8) | kb
    }

    @inline(__always)
    static func ternaryRegimeKey(_ aBits: UInt64, _ bBits: UInt64, _ cBits: UInt64) -> Int {
        let ka = (Int(aBits >> 63) << 6) | Int(((aBits >> 52) & 0x7FF) >> 5)
        let kb = (Int(bBits >> 63) << 6) | Int(((bBits >> 52) & 0x7FF) >> 5)
        let kc = (Int(cBits >> 63) << 6) | Int(((cBits >> 52) & 0x7FF) >> 5)
        return (ka << 14) | (kb << 7) | kc
    }

    @inline(__always)
    package mutating func record(ulp: UInt64, regimeKey: Int, b0: UInt64, b1: UInt64 = 0, b2: UInt64 = 0) {
        if ulp < minThreshold { return }
        for idx in entries.indices where entries[idx].regimeKey == regimeKey {
            if ulp > entries[idx].ulp {
                entries[idx] = Entry(regimeKey: regimeKey, ulp: ulp, b0: b0, b1: b1, b2: b2)
                recomputeMinThreshold()
            }
            return
        }
        if entries.count < capacity {
            entries.append(Entry(regimeKey: regimeKey, ulp: ulp, b0: b0, b1: b1, b2: b2))
            recomputeMinThreshold()
            return
        }
        var minIdx = 0
        for idx in 1..<entries.count where entries[idx].ulp < entries[minIdx].ulp {
            minIdx = idx
        }
        if ulp > entries[minIdx].ulp {
            entries[minIdx] = Entry(regimeKey: regimeKey, ulp: ulp, b0: b0, b1: b1, b2: b2)
            recomputeMinThreshold()
        }
    }

    mutating func merge(_ other: Self) {
        for entry in other.entries {
            record(ulp: entry.ulp, regimeKey: entry.regimeKey, b0: entry.b0, b1: entry.b1, b2: entry.b2)
        }
    }

    package func topEntries() -> [SIMDAuditRegimeFailure] {
        entries
            .sorted { lhs, rhs in
                if lhs.ulp != rhs.ulp { return lhs.ulp > rhs.ulp }
                return lhs.regimeKey < rhs.regimeKey
            }
            .map { SIMDAuditRegimeFailure(ulp: $0.ulp, inputBitPatterns: bitTuple(for: $0)) }
    }

    package func topBitPatterns(includingPrimary primary: [UInt64]) -> [[UInt64]] {
        let sorted = entries.sorted { lhs, rhs in
            if lhs.ulp != rhs.ulp { return lhs.ulp > rhs.ulp }
            return lhs.regimeKey < rhs.regimeKey
        }
        var out: [[UInt64]] = []
        out.reserveCapacity(capacity)
        if primary.count == arity {
            out.append(primary)
        }
        for entry in sorted {
            let bits = bitTuple(for: entry)
            if !out.contains(bits) {
                out.append(bits)
                if out.count >= capacity { break }
            }
        }
        return out
    }

    private func bitTuple(for entry: Entry) -> [UInt64] {
        switch arity {
        case 1: [entry.b0]
        case 2: [entry.b0, entry.b1]
        case 3: [entry.b0, entry.b1, entry.b2]
        default: [entry.b0]
        }
    }

    private mutating func recomputeMinThreshold() {
        guard entries.count >= capacity else {
            minThreshold = 0
            return
        }
        var smallest = entries[0].ulp
        for idx in 1..<entries.count where entries[idx].ulp < smallest {
            smallest = entries[idx].ulp
        }
        minThreshold = smallest == UInt64.max ? UInt64.max : smallest &+ 1
    }
}
