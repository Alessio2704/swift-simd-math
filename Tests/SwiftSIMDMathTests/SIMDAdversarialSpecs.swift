import Foundation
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

/// Generates a dense + prime-strided ULP window around `anchor` to catch both immediate boundary discontinuities
/// and peak rounding pockets tens of thousands of ULPs from a regime split without power-of-2 bit aliasing.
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

// MARK: - Single-Source-of-Truth Adversarial & Algebraic Invariant Specs (Unary)

enum MonotonicityInvariant: Sendable {
    case nonDecreasing
    case nonIncreasing
}

enum ParityInvariant: Sendable {
    case odd
    case even
}

struct UnaryAdversarialSpec: Sendable {
    let regimeAnchors: [Double]
    let monotonicity: MonotonicityInvariant?
    let parity: ParityInvariant?
    let fuzzInputs: @Sendable () -> [Double]
}

// MARK: - Single-Source-of-Truth Adversarial & Algebraic Invariant Specs (Binary & Dual)

struct BinaryAdversarialSpec: Sendable {
    let isCommutative: Bool
    let fuzzPairs: @Sendable () -> [BinaryInput]
    let algebraicChecks: @Sendable () -> [(BinaryInput, ExpectedIEEE754Result)]
}

struct TernaryAdversarialSpec: Sendable {
    let checkIdempotenceAndBounds: Bool
    let fuzzTriplets: @Sendable () -> [TernaryInput]
}

struct DualUnaryAdversarialSpec: Sendable {
    let regimeAnchors: [Double]
    let checkPythagorean: Bool
    let checkParity: Bool
    let fuzzInputs: @Sendable () -> [Double]
}

extension SIMDUnaryOperation {
    /// Compile-time exhaustive adversarial & structural spec (zero `default:` branches).
    var adversarialSpec: UnaryAdversarialSpec {
        switch self {
        case .exp: Self.expAdversarial
        case .exp2: Self.exp2Adversarial
        case .exp10: Self.exp10Adversarial
        case .expm1: Self.expm1Adversarial
        case .log, .log2, .log10: Self.logAdversarial
        case .log1p: Self.log1pAdversarial
        case .sin: Self.trigAdversarial(parity: .odd)
        case .cos: Self.trigAdversarial(parity: .even)
        case .tan: Self.trigAdversarial(parity: .odd)
        case .asin: Self.asinAdversarial
        case .acos: Self.acosAdversarial
        case .atan: Self.atanAdversarial
        case .sinpi: Self.piTrigAdversarial(parity: .odd)
        case .cospi: Self.piTrigAdversarial(parity: .even)
        case .tanpi: Self.piTrigAdversarial(parity: .odd)
        case .abs: Self.absAdversarial
        case .cbrt: Self.cbrtAdversarial
        case .sign: Self.signAdversarial
        case .fract: Self.fractAdversarial
        case .sinh: Self.sinhAdversarial
        case .cosh: Self.coshAdversarial
        case .tanh: Self.tanhAdversarial
        case .asinh: Self.asinhAdversarial
        case .acosh: Self.acoshAdversarial
        case .atanh: Self.atanhAdversarial
        case .erf: Self.erfAdversarial
        case .erfc: Self.erfcAdversarial
        case .tgamma: Self.tgammaAdversarial
        case .lgamma: Self.lgammaAdversarial
        }
    }

    private static let expAdversarial = UnaryAdversarialSpec(
        regimeAnchors: [
            0.0, -708.0, 708.0, -715.785592,
            Double(bitPattern: 0x4086_2E42_FEFA_39EF),
            Double(bitPattern: 0xC087_4910_D52D_3052)
        ],
        monotonicity: .nonDecreasing,
        parity: nil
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

    private static let logAdversarial = UnaryAdversarialSpec(
        regimeAnchors: [
            Double.leastNonzeroMagnitude, Double.leastNormalMagnitude,
            0.5, (0.5).squareRoot(), 1.0, (2.0).squareRoot(), 2.0, 10.0
        ],
        monotonicity: .nonDecreasing,
        parity: nil
    ) {
        var rng = SeededSplitMix64(seed: 0x1062_2026)
        var xs: [Double] = []
        xs.reserveCapacity(4500)
        for k in -308...308 {
            xs.append(Foundation.pow(10.0, Double(k)))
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

    private static func trigAdversarial(parity: ParityInvariant) -> UnaryAdversarialSpec {
        UnaryAdversarialSpec(
            regimeAnchors: [
                0.0, Double.pi * 0.25, Double.pi * 0.5, Double.pi, 524_288.0,
                Double(bitPattern: 0x4164_5525_B1B6_F85C),
                Double(bitPattern: 0x4679_397E_307C_D3AA),
                Double(bitPattern: 0x7506_AC5B_262C_A1FF),
                Double(bitPattern: 0x7FE9_21FB_5444_2D18)
            ],
            monotonicity: nil,
            parity: parity
        ) {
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

    private static let absAdversarial = UnaryAdversarialSpec(
        regimeAnchors: [
            0.0, Double.leastNonzeroMagnitude, Double.leastNormalMagnitude, Double.greatestFiniteMagnitude
        ],
        monotonicity: nil,
        parity: .even
    ) {
        var rng = SeededSplitMix64(seed: 0xAB50_2026)
        return (0..<1000).map { _ in
            let exp = Int(rng.next() % 2098) - 1074
            let value = scalbn(1.0 + rng.nextUnit(), exp)
            return (rng.next() & 1) == 0 ? value : -value
        }
    }

    private static let exp2Adversarial = UnaryAdversarialSpec(
        regimeAnchors: [0.0, -1074.0, -1022.0, 1022.0, 1023.9999999999999],
        monotonicity: .nonDecreasing,
        parity: nil
    ) {
        var rng = SeededSplitMix64(seed: 0xE200_2026)
        var xs = (0..<2500).map { _ in (rng.nextUnit() * 2.0 - 1.0) * 1023.0 }
        for k in stride(from: -1075, through: 1024, by: 3) { xs.append(Double(k)) }
        return xs
    }

    private static let exp10Adversarial = UnaryAdversarialSpec(
        regimeAnchors: [0.0, -323.3, -307.0, 1.0, 22.0, 307.0, 308.2547],
        monotonicity: .nonDecreasing,
        parity: nil
    ) {
        var rng = SeededSplitMix64(seed: 0xE100_2026)
        var xs = (0..<2500).map { _ in (rng.nextUnit() * 2.0 - 1.0) * 308.0 }
        for k in -324...308 { xs.append(Double(k)) }
        return xs
    }

    private static let expm1Adversarial = UnaryAdversarialSpec(
        regimeAnchors: [0.0, -37.0, -0.34657359, 0.34657359, 0.69314718, 708.0],
        monotonicity: .nonDecreasing,
        parity: nil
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

    private static let log1pAdversarial = UnaryAdversarialSpec(
        regimeAnchors: [-1.0.nextUp, -0.5, -0.29289322, 0.0, 0.41421356, 1.0],
        monotonicity: .nonDecreasing,
        parity: nil
    ) {
        var rng = SeededSplitMix64(seed: 0x1091_2026)
        var xs = (0..<1500).map { _ in -0.999999 + rng.nextUnit() * 20.0 }
        for exp in stride(from: -1074, through: 1020, by: 4) {
            let v = scalbn(1.0 + rng.nextUnit(), exp)
            if v.isFinite { xs.append(v) }
            if -v > -1.0 { xs.append(-v) }
        }
        return xs
    }

    private static let asinAdversarial = UnaryAdversarialSpec(
        regimeAnchors: [-1.0, -0.5, 0.0, 0.5, 1.0],
        monotonicity: .nonDecreasing,
        parity: .odd
    ) {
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

    private static let acosAdversarial = UnaryAdversarialSpec(
        regimeAnchors: [-1.0, -0.5, 0.0, 0.5, 1.0],
        monotonicity: .nonIncreasing,
        parity: nil,
        fuzzInputs: asinAdversarial.fuzzInputs
    )

    private static let atanAdversarial = UnaryAdversarialSpec(
        regimeAnchors: [
            -2.41421356237309505, -0.41421356237309505, 0.0,
            0.41421356237309505, 2.41421356237309505, 1.0e10
        ],
        monotonicity: .nonDecreasing,
        parity: .odd
    ) {
        var rng = SeededSplitMix64(seed: 0xA7A0_2026)
        var xs: [Double] = []
        xs.reserveCapacity(4000)
        for _ in 0..<2500 {
            let v = (rng.nextUnit() * 2.0 - 1.0) * 5.0
            xs.append(v)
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

    private static func piTrigAdversarial(parity: ParityInvariant) -> UnaryAdversarialSpec {
        UnaryAdversarialSpec(
            regimeAnchors: [0.0, 0.25, 0.5, 1.0, 1.5, 2.0, 0x1.0p50, 0x1.0p52, 0x1.0p53],
            monotonicity: nil,
            parity: parity
        ) {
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

    private static let sinhAdversarial = UnaryAdversarialSpec(
        regimeAnchors: [0.0, 0.34657359, 0.5, 0.7982323160529248, 0.8828125, 1.0, 22.0, 708.0, 709.78, 710.475],
        monotonicity: .nonDecreasing,
        parity: .odd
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

    private static let coshAdversarial = UnaryAdversarialSpec(
        regimeAnchors: [0.0, 22.0, 708.0, 709.78, 710.475],
        monotonicity: nil,
        parity: .even
    ) {
        var rng = SeededSplitMix64(seed: 0xC054_2026)
        return (0..<2500).map { _ in (rng.nextUnit() * 2.0 - 1.0) * 710.4 }
    }

    private static let tanhAdversarial = UnaryAdversarialSpec(
        regimeAnchors: [0.0, 0.34657359, 0.5, 0.5625, 1.0, 19.5, 20.0, 25.0],
        monotonicity: .nonDecreasing,
        parity: .odd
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

    private static let asinhAdversarial = UnaryAdversarialSpec(
        regimeAnchors: [0.0, 0.125, 1.0, 0x1.0p28, 1.0e100],
        monotonicity: .nonDecreasing,
        parity: .odd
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

    private static let acoshAdversarial = UnaryAdversarialSpec(
        regimeAnchors: [1.0, 1.0.nextUp, 2.0, 0x1.0p28, 1.0e100],
        monotonicity: .nonDecreasing,
        parity: nil
    ) {
        var rng = SeededSplitMix64(seed: 0xAC05_2026)
        var xs = (0..<1000).map { _ in 1.0 + rng.nextUnit() * 10.0 }
        for exp in stride(from: 0, through: 1022, by: 1) {
            let v = scalbn(1.0 + rng.nextUnit(), exp)
            if v >= 1.0, v.isFinite { xs.append(v) }
        }
        return xs
    }

    private static let atanhAdversarial = UnaryAdversarialSpec(
        regimeAnchors: [0.0, 0.5, 1.0.nextDown],
        monotonicity: .nonDecreasing,
        parity: .odd
    ) {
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

    private static let erfAdversarial = UnaryAdversarialSpec(
        regimeAnchors: [0.0, 0.84375, 1.84, 4.5, 6.0],
        monotonicity: .nonDecreasing,
        parity: .odd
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

    private static let erfcAdversarial = UnaryAdversarialSpec(
        regimeAnchors: [-6.0, -0.84375, 0.0, 0.84375, 1.84, 4.5, 26.54, 27.1],
        monotonicity: .nonIncreasing,
        parity: nil
    ) {
        var rng = SeededSplitMix64(seed: 0xE2FC_2026)
        var xs = (0..<2500).map { _ in -6.5 + rng.nextUnit() * 33.6 }
        for idx in 0..<400 { xs.append(26.4 + Double(idx) * (0.74 / 400.0)) }
        return xs
    }

    private static let tgammaAdversarial = UnaryAdversarialSpec(
        regimeAnchors: [0.5, 1.0, 1.5, 2.0, 8.0, 171.6],
        monotonicity: nil,
        parity: nil
    ) {
        var rng = SeededSplitMix64(seed: 0x76A0_2026)
        var xs = (0..<2000).map { _ in 0.01 + rng.nextUnit() * 171.5 }
        for _ in 0..<500 {
            let x = -175.0 + rng.nextUnit() * 174.9
            if Swift.abs(x - x.rounded(.toNearestOrAwayFromZero)) > 1.0e-3 { xs.append(x) }
        }
        return xs
    }

    private static let lgammaAdversarial = UnaryAdversarialSpec(
        regimeAnchors: [0.5, 1.0, 1.5, 2.0, 2.5, 4.5, 8.0, 1000.0],
        monotonicity: nil,
        parity: nil
    ) {
        var rng = SeededSplitMix64(seed: 0x16A0_2026)
        var xs = (0..<2000).map { _ in 0.01 + rng.nextUnit() * 50.0 }
        for exp in stride(from: -50, through: 990, by: 4) {
            xs.append(scalbn(1.0 + rng.nextUnit(), exp))
        }
        for _ in 0..<400 {
            let x = -50.0 + rng.nextUnit() * 49.9
            if Swift.abs(x - x.rounded(.toNearestOrAwayFromZero)) > 1.0e-2,
                Swift.abs(SIMDUnaryOperation.scalarLGamma(x)) > 1.0e-4
            {
                xs.append(x)
            }
        }
        return xs
    }

    private static let cbrtAdversarial = UnaryAdversarialSpec(
        regimeAnchors: [
            -Double.leastNormalMagnitude, 0.0, Double.leastNormalMagnitude,
            1.0, 2.0, 4.0, 8.0, 27.0, 64.0, 0x1.0p300
        ],
        monotonicity: .nonDecreasing,
        parity: .odd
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

    private static let signAdversarial = UnaryAdversarialSpec(
        regimeAnchors: [
            -Double.leastNormalMagnitude, -Double.leastNonzeroMagnitude, 0.0,
            Double.leastNonzeroMagnitude, Double.leastNormalMagnitude
        ],
        monotonicity: .nonDecreasing,
        parity: .odd
    ) {
        var rng = SeededSplitMix64(seed: 0x5160_2026)
        return (0..<1500).map { _ in
            let exp = Int(rng.next() % 2098) - 1074
            let v = scalbn(1.0 + rng.nextUnit(), exp)
            return (rng.next() & 1) == 0 ? v : -v
        }
    }

    private static let fractAdversarial = UnaryAdversarialSpec(
        regimeAnchors: [-2.0, -1.0, -Double.leastNonzeroMagnitude, 0.0, 1.0, 2.0, 0x1.0p52],
        monotonicity: nil,
        parity: nil
    ) {
        var rng = SeededSplitMix64(seed: 0xF4AC_2026)
        var xs: [Double] = []
        xs.reserveCapacity(3000)
        for k in -200...200 {
            let v = Double(k)
            xs.append(v.nextDown)
            xs.append(v)
            xs.append(v.nextUp)
        }
        for _ in 0..<2000 {
            let exp = Int(rng.next() % 115) - 60
            let v = scalbn(1.0 + rng.nextUnit(), exp)
            xs.append((rng.next() & 1) == 0 ? v : -v)
        }
        return xs
    }
}

extension SIMDBinaryOperation {
    private static let atan2Adversarial = BinaryAdversarialSpec(
        isCommutative: false,
        fuzzPairs: {
            var rng = SeededSplitMix64(seed: 0xA7A2_2026)
            var pairs: [BinaryInput] = []
            pairs.reserveCapacity(4000)
            for _ in 0..<2500 {
                let y = (rng.nextUnit() * 2.0 - 1.0) * 10.0
                let x = (rng.nextUnit() * 2.0 - 1.0) * 10.0
                pairs.append(BinaryInput(a: y, b: x))
            }
            for _ in 0..<1500 {
                let ey = Int(rng.next() % 2098) - 1074
                let ex = Int(rng.next() % 2098) - 1074
                let y = scalbn(1.0 + rng.nextUnit(), ey)
                let x = scalbn(1.0 + rng.nextUnit(), ex)
                pairs.append(
                    BinaryInput(a: (rng.next() & 1) == 0 ? y : -y, b: (rng.next() & 1) == 0 ? x : -x))
            }
            return pairs
        },
        algebraicChecks: {
            var checks: [(BinaryInput, ExpectedIEEE754Result)] = []
            for v in [Double.leastNonzeroMagnitude, 1.0e-100, 0.5, 1.0, 42.0, 1.0e100, Double.greatestFiniteMagnitude] {
                checks.append((BinaryInput(a: v, b: v), .finite(Double.pi * 0.25, maxULP: 1)))
                checks.append((BinaryInput(a: -v, b: v), .finite(-Double.pi * 0.25, maxULP: 1)))
                checks.append((BinaryInput(a: v, b: -v), .finite(3.0 * Double.pi * 0.25, maxULP: 1)))
                checks.append((BinaryInput(a: -v, b: -v), .finite(-3.0 * Double.pi * 0.25, maxULP: 1)))
            }
            return checks
        }
    )

    private static let hypotAdversarial = BinaryAdversarialSpec(
        isCommutative: true,
        fuzzPairs: {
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

    private static let stepAdversarial = BinaryAdversarialSpec(
        isCommutative: false,
        fuzzPairs: {
            var rng = SeededSplitMix64(seed: 0x57E9_2026)
            return (0..<2000).map { idx in
                let edge = (rng.nextUnit() * 2.0 - 1.0) * 100.0
                let x: Double =
                    switch idx % 4 {
                    case 0: edge.nextDown
                    case 1: edge
                    case 2: edge.nextUp
                    default: (rng.nextUnit() * 2.0 - 1.0) * 100.0
                    }
                return BinaryInput(a: x, b: edge)
            }
        },
        algebraicChecks: { [] }
    )

    /// Compile-time exhaustive adversarial & algebraic spec (zero `default:` branches).
    var adversarialSpec: BinaryAdversarialSpec {
        switch self {
        case .pow: Self.powAdversarial
        case .atan2: Self.atan2Adversarial
        case .hypot: Self.hypotAdversarial
        case .min, .max, .minimum, .maximum: Self.minMaxAdversarial
        case .step: Self.stepAdversarial
        }
    }

    private static let powAdversarial = BinaryAdversarialSpec(
        isCommutative: false,
        fuzzPairs: {
            var rng = SeededSplitMix64(seed: 0x9040_2026)
            var pairs: [BinaryInput] = []
            pairs.reserveCapacity(6500)
            for idx in 0..<256 {
                let mid = 1.0 + (Double(idx) + 0.5) / 256.0
                let target = (rng.nextUnit() * 2.0 - 1.0) * 1018.0
                pairs.append(BinaryInput(a: mid, b: target / Foundation.log2(mid)))
                let carry = scalbn(2.0 - (1.0 / 512.0) * rng.nextUnit(), Int(rng.next() % 2046) - 1022)
                let lc = Foundation.log2(carry)
                if lc != 0.0 {
                    pairs.append(BinaryInput(a: carry, b: target / lc))
                }
            }
            for _ in 0..<2000 {
                let x = 1.0 + (rng.nextUnit() * 2.0 - 1.0) * 0.02
                if x <= 0.0 || x == 1.0 { continue }
                let target = (rng.nextUnit() * 2.0 - 1.0) * 1076.0
                pairs.append(BinaryInput(a: x, b: target / Foundation.log2(x)))
            }
            for _ in 0..<1500 {
                let x = 0.01 + rng.nextUnit() * 100.0
                if x == 1.0 { continue }
                let target =
                    (rng.next() & 1) == 0
                    ? (1018.0 + rng.nextUnit() * 8.0)
                    : (-1076.0 + rng.nextUnit() * 58.0)
                pairs.append(BinaryInput(a: x, b: target / Foundation.log2(x)))
            }
            for _ in 0..<1500 {
                switch rng.next() % 4 {
                case 0:
                    let x = scalbn(1.0 + rng.nextUnit(), -1074 + Int(rng.next() % 52))
                    pairs.append(BinaryInput(a: x, b: (rng.nextUnit() * 2.0 - 1.0) * 2.0))

                case 1:
                    let x = -(0.01 + rng.nextUnit() * 10.0)
                    pairs.append(BinaryInput(a: x, b: Double(Int64(rng.next() % 2000) - 1000)))

                case 2:
                    let x = -(0.9999999999999 + rng.nextUnit() * 2e-13)
                    pairs.append(BinaryInput(a: x, b: Double((1 << 52) + Int64(rng.next() % 1000))))

                default:
                    let x = -(0.01 + rng.nextUnit() * 10.0)
                    pairs.append(BinaryInput(a: x, b: Double(Int64(rng.next() % 100) - 50) + 0.25))
                }
            }
            return pairs
        },
        algebraicChecks: {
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
    )

    private static let minMaxAdversarial = BinaryAdversarialSpec(
        isCommutative: true,
        fuzzPairs: {
            var rng = SeededSplitMix64(seed: 0x0110_2026)
            return (0..<2000).map { _ in
                let a = scalbn(1.0 + rng.nextUnit(), Int(rng.next() % 2098) - 1074)
                let b = scalbn(1.0 + rng.nextUnit(), Int(rng.next() % 2098) - 1074)
                return BinaryInput(
                    a: (rng.next() & 1) == 0 ? a : -a,
                    b: (rng.next() & 1) == 0 ? b : -b
                )
            }
        },
        algebraicChecks: { [] }
    )
}

extension SIMDTernaryOperation {
    /// Compile-time exhaustive adversarial & invariant spec (zero `default:` branches).
    var adversarialSpec: TernaryAdversarialSpec {
        switch self {
        case .clamp, .clampPropagating:
            TernaryAdversarialSpec(checkIdempotenceAndBounds: true) {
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

        case .mix:
            TernaryAdversarialSpec(checkIdempotenceAndBounds: false) {
                var rng = SeededSplitMix64(seed: 0x4110_2026)
                return (0..<2000).map { idx in
                    let a = (rng.nextUnit() * 2.0 - 1.0) * 1e4
                    let b = (rng.nextUnit() * 2.0 - 1.0) * 1e4
                    let t: Double =
                        switch idx % 5 {
                        case 0: 0.0
                        case 1: 1.0
                        case 2: 0.5
                        default: rng.nextUnit() * 3.0 - 1.0
                        }
                    return TernaryInput(x: a, lower: b, upper: t)
                }
            }

        case .smoothstep:
            TernaryAdversarialSpec(checkIdempotenceAndBounds: false) {
                var rng = SeededSplitMix64(seed: 0x5400_2026)
                return (0..<2000).map { _ in
                    let e0 = (rng.nextUnit() * 2.0 - 1.0) * 100.0
                    let e1 = (rng.nextUnit() * 2.0 - 1.0) * 100.0
                    let x = (rng.nextUnit() * 2.0 - 1.0) * 150.0
                    return TernaryInput(x: x, lower: e0, upper: e1)
                }
            }
        }
    }
}

extension SIMDDualUnaryOperation {
    /// Compile-time exhaustive adversarial & invariant spec (zero `default:` branches).
    var adversarialSpec: DualUnaryAdversarialSpec {
        switch self {
        case .sincos:
            let trigSpec = SIMDUnaryOperation.sin.adversarialSpec
            return DualUnaryAdversarialSpec(
                regimeAnchors: trigSpec.regimeAnchors,
                checkPythagorean: true,
                checkParity: true,
                fuzzInputs: trigSpec.fuzzInputs
            )

        case .sincospi:
            let piSpec = SIMDUnaryOperation.sinpi.adversarialSpec
            return DualUnaryAdversarialSpec(
                regimeAnchors: piSpec.regimeAnchors,
                checkPythagorean: true,
                checkParity: true,
                fuzzInputs: piSpec.fuzzInputs
            )
        }
    }
}
