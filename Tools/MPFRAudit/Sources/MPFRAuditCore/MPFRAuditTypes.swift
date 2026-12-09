import SwiftSIMDMathTestSupport

// MARK: - MPFR Certification Data Types & Deterministic Generator

package struct MPFRUnaryAuditProfile: Sendable {
    package let maxULP: UInt64
    package let nearZeroAbsThreshold: Double?
    package let nearZeroAbsTolerance: Double?
    package let referenceEvaluator: @Sendable (Double) -> Double
    package let sampleGenerator: @Sendable (_ count: Int) -> [Double]
    package let goldenAnchors: [Double]

    package init(
        maxULP: UInt64,
        nearZeroAbsThreshold: Double? = nil,
        nearZeroAbsTolerance: Double? = nil,
        referenceEvaluator: @escaping @Sendable (Double) -> Double,
        sampleGenerator: @escaping @Sendable (_ count: Int) -> [Double],
        goldenAnchors: [Double]
    ) {
        self.maxULP = maxULP
        self.nearZeroAbsThreshold = nearZeroAbsThreshold
        self.nearZeroAbsTolerance = nearZeroAbsTolerance
        self.referenceEvaluator = referenceEvaluator
        self.sampleGenerator = sampleGenerator
        self.goldenAnchors = goldenAnchors
    }
}

package struct MPFRBinaryAuditProfile: Sendable {
    package let maxULP: UInt64
    package let referenceEvaluator: @Sendable (Double, Double) -> Double
    package let sampleGenerator: @Sendable (_ count: Int) -> [(Double, Double)]
    package let goldenAnchors: [(Double, Double)]

    package init(
        maxULP: UInt64,
        referenceEvaluator: @escaping @Sendable (Double, Double) -> Double,
        sampleGenerator: @escaping @Sendable (_ count: Int) -> [(Double, Double)],
        goldenAnchors: [(Double, Double)]
    ) {
        self.maxULP = maxULP
        self.referenceEvaluator = referenceEvaluator
        self.sampleGenerator = sampleGenerator
        self.goldenAnchors = goldenAnchors
    }
}

package struct MPFRTernaryAuditProfile: Sendable {
    package let maxULP: UInt64
    package let referenceEvaluator: @Sendable (Double, Double, Double) -> Double
    package let sampleGenerator: @Sendable (_ count: Int) -> [(Double, Double, Double)]
    package let goldenAnchors: [(Double, Double, Double)]

    package init(
        maxULP: UInt64,
        referenceEvaluator: @escaping @Sendable (Double, Double, Double) -> Double,
        sampleGenerator: @escaping @Sendable (_ count: Int) -> [(Double, Double, Double)],
        goldenAnchors: [(Double, Double, Double)]
    ) {
        self.maxULP = maxULP
        self.referenceEvaluator = referenceEvaluator
        self.sampleGenerator = sampleGenerator
        self.goldenAnchors = goldenAnchors
    }
}

package struct MPFRDualUnaryAuditProfile: Sendable {
    package let maxULP: UInt64
    package let referenceEvaluator: @Sendable (Double) -> (first: Double, second: Double)
    package let sampleGenerator: @Sendable (_ count: Int) -> [Double]
    package let goldenAnchors: [Double]

    package init(
        maxULP: UInt64,
        referenceEvaluator: @escaping @Sendable (Double) -> (first: Double, second: Double),
        sampleGenerator: @escaping @Sendable (_ count: Int) -> [Double],
        goldenAnchors: [Double]
    ) {
        self.maxULP = maxULP
        self.referenceEvaluator = referenceEvaluator
        self.sampleGenerator = sampleGenerator
        self.goldenAnchors = goldenAnchors
    }
}

public struct MPFRAuditOperationScorecard: Sendable {
    public static let maxAllowedContractULP: UInt64 = 8

    public let operationName: String
    public let contractMaxULP: UInt64
    public let totalEvaluations: Int
    public let observedMaxULP: UInt64
    public let exactZeroULPCount: Int
    public let crossWidthMismatchCount: Int
    public let specialValueMismatchCount: Int
    public let worstInputDescription: String
    public let worstInputBitPatterns: [UInt64]
    public let topWorstInputBitPatterns: [[UInt64]]

    public var passed: Bool {
        totalEvaluations > 0
            && contractMaxULP <= Self.maxAllowedContractULP
            && observedMaxULP <= contractMaxULP
            && crossWidthMismatchCount == 0
            && specialValueMismatchCount == 0
    }

    public var exactRoundedPercent: Double {
        guard totalEvaluations > 0 else { return 0.0 }
        return (Double(exactZeroULPCount) / Double(totalEvaluations)) * 100.0
    }
}

public struct MPFRAuditOracleReport: Sendable {
    public let oracleName: String
    public let contractMaxULP: UInt64
    public let totalEvaluations: Int
    public let observedMaxULP: UInt64
    public let specialValueMismatchCount: Int
    public let worstInputDescription: String

    public var passed: Bool {
        totalEvaluations > 0 && observedMaxULP <= contractMaxULP && specialValueMismatchCount == 0
    }
}

/// Deterministic SplitMix64 generator for reproducible multi-million-point stratified MPFR audits.
package struct DeterministicSplitMix64: Sendable {
    private var state: UInt64

    package init(seed: UInt64) {
        state = seed
    }

    package mutating func nextUInt64() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    package mutating func nextUnitDouble() -> Double {
        Double(nextUInt64() >> 11) * 0x1.0p-53
    }

    package mutating func nextSignedUnitDouble() -> Double {
        nextUnitDouble() * 2.0 - 1.0
    }

    mutating func nextExponentDouble(minExp: Int, maxExp: Int, signed: Bool) -> Double {
        let span = UInt64(maxExp - minExp + 1)
        let exp = minExp + Int(nextUInt64() % span)
        let mantissa = 1.0 + nextUnitDouble()
        let magnitude = Double(sign: .plus, exponent: exp, significand: mantissa)
        if signed, (nextUInt64() & 1) != 0 {
            return -magnitude
        }
        return magnitude
    }
}

func formatHexBits(_ bits: UInt64) -> String {
    let hex = String(bits, radix: 16, uppercase: true)
    let padded = String(repeating: "0", count: Swift.max(0, 16 - hex.count)) + hex
    return "0x" + padded
}

package func matchesIEEE754SpecialOrFinite(
    actual: Double,
    expected: Double
) -> (isSpecialMismatch: Bool, ulp: UInt64) {
    if expected.isNaN {
        return (!actual.isNaN, 0)
    }
    if expected.isInfinite {
        return (!(actual.isInfinite && actual.sign == expected.sign), 0)
    }
    if !actual.isFinite {
        return (true, 0)
    }
    if expected == 0.0, actual == 0.0 {
        return (actual.sign != expected.sign, 0)
    }
    return (false, ieee754ULPDistance(actual, expected))
}

// MARK: - Lock-Free Top-K Distinct-Regime Worst-ULP Tracker for Multi-Million MPFR Sweeps

/// Tracks up to `capacity` distinct IEEE-754 exponent/sign regimes with the highest observed ULP error.
/// Uses a fast `minThreshold` guard so >99% of low-ULP samples exit in a single branch with zero allocations.
package struct MPFRRegimeWorstTracker: Sendable {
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
