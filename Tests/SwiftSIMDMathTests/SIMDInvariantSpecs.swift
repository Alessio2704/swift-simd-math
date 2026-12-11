import Foundation
import SwiftSIMDMath
import SwiftSIMDMathTestSupport

// MARK: - Deterministic Seeded PRNG & Dense Neighborhood Utilities

struct SeededSplitMix64: Sendable {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func nextUnit() -> Double {
        Double(next() >> 11) * 0x1.0p-53
    }
}

/// Generates a dense + prime-strided ULP window around `anchor` to catch monotonicity inversions
/// at regime splits without power-of-2 bit aliasing.
func denseULPNeighborhood(around anchor: Double, eligible: (Double) -> Bool) -> [Double] {
    var offsets: [Int64] = []
    offsets.reserveCapacity(900)
    for d in Int64(-32)...Int64(32) {
        offsets.append(d)
    }
    for step in stride(from: Int64(93), through: Int64(24_576), by: 61) {
        offsets.append(-step)
        offsets.append(step)
    }
    let base = Int64(bitPattern: anchor.bitPattern)
    var points: [Double] = []
    points.reserveCapacity(offsets.count)
    for delta in offsets {
        let candidate = Double(bitPattern: UInt64(bitPattern: base &+ delta))
        if candidate.isFinite, eligible(candidate) {
            points.append(candidate)
        }
    }
    return points
}

// MARK: - Global Mathematical & Algebraic Invariant Spec Containers

enum MonotonicityInvariant: Sendable {
    case nonDecreasing
    case nonIncreasing
}

enum ParityInvariant: Sendable {
    case odd
    case even
}

struct UnaryInvariantSpec: Sendable {
    let monotonicity: MonotonicityInvariant?
    let parity: ParityInvariant?
    let monotonicityAnchors: [Double]
    let domainEligible: @Sendable (Double) -> Bool
    let sampleInputs: @Sendable () -> [Double]

    init(
        monotonicity: MonotonicityInvariant?,
        parity: ParityInvariant?,
        monotonicityAnchors: [Double] = [],
        domainEligible: @escaping @Sendable (Double) -> Bool = { $0.isFinite },
        sampleInputs: @escaping @Sendable () -> [Double]
    ) {
        self.monotonicity = monotonicity
        self.parity = parity
        self.monotonicityAnchors = monotonicityAnchors
        self.domainEligible = domainEligible
        self.sampleInputs = sampleInputs
    }
}

struct BinaryInvariantSpec: Sendable {
    let isCommutative: Bool
    let commutativityPairs: @Sendable () -> [BinaryInput]
    let algebraicChecks: @Sendable () -> [(BinaryInput, ExpectedIEEE754Result)]

    init(algebraicChecks: @escaping @Sendable () -> [(BinaryInput, ExpectedIEEE754Result)]) {
        self.isCommutative = false
        self.commutativityPairs = { [] }
        self.algebraicChecks = algebraicChecks
    }

    init(commutativityPairs: @escaping @Sendable () -> [BinaryInput]) {
        self.isCommutative = true
        self.commutativityPairs = commutativityPairs
        self.algebraicChecks = { [] }
    }

    init(
        isCommutative: Bool,
        commutativityPairs: @escaping @Sendable () -> [BinaryInput],
        algebraicChecks: @escaping @Sendable () -> [(BinaryInput, ExpectedIEEE754Result)]
    ) {
        self.isCommutative = isCommutative
        self.commutativityPairs = commutativityPairs
        self.algebraicChecks = algebraicChecks
    }
}

struct TernaryInvariantSpec: Sendable {
    let sampleTriplets: @Sendable () -> [TernaryInput]
}

struct DualUnaryInvariantSpec: Sendable {
    let criticalAnchors: [Double]
    let sampleInputs: @Sendable () -> [Double]
}

// MARK: - Compile-Time Exhaustive Unary Invariant Specs (Zero default: Branches)

extension SIMDUnaryOperation {
    var invariantSpec: UnaryInvariantSpec? {
        switch self {
        case .exp: Self.expInvariant
        case .exp2: Self.exp2Invariant
        case .exp10: Self.exp10Invariant
        case .expm1: Self.expm1Invariant
        case .log, .log2, .log10: Self.logInvariant
        case .log1p: Self.log1pInvariant
        case .sin: Self.trigInvariant(parity: .odd)
        case .cos: Self.trigInvariant(parity: .even)
        case .tan: Self.trigInvariant(parity: .odd)
        case .asin: Self.asinInvariant
        case .acos: Self.acosInvariant
        case .atan: Self.atanInvariant
        case .sinpi: Self.piTrigInvariant(parity: .odd)
        case .cospi: Self.piTrigInvariant(parity: .even)
        case .tanpi: Self.piTrigInvariant(parity: .odd)
        case .abs: Self.absInvariant
        case .cbrt: Self.cbrtInvariant
        case .sign: Self.signInvariant
        case .sinh: Self.sinhInvariant
        case .cosh: Self.coshInvariant
        case .tanh: Self.tanhInvariant
        case .asinh: Self.asinhInvariant
        case .acosh: Self.acoshInvariant
        case .atanh: Self.atanhInvariant
        case .erf: Self.erfInvariant
        case .erfc: Self.erfcInvariant
        case .fract, .tgamma, .lgamma: nil
        }
    }

    private static let expInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: nil,
        monotonicityAnchors: [
            0.0, -708.0, 708.0, -715.785592,
            Double(bitPattern: 0x4086_2E42_FEFA_39EF),
            Double(bitPattern: 0xC087_4910_D52D_3052)
        ]
    ) {
        var rng = SeededSplitMix64(seed: 0xE101_2026)
        var xs: [Double] = []
        xs.reserveCapacity(4500)
        for idx in 0..<1000 {
            xs.append(-746.0 + Double(idx) * (38.0 / 1000.0))
        }
        for _ in 0..<3000 {
            xs.append((rng.nextUnit() * 2.0 - 1.0) * 710.0)
        }
        for exp in stride(from: -1074, through: 10, by: 4) {
            let value = scalbn(1.0 + rng.nextUnit(), exp)
            xs.append(value)
            xs.append(-value)
        }
        return xs
    }

    private static let exp2Invariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: nil,
        monotonicityAnchors: [0.0, -1074.0, -1022.0, 1022.0, 1023.9999999999999]
    ) {
        var rng = SeededSplitMix64(seed: 0xE200_2026)
        var xs = (0..<2500).map { _ in (rng.nextUnit() * 2.0 - 1.0) * 1023.0 }
        for k in stride(from: -1075, through: 1024, by: 3) { xs.append(Double(k)) }
        return xs
    }

    private static let exp10Invariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: nil,
        monotonicityAnchors: [0.0, -323.3, -307.0, 1.0, 22.0, 307.0, 308.2547]
    ) {
        var rng = SeededSplitMix64(seed: 0xE100_2026)
        var xs = (0..<2500).map { _ in (rng.nextUnit() * 2.0 - 1.0) * 308.0 }
        for k in -324...308 { xs.append(Double(k)) }
        return xs
    }

    private static let expm1Invariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: nil,
        monotonicityAnchors: [0.0, -37.0, -0.34657359, 0.34657359, 0.69314718, 708.0]
    ) {
        var rng = SeededSplitMix64(seed: 0xE111_2026)
        var xs = (0..<2000).map { _ in (rng.nextUnit() * 2.0 - 1.0) * 50.0 }
        for exp in stride(from: -1074, through: 9, by: 3) {
            let v = scalbn(1.0 + rng.nextUnit(), exp)
            xs.append(v)
            xs.append(-v)
        }
        return xs
    }

    private static let logInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: nil,
        monotonicityAnchors: [
            Double.leastNonzeroMagnitude, Double.leastNormalMagnitude,
            0.5, (0.5).squareRoot(), 1.0, (2.0).squareRoot(), 2.0, 10.0
        ],
        domainEligible: { $0 > 0.0 && $0.isFinite },
        sampleInputs: {
            var rng = SeededSplitMix64(seed: 0x1062_2026)
            var xs: [Double] = []
            xs.reserveCapacity(4500)
            for k in -308...308 {
                xs.append(SIMDMath.exp10(Double(k)))
            }
            for exp in stride(from: -1074, through: 1023, by: 2) {
                let value = scalbn(1.0 + rng.nextUnit(), exp)
                if value > 0.0, value.isFinite { xs.append(value) }
            }
            for _ in 0..<2500 {
                let exp = Int(rng.next() % 2098) - 1074
                let value = scalbn(1.0 + rng.nextUnit(), exp)
                if value > 0.0, value.isFinite { xs.append(value) }
            }
            return xs
        }
    )

    private static let log1pInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: nil,
        monotonicityAnchors: [-1.0.nextUp, -0.5, -0.29289322, 0.0, 0.41421356, 1.0],
        domainEligible: { $0 > -1.0 && $0.isFinite },
        sampleInputs: {
            var rng = SeededSplitMix64(seed: 0x1091_2026)
            var xs = (0..<1500).map { _ in -0.999999 + rng.nextUnit() * 20.0 }
            for exp in stride(from: -1074, through: 1020, by: 4) {
                let v = scalbn(1.0 + rng.nextUnit(), exp)
                if v.isFinite { xs.append(v) }
                if -v > -1.0 { xs.append(-v) }
            }
            return xs
        }
    )

    private static func trigInvariant(parity: ParityInvariant) -> UnaryInvariantSpec {
        UnaryInvariantSpec(monotonicity: nil, parity: parity) {
            var rng = SeededSplitMix64(seed: 0x7160_2026)
            var xs: [Double] = []
            xs.reserveCapacity(5000)
            for k in stride(from: 1, through: 333_772, by: 251) {
                let mult = Double(k) * (Double.pi * 0.5)
                xs.append(mult.nextDown)
                xs.append(mult)
                xs.append(mult.nextUp)
            }
            for _ in 0..<1500 {
                xs.append((rng.nextUnit() * 2.0 - 1.0) * 524_288.0)
            }
            for _ in 0..<1000 {
                let exp = 19 + Int(rng.next() % 1005)
                let value = scalbn(1.0 + rng.nextUnit(), exp)
                xs.append((rng.next() & 1) == 0 ? value : -value)
            }
            return xs
        }
    }

    private static func piTrigInvariant(parity: ParityInvariant) -> UnaryInvariantSpec {
        UnaryInvariantSpec(monotonicity: nil, parity: parity) {
            var rng = SeededSplitMix64(seed: 0x3141_2026)
            var xs: [Double] = []
            xs.reserveCapacity(4500)
            for k in -200...200 {
                let half = Double(k) * 0.5
                xs.append(half.nextDown)
                xs.append(half)
                xs.append(half.nextUp)
            }
            for _ in 0..<2000 {
                xs.append((rng.nextUnit() * 2.0 - 1.0) * 1000.0)
            }
            for _ in 0..<1000 {
                let exp = Int(rng.next() % 110) - 55
                let v = scalbn(1.0 + rng.nextUnit(), exp)
                xs.append((rng.next() & 1) == 0 ? v : -v)
            }
            return xs
        }
    }

    private static let asinInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: .odd,
        monotonicityAnchors: [-1.0, -0.5, 0.0, 0.5, 1.0],
        domainEligible: { Swift.abs($0) <= 1.0 },
        sampleInputs: {
            var rng = SeededSplitMix64(seed: 0xA510_2026)
            var xs: [Double] = []
            xs.reserveCapacity(4000)
            for idx in 0..<2000 {
                xs.append(-1.0 + Double(idx) * (2.0 / 1999.0))
            }
            for _ in 0..<1500 {
                let v = scalbn(1.0 + rng.nextUnit(), -1 - Int(rng.next() % 60))
                xs.append((rng.next() & 1) == 0 ? v : -v)
            }
            for _ in 0..<500 {
                let eps = scalbn(1.0 + rng.nextUnit(), -1 - Int(rng.next() % 52))
                xs.append(1.0 - eps)
                xs.append(-(1.0 - eps))
            }
            return xs
        }
    )

    private static let acosInvariant = UnaryInvariantSpec(
        monotonicity: .nonIncreasing,
        parity: nil,
        monotonicityAnchors: [-1.0, -0.5, 0.0, 0.5, 1.0],
        domainEligible: { Swift.abs($0) <= 1.0 },
        sampleInputs: asinInvariant.sampleInputs
    )

    private static let atanInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: .odd,
        monotonicityAnchors: [
            -2.41421356237309505, -0.41421356237309505, 0.0,
            0.41421356237309505, 2.41421356237309505, 1.0e10
        ]
    ) {
        var rng = SeededSplitMix64(seed: 0xA7A0_2026)
        var xs: [Double] = []
        xs.reserveCapacity(4000)
        for _ in 0..<2500 {
            xs.append((rng.nextUnit() * 2.0 - 1.0) * 5.0)
        }
        for _ in 0..<1500 {
            let exp = Int(rng.next() % 2098) - 1074
            let v = scalbn(1.0 + rng.nextUnit(), exp)
            if v.isFinite {
                xs.append((rng.next() & 1) == 0 ? v : -v)
            }
        }
        return xs
    }

    private static let absInvariant = UnaryInvariantSpec(monotonicity: nil, parity: .even) {
        var rng = SeededSplitMix64(seed: 0xAB50_2026)
        return (0..<1000).map { _ in
            let exp = Int(rng.next() % 2098) - 1074
            let value = scalbn(1.0 + rng.nextUnit(), exp)
            return (rng.next() & 1) == 0 ? value : -value
        }
    }

    private static let cbrtInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: .odd,
        monotonicityAnchors: [
            -Double.leastNormalMagnitude, 0.0, Double.leastNormalMagnitude,
            1.0, 2.0, 4.0, 8.0, 27.0, 64.0, 0x1.0p300
        ]
    ) {
        var rng = SeededSplitMix64(seed: 0xCB37_2026)
        var xs: [Double] = []
        xs.reserveCapacity(4000)
        for k in -20...20 {
            let cube = Double(k * k * k)
            xs.append(cube.nextDown)
            xs.append(cube)
            xs.append(cube.nextUp)
        }
        for exp in stride(from: -1074, through: 1023, by: 2) {
            let v = scalbn(1.0 + rng.nextUnit(), exp)
            if v.isFinite {
                xs.append(v)
                xs.append(-v)
            }
        }
        return xs
    }

    private static let signInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: .odd,
        monotonicityAnchors: [
            -Double.leastNormalMagnitude, -Double.leastNonzeroMagnitude, 0.0,
            Double.leastNonzeroMagnitude, Double.leastNormalMagnitude
        ]
    ) {
        var rng = SeededSplitMix64(seed: 0x5160_2026)
        return (0..<1500).map { _ in
            let exp = Int(rng.next() % 2098) - 1074
            let v = scalbn(1.0 + rng.nextUnit(), exp)
            return (rng.next() & 1) == 0 ? v : -v
        }
    }

    private static let sinhInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: .odd,
        monotonicityAnchors: [0.0, 0.34657359, 0.5, 0.7982323160529248, 0.8828125, 1.0, 22.0, 708.0, 709.78, 710.475]
    ) {
        var rng = SeededSplitMix64(seed: 0x5144_2026)
        var xs = (0..<2000).map { _ in (rng.nextUnit() * 2.0 - 1.0) * 710.4 }
        for exp in stride(from: -1074, through: 9, by: 4) {
            let v = scalbn(1.0 + rng.nextUnit(), exp)
            if v < 710.4 {
                xs.append(v)
                xs.append(-v)
            }
        }
        return xs
    }

    private static let coshInvariant = UnaryInvariantSpec(monotonicity: nil, parity: .even) {
        var rng = SeededSplitMix64(seed: 0xC054_2026)
        return (0..<2500).map { _ in (rng.nextUnit() * 2.0 - 1.0) * 710.4 }
    }

    private static let tanhInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: .odd,
        monotonicityAnchors: [0.0, 0.34657359, 0.5, 0.5625, 1.0, 19.5, 20.0, 25.0]
    ) {
        var rng = SeededSplitMix64(seed: 0x7A44_2026)
        var xs = (0..<2000).map { _ in (rng.nextUnit() * 2.0 - 1.0) * 25.0 }
        for exp in stride(from: -1074, through: 10, by: 4) {
            let v = scalbn(1.0 + rng.nextUnit(), exp)
            xs.append(v)
            xs.append(-v)
        }
        return xs
    }

    private static let asinhInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: .odd,
        monotonicityAnchors: [0.0, 0.125, 1.0, 0x1.0p28, 1.0e100]
    ) {
        var rng = SeededSplitMix64(seed: 0xA514_2026)
        var xs: [Double] = []
        for exp in stride(from: -1074, through: 1022, by: 2) {
            let v = scalbn(1.0 + rng.nextUnit(), exp)
            if v.isFinite {
                xs.append(v)
                xs.append(-v)
            }
        }
        return xs
    }

    private static let acoshInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: nil,
        monotonicityAnchors: [1.0, 1.0.nextUp, 2.0, 0x1.0p28, 1.0e100],
        domainEligible: { $0 >= 1.0 && $0.isFinite },
        sampleInputs: {
            var rng = SeededSplitMix64(seed: 0xAC05_2026)
            var xs = (0..<1000).map { _ in 1.0 + rng.nextUnit() * 10.0 }
            for exp in stride(from: 0, through: 1022, by: 1) {
                let v = scalbn(1.0 + rng.nextUnit(), exp)
                if v >= 1.0, v.isFinite { xs.append(v) }
            }
            return xs
        }
    )

    private static let atanhInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: .odd,
        monotonicityAnchors: [0.0, 0.5, 1.0.nextDown],
        domainEligible: { Swift.abs($0) < 1.0 },
        sampleInputs: {
            var rng = SeededSplitMix64(seed: 0xA7A4_2026)
            var xs = (0..<2000).map { _ in (rng.nextUnit() * 2.0 - 1.0) * 0.999999 }
            for exp in stride(from: -1074, through: -1, by: 3) {
                let v = scalbn(1.0 + rng.nextUnit(), exp)
                if v < 1.0 {
                    xs.append(v)
                    xs.append(-v)
                }
            }
            return xs
        }
    )

    private static let erfInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: .odd,
        monotonicityAnchors: [0.0, 0.84375, 1.84, 4.5, 6.0]
    ) {
        var rng = SeededSplitMix64(seed: 0xE2F0_2026)
        var xs = (0..<2500).map { _ in (rng.nextUnit() * 2.0 - 1.0) * 6.5 }
        for exp in stride(from: -1074, through: 3, by: 4) {
            let v = scalbn(1.0 + rng.nextUnit(), exp)
            xs.append(v)
            xs.append(-v)
        }
        return xs
    }

    private static let erfcInvariant = UnaryInvariantSpec(
        monotonicity: .nonIncreasing,
        parity: nil,
        monotonicityAnchors: [-6.0, -0.84375, 0.0, 0.84375, 1.84, 4.5, 26.54, 27.1]
    ) {
        var rng = SeededSplitMix64(seed: 0xE2FC_2026)
        var xs = (0..<2500).map { _ in -6.5 + rng.nextUnit() * 33.6 }
        for idx in 0..<400 { xs.append(26.4 + Double(idx) * (0.74 / 400.0)) }
        return xs
    }
}

// MARK: - Compile-Time Exhaustive Binary, Ternary & Dual-Unary Invariant Specs (Zero default: Branches)

extension SIMDBinaryOperation {
    var invariantSpec: BinaryInvariantSpec? {
        switch self {
        case .pow: Self.powInvariant
        case .atan2: Self.atan2Invariant
        case .hypot: Self.hypotInvariant
        case .min, .max, .minimum, .maximum: Self.minMaxInvariant
        case .step: nil
        }
    }

    private static let powInvariant = BinaryInvariantSpec {
        var checks: [(BinaryInput, ExpectedIEEE754Result)] = []
        for exp in stride(from: -1074, through: 1023, by: 7) {
            let exact = scalbn(1.0, exp)
            checks.append((BinaryInput(a: 2.0, b: Double(exp)), .exact(exact)))
        }
        checks.append((BinaryInput(a: 2.0, b: -1074.0), .exact(Double.leastNonzeroMagnitude)))
        checks.append((BinaryInput(a: 2.0, b: 1023.0), .exact(scalbn(1.0, 1023))))
        for x in [0.125, 0.7, 1.0, 1.5, 3.141592653589793, 42.5, 1e100] {
            checks.append((BinaryInput(a: x, b: 1.0), .finite(x, maxULP: 1)))
            checks.append((BinaryInput(a: x, b: 2.0), .finite(x * x, maxULP: 1)))
            checks.append((BinaryInput(a: x, b: 0.5), .finite(x.squareRoot(), maxULP: 1)))
        }
        return checks
    }

    private static let atan2Invariant = BinaryInvariantSpec {
        var checks: [(BinaryInput, ExpectedIEEE754Result)] = []
        for v in [Double.leastNonzeroMagnitude, 1.0e-100, 0.5, 1.0, 42.0, 1.0e100, Double.greatestFiniteMagnitude] {
            checks.append((BinaryInput(a: v, b: v), .finite(Double.pi * 0.25, maxULP: 1)))
            checks.append((BinaryInput(a: -v, b: v), .finite(-Double.pi * 0.25, maxULP: 1)))
            checks.append((BinaryInput(a: v, b: -v), .finite(3.0 * Double.pi * 0.25, maxULP: 1)))
            checks.append((BinaryInput(a: -v, b: -v), .finite(-3.0 * Double.pi * 0.25, maxULP: 1)))
        }
        return checks
    }

    private static let hypotInvariant = BinaryInvariantSpec(
        isCommutative: true,
        commutativityPairs: {
            var rng = SeededSplitMix64(seed: 0x1149_2026)
            var pairs: [BinaryInput] = []
            pairs.reserveCapacity(3500)
            for _ in 0..<2000 {
                let a = (rng.nextUnit() * 2.0 - 1.0) * 100.0
                let b = (rng.nextUnit() * 2.0 - 1.0) * 100.0
                pairs.append(BinaryInput(a: a, b: b))
            }
            for _ in 0..<1500 {
                let ea = Int(rng.next() % 2098) - 1074
                let eb = Int(rng.next() % 2098) - 1074
                let a = scalbn(1.0 + rng.nextUnit(), ea)
                let b = scalbn(1.0 + rng.nextUnit(), eb)
                pairs.append(
                    BinaryInput(a: (rng.next() & 1) == 0 ? a : -a, b: (rng.next() & 1) == 0 ? b : -b))
            }
            return pairs
        },
        algebraicChecks: {
            var checks: [(BinaryInput, ExpectedIEEE754Result)] = []
            for scale in [0x1.0p-1000, 0x1.0p-500, 1.0, 0x1.0p500, 0x1.0p1000] {
                checks.append((BinaryInput(a: 3.0 * scale, b: 4.0 * scale), .finite(5.0 * scale, maxULP: 1)))
                checks.append((BinaryInput(a: 5.0 * scale, b: 12.0 * scale), .finite(13.0 * scale, maxULP: 1)))
            }
            return checks
        }
    )

    private static let minMaxInvariant = BinaryInvariantSpec {
        var rng = SeededSplitMix64(seed: 0x0110_2026)
        return (0..<2000).map { _ in
            let a = scalbn(1.0 + rng.nextUnit(), Int(rng.next() % 2098) - 1074)
            let b = scalbn(1.0 + rng.nextUnit(), Int(rng.next() % 2098) - 1074)
            return BinaryInput(
                a: (rng.next() & 1) == 0 ? a : -a,
                b: (rng.next() & 1) == 0 ? b : -b
            )
        }
    }
}

extension SIMDTernaryOperation {
    var invariantSpec: TernaryInvariantSpec? {
        switch self {
        case .clamp, .clampPropagating:
            TernaryInvariantSpec {
                var rng = SeededSplitMix64(seed: 0xC1A0_2026)
                return (0..<2000).map { _ in
                    let x = (rng.nextUnit() * 2.0 - 1.0) * 1e6
                    let a = (rng.nextUnit() * 2.0 - 1.0) * 1e6
                    let b = (rng.nextUnit() * 2.0 - 1.0) * 1e6
                    let swap = (rng.next() & 3) == 0
                    let lo = swap ? Swift.max(a, b) : Swift.min(a, b)
                    let hi = swap ? Swift.min(a, b) : Swift.max(a, b)
                    return TernaryInput(x: x, lower: lo, upper: hi)
                }
            }

        case .mix, .smoothstep:
            nil
        }
    }
}

extension SIMDDualUnaryOperation {
    var invariantSpec: DualUnaryInvariantSpec {
        switch self {
        case .sincos:
            let trigSpec = SIMDUnaryOperation.sin.invariantSpec
            return DualUnaryInvariantSpec(
                criticalAnchors: [
                    0.0, Double.pi * 0.25, Double.pi * 0.5, Double.pi, 524_288.0,
                    Double(bitPattern: 0x4164_5525_B1B6_F85C),
                    Double(bitPattern: 0x4679_397E_307C_D3AA),
                    Double(bitPattern: 0x7506_AC5B_262C_A1FF),
                    Double(bitPattern: 0x7FE9_21FB_5444_2D18)
                ]
            ) { trigSpec?.sampleInputs() ?? [] }

        case .sincospi:
            let piSpec = SIMDUnaryOperation.sinpi.invariantSpec
            return DualUnaryInvariantSpec(
                criticalAnchors: [0.0, 0.25, 0.5, 1.0, 1.5, 2.0, 0x1.0p50, 0x1.0p52, 0x1.0p53]
            ) { piSpec?.sampleInputs() ?? [] }
        }
    }
}
