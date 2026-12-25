import Foundation
import SwiftSIMDMath
import SwiftSIMDMathTestSupport
import _SIMDIEEE754Testing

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
    let sampleInputs: @Sendable () -> [Double]

    init(
        monotonicity: MonotonicityInvariant?,
        parity: ParityInvariant?,
        sampleInputs: @escaping @Sendable () -> [Double]
    ) {
        self.monotonicity = monotonicity
        self.parity = parity
        self.sampleInputs = sampleInputs
    }
}

struct BinaryInvariantSpec: Sendable {
    let isCommutative: Bool
    let samplePairs: @Sendable () -> [BinaryInput]
    let algebraicChecks: @Sendable () -> [(BinaryInput, ExpectedIEEE754Result)]

    init(
        isCommutative: Bool = false,
        samplePairs: @escaping @Sendable () -> [BinaryInput],
        algebraicChecks: @escaping @Sendable () -> [(BinaryInput, ExpectedIEEE754Result)] = { [] }
    ) {
        self.isCommutative = isCommutative
        self.samplePairs = samplePairs
        self.algebraicChecks = algebraicChecks
    }
}

struct TernaryInvariantSpec: Sendable {
    let enforcesBoundsAndIdempotence: Bool
    let sampleTriplets: @Sendable () -> [TernaryInput]
    let algebraicChecks: @Sendable () -> [(TernaryInput, ExpectedIEEE754Result)]

    init(
        enforcesBoundsAndIdempotence: Bool = false,
        sampleTriplets: @escaping @Sendable () -> [TernaryInput],
        algebraicChecks: @escaping @Sendable () -> [(TernaryInput, ExpectedIEEE754Result)] = { [] }
    ) {
        self.enforcesBoundsAndIdempotence = enforcesBoundsAndIdempotence
        self.sampleTriplets = sampleTriplets
        self.algebraicChecks = algebraicChecks
    }
}

struct DualUnaryInvariantSpec: Sendable {
    let sampleInputs: @Sendable () -> [Double]
}

// MARK: - Compile-Time Exhaustive Unary Invariant Specs (Zero default: Branches)

extension SIMDUnaryOperation {
    var invariantSpec: UnaryInvariantSpec {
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
        case .rsqrt: Self.rsqrtInvariant
        case .sign: Self.signInvariant
        case .fract: Self.fractInvariant
        case .sinh: Self.sinhInvariant
        case .cosh: Self.coshInvariant
        case .tanh: Self.tanhInvariant
        case .asinh: Self.asinhInvariant
        case .acosh: Self.acoshInvariant
        case .atanh: Self.atanhInvariant
        case .erf: Self.erfInvariant
        case .erfc: Self.erfcInvariant
        case .tgamma: Self.tgammaInvariant
        case .lgamma: Self.lgammaInvariant
        }
    }

    private static let expInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: nil,
    ) {
        var rng = DeterministicSplitMix64(seed: 0xE101_2026)
        var xs: [Double] = []
        xs.reserveCapacity(4500)
        for idx in 0..<1000 {
            xs.append(-746.0 + Double(idx) * (38.0 / 1000.0))
        }
        for _ in 0..<3000 {
            xs.append((rng.nextUnitDouble() * 2.0 - 1.0) * 710.0)
        }
        for exp in stride(from: -1074, through: 10, by: 4) {
            let value = scalbn(1.0 + rng.nextUnitDouble(), exp)
            xs.append(value)
            xs.append(-value)
        }
        return xs
    }

    private static let exp2Invariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: nil,
    ) {
        var rng = DeterministicSplitMix64(seed: 0xE200_2026)
        var xs = (0..<2500).map { _ in (rng.nextUnitDouble() * 2.0 - 1.0) * 1023.0 }
        for k in stride(from: -1075, through: 1024, by: 3) { xs.append(Double(k)) }
        return xs
    }

    private static let exp10Invariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: nil,
    ) {
        var rng = DeterministicSplitMix64(seed: 0xE100_2026)
        var xs = (0..<2500).map { _ in (rng.nextUnitDouble() * 2.0 - 1.0) * 308.0 }
        for k in -324...308 { xs.append(Double(k)) }
        return xs
    }

    private static let expm1Invariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: nil,
    ) {
        var rng = DeterministicSplitMix64(seed: 0xE111_2026)
        var xs = (0..<2000).map { _ in (rng.nextUnitDouble() * 2.0 - 1.0) * 50.0 }
        for exp in stride(from: -1074, through: 9, by: 3) {
            let v = scalbn(1.0 + rng.nextUnitDouble(), exp)
            xs.append(v)
            xs.append(-v)
        }
        return xs
    }

    private static let logInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: nil
    ) {
        var rng = DeterministicSplitMix64(seed: 0x1062_2026)
        var xs: [Double] = []
        xs.reserveCapacity(4500)
        for k in -308...308 {
            xs.append(SIMDMath.exp10(Double(k)))
        }
        for exp in stride(from: -1074, through: 1023, by: 2) {
            let value = scalbn(1.0 + rng.nextUnitDouble(), exp)
            if value > 0.0, value.isFinite { xs.append(value) }
        }
        for _ in 0..<2500 {
            let exp = Int(rng.nextUInt64() % 2098) - 1074
            let value = scalbn(1.0 + rng.nextUnitDouble(), exp)
            if value > 0.0, value.isFinite { xs.append(value) }
        }
        return xs
    }

    private static let log1pInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: nil
    ) {
        var rng = DeterministicSplitMix64(seed: 0x1091_2026)
        var xs = (0..<1500).map { _ in -0.999999 + rng.nextUnitDouble() * 20.0 }
        for exp in stride(from: -1074, through: 1020, by: 4) {
            let v = scalbn(1.0 + rng.nextUnitDouble(), exp)
            if v.isFinite { xs.append(v) }
            if -v > -1.0 { xs.append(-v) }
        }
        return xs
    }

    private static func trigInvariant(parity: ParityInvariant) -> UnaryInvariantSpec {
        UnaryInvariantSpec(monotonicity: nil, parity: parity) {
            var rng = DeterministicSplitMix64(seed: 0x7160_2026)
            var xs: [Double] = []
            xs.reserveCapacity(5000)
            for k in stride(from: 1, through: 333_772, by: 251) {
                let mult = Double(k) * (Double.pi * 0.5)
                xs.append(mult.nextDown)
                xs.append(mult)
                xs.append(mult.nextUp)
            }
            for _ in 0..<1500 {
                xs.append((rng.nextUnitDouble() * 2.0 - 1.0) * 524_288.0)
            }
            for _ in 0..<1000 {
                let exp = 19 + Int(rng.nextUInt64() % 1005)
                let value = scalbn(1.0 + rng.nextUnitDouble(), exp)
                xs.append((rng.nextUInt64() & 1) == 0 ? value : -value)
            }
            return xs
        }
    }

    private static func piTrigInvariant(parity: ParityInvariant) -> UnaryInvariantSpec {
        UnaryInvariantSpec(monotonicity: nil, parity: parity) {
            var rng = DeterministicSplitMix64(seed: 0x3141_2026)
            var xs: [Double] = []
            xs.reserveCapacity(4500)
            for k in -200...200 {
                let half = Double(k) * 0.5
                xs.append(half.nextDown)
                xs.append(half)
                xs.append(half.nextUp)
            }
            for _ in 0..<2000 {
                xs.append((rng.nextUnitDouble() * 2.0 - 1.0) * 1000.0)
            }
            for _ in 0..<1000 {
                let exp = Int(rng.nextUInt64() % 110) - 55
                let v = scalbn(1.0 + rng.nextUnitDouble(), exp)
                xs.append((rng.nextUInt64() & 1) == 0 ? v : -v)
            }
            return xs
        }
    }

    private static let asinInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: .odd
    ) {
        var rng = DeterministicSplitMix64(seed: 0xA510_2026)
        var xs: [Double] = []
        xs.reserveCapacity(4000)
        for idx in 0..<2000 {
            xs.append(-1.0 + Double(idx) * (2.0 / 1999.0))
        }
        for _ in 0..<1500 {
            let v = scalbn(1.0 + rng.nextUnitDouble(), -1 - Int(rng.nextUInt64() % 60))
            xs.append((rng.nextUInt64() & 1) == 0 ? v : -v)
        }
        for _ in 0..<500 {
            let eps = scalbn(1.0 + rng.nextUnitDouble(), -1 - Int(rng.nextUInt64() % 52))
            xs.append(1.0 - eps)
            xs.append(-(1.0 - eps))
        }
        return xs
    }

    private static let acosInvariant = UnaryInvariantSpec(
        monotonicity: .nonIncreasing,
        parity: nil,
        sampleInputs: asinInvariant.sampleInputs
    )

    private static let atanInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: .odd,
    ) {
        var rng = DeterministicSplitMix64(seed: 0xA7A0_2026)
        var xs: [Double] = []
        xs.reserveCapacity(4000)
        for _ in 0..<2500 {
            xs.append((rng.nextUnitDouble() * 2.0 - 1.0) * 5.0)
        }
        for _ in 0..<1500 {
            let exp = Int(rng.nextUInt64() % 2098) - 1074
            let v = scalbn(1.0 + rng.nextUnitDouble(), exp)
            if v.isFinite {
                xs.append((rng.nextUInt64() & 1) == 0 ? v : -v)
            }
        }
        return xs
    }

    private static let absInvariant = UnaryInvariantSpec(monotonicity: nil, parity: .even) {
        var rng = DeterministicSplitMix64(seed: 0xAB50_2026)
        return (0..<1000).map { _ in
            let exp = Int(rng.nextUInt64() % 2098) - 1074
            let value = scalbn(1.0 + rng.nextUnitDouble(), exp)
            return (rng.nextUInt64() & 1) == 0 ? value : -value
        }
    }

    private static let cbrtInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: .odd,
    ) {
        var rng = DeterministicSplitMix64(seed: 0xCB37_2026)
        var xs: [Double] = []
        xs.reserveCapacity(4000)
        for k in -20...20 {
            let cube = Double(k * k * k)
            xs.append(cube.nextDown)
            xs.append(cube)
            xs.append(cube.nextUp)
        }
        for exp in stride(from: -1074, through: 1023, by: 2) {
            let v = scalbn(1.0 + rng.nextUnitDouble(), exp)
            if v.isFinite {
                xs.append(v)
                xs.append(-v)
            }
        }
        return xs
    }

    private static let rsqrtInvariant = UnaryInvariantSpec(
        monotonicity: .nonIncreasing,
        parity: nil
    ) {
        var rng = DeterministicSplitMix64(seed: 0x2502_2026)
        var xs: [Double] = [
            Double.leastNonzeroMagnitude, Double.leastNormalMagnitude, 0.25, 0.5,
            1.0.nextDown, 1.0, 1.0.nextUp, 2.0, 4.0, 9.0, 16.0, 0x1.0p500, Double.greatestFiniteMagnitude
        ]
        xs.reserveCapacity(3000)
        for exp in stride(from: -1074, through: 1023, by: 2) {
            let v = scalbn(1.0 + rng.nextUnitDouble(), exp)
            if v.isFinite, v > 0.0 {
                xs.append(v)
            }
        }
        return xs
    }

    private static let signInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: .odd,
    ) {
        var rng = DeterministicSplitMix64(seed: 0x5160_2026)
        return (0..<1500).map { _ in
            let exp = Int(rng.nextUInt64() % 2098) - 1074
            let v = scalbn(1.0 + rng.nextUnitDouble(), exp)
            return (rng.nextUInt64() & 1) == 0 ? v : -v
        }
    }

    private static let fractInvariant = UnaryInvariantSpec(
        monotonicity: nil,
        parity: nil
    ) {
        var rng = DeterministicSplitMix64(seed: 0xF4AC_2026)
        var xs: [Double] = []
        xs.reserveCapacity(2500)
        for k in -200...200 {
            let v = Double(k)
            xs.append(v.nextDown)
            xs.append(v)
            xs.append(v.nextUp)
        }
        for _ in 0..<1200 {
            let exp = Int(rng.nextUInt64() % 115) - 60
            let v = scalbn(1.0 + rng.nextUnitDouble(), exp)
            xs.append((rng.nextUInt64() & 1) == 0 ? v : -v)
        }
        return xs
    }

    private static let sinhInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: .odd,
    ) {
        var rng = DeterministicSplitMix64(seed: 0x5144_2026)
        var xs = (0..<2000).map { _ in (rng.nextUnitDouble() * 2.0 - 1.0) * 710.4 }
        for exp in stride(from: -1074, through: 9, by: 4) {
            let v = scalbn(1.0 + rng.nextUnitDouble(), exp)
            if v < 710.4 {
                xs.append(v)
                xs.append(-v)
            }
        }
        return xs
    }

    private static let coshInvariant = UnaryInvariantSpec(monotonicity: nil, parity: .even) {
        var rng = DeterministicSplitMix64(seed: 0xC054_2026)
        return (0..<2500).map { _ in (rng.nextUnitDouble() * 2.0 - 1.0) * 710.4 }
    }

    private static let tanhInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: .odd,
    ) {
        var rng = DeterministicSplitMix64(seed: 0x7A44_2026)
        var xs = (0..<2000).map { _ in (rng.nextUnitDouble() * 2.0 - 1.0) * 25.0 }
        for exp in stride(from: -1074, through: 10, by: 4) {
            let v = scalbn(1.0 + rng.nextUnitDouble(), exp)
            xs.append(v)
            xs.append(-v)
        }
        return xs
    }

    private static let asinhInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: .odd,
    ) {
        var rng = DeterministicSplitMix64(seed: 0xA514_2026)
        var xs: [Double] = []
        for exp in stride(from: -1074, through: 1022, by: 2) {
            let v = scalbn(1.0 + rng.nextUnitDouble(), exp)
            if v.isFinite {
                xs.append(v)
                xs.append(-v)
            }
        }
        return xs
    }

    private static let acoshInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: nil
    ) {
        var rng = DeterministicSplitMix64(seed: 0xAC05_2026)
        var xs = (0..<1000).map { _ in 1.0 + rng.nextUnitDouble() * 10.0 }
        for exp in stride(from: 0, through: 1022, by: 1) {
            let v = scalbn(1.0 + rng.nextUnitDouble(), exp)
            if v >= 1.0, v.isFinite { xs.append(v) }
        }
        return xs
    }

    private static let atanhInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: .odd
    ) {
        var rng = DeterministicSplitMix64(seed: 0xA7A4_2026)
        var xs = (0..<2000).map { _ in (rng.nextUnitDouble() * 2.0 - 1.0) * 0.999999 }
        for exp in stride(from: -1074, through: -1, by: 3) {
            let v = scalbn(1.0 + rng.nextUnitDouble(), exp)
            if v < 1.0 {
                xs.append(v)
                xs.append(-v)
            }
        }
        return xs
    }

    private static let erfInvariant = UnaryInvariantSpec(
        monotonicity: .nonDecreasing,
        parity: .odd,
    ) {
        var rng = DeterministicSplitMix64(seed: 0xE2F0_2026)
        var xs = (0..<2500).map { _ in (rng.nextUnitDouble() * 2.0 - 1.0) * 6.5 }
        for exp in stride(from: -1074, through: 3, by: 4) {
            let v = scalbn(1.0 + rng.nextUnitDouble(), exp)
            xs.append(v)
            xs.append(-v)
        }
        return xs
    }

    private static let erfcInvariant = UnaryInvariantSpec(
        monotonicity: .nonIncreasing,
        parity: nil,
    ) {
        var rng = DeterministicSplitMix64(seed: 0xE2FC_2026)
        var xs = (0..<2500).map { _ in -6.5 + rng.nextUnitDouble() * 33.6 }
        for idx in 0..<400 { xs.append(26.4 + Double(idx) * (0.74 / 400.0)) }
        return xs
    }

    private static let tgammaInvariant = UnaryInvariantSpec(
        monotonicity: nil,
        parity: nil
    ) {
        var rng = DeterministicSplitMix64(seed: 0x76A0_2026)
        var xs: [Double] = [0.5, 1.0, 1.5, 2.0, 8.0, 170.0, 171.6]
        for _ in 0..<1000 {
            let neg = -170.5 + rng.nextUnitDouble() * 170.5
            if neg != neg.rounded(.down) { xs.append(neg) }
            xs.append(Double.leastNonzeroMagnitude + rng.nextUnitDouble() * 171.0)
        }
        return xs
    }

    private static let lgammaInvariant = UnaryInvariantSpec(
        monotonicity: nil,
        parity: nil
    ) {
        var rng = DeterministicSplitMix64(seed: 0x16A0_2026)
        var xs: [Double] = [-2.5, -1.5, -0.5, 0.5, 1.0, 1.5, 2.0, 8.0, 1000.0]
        for _ in 0..<1000 {
            let neg = -200.0 + rng.nextUnitDouble() * 200.0
            if neg != neg.rounded(.down) { xs.append(neg) }
            xs.append(Double.leastNonzeroMagnitude + rng.nextUnitDouble() * 1.0e6)
        }
        return xs
    }
}

// MARK: - Compile-Time Exhaustive Binary, Ternary & Dual-Unary Invariant Specs (Zero default: Branches)

extension SIMDBinaryOperation {
    var invariantSpec: BinaryInvariantSpec {
        switch self {
        case .pow: Self.powInvariant
        case .atan2: Self.atan2Invariant
        case .hypot: Self.hypotInvariant
        case .min, .max: Self.minMaxInvariant
        case .step: Self.stepInvariant
        }
    }

    private static let powInvariant = BinaryInvariantSpec(
        samplePairs: {
            var rng = DeterministicSplitMix64(seed: 0xB001_2026)
            return (0..<1000).map { idx in
                let x =
                    idx.isMultiple(of: 2) ? (0.01 + rng.nextUnitDouble() * 20.0) : -(0.01 + rng.nextUnitDouble() * 10.0)
                let y =
                    idx.isMultiple(of: 2)
                    ? (rng.nextUnitDouble() * 10.0 - 5.0) : Double(Int(rng.nextUInt64() % 21) - 10)
                return BinaryInput(a: x, b: y)
            }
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

    private static let atan2Invariant = BinaryInvariantSpec(
        samplePairs: {
            var rng = DeterministicSplitMix64(seed: 0xA7A2_2026)
            return (0..<1000).map { _ in
                let ey = Int(rng.nextUInt64() % 2098) - 1074
                let ex = Int(rng.nextUInt64() % 2098) - 1074
                let y = scalbn(1.0 + rng.nextUnitDouble(), ey)
                let x = scalbn(1.0 + rng.nextUnitDouble(), ex)
                return BinaryInput(a: (rng.nextUInt64() & 1) == 0 ? y : -y, b: (rng.nextUInt64() & 2) == 0 ? x : -x)
            }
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

    private static let hypotInvariant = BinaryInvariantSpec(
        isCommutative: true,
        samplePairs: {
            var rng = DeterministicSplitMix64(seed: 0x1149_2026)
            var pairs: [BinaryInput] = [
                BinaryInput(a: -0.0, b: 0.0), BinaryInput(a: 0.0, b: -0.0),
                BinaryInput(a: .nan, b: 3.0), BinaryInput(a: .infinity, b: .nan),
                BinaryInput(a: SIMDIEEE754.canonicalSignalingNaN, b: 3.0)
            ]
            pairs.reserveCapacity(3505)
            for _ in 0..<2000 {
                let a = (rng.nextUnitDouble() * 2.0 - 1.0) * 100.0
                let b = (rng.nextUnitDouble() * 2.0 - 1.0) * 100.0
                pairs.append(BinaryInput(a: a, b: b))
            }
            for _ in 0..<1500 {
                let ea = Int(rng.nextUInt64() % 2098) - 1074
                let eb = Int(rng.nextUInt64() % 2098) - 1074
                let a = scalbn(1.0 + rng.nextUnitDouble(), ea)
                let b = scalbn(1.0 + rng.nextUnitDouble(), eb)
                pairs.append(
                    BinaryInput(a: (rng.nextUInt64() & 1) == 0 ? a : -a, b: (rng.nextUInt64() & 1) == 0 ? b : -b))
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

    private static let minMaxInvariant = BinaryInvariantSpec(isCommutative: true) {
        var rng = DeterministicSplitMix64(seed: 0x0110_2026)
        var pairs: [BinaryInput] = [
            BinaryInput(a: -0.0, b: 0.0), BinaryInput(a: 0.0, b: -0.0),
            BinaryInput(a: .nan, b: 3.0), BinaryInput(a: .infinity, b: .nan),
            BinaryInput(a: SIMDIEEE754.canonicalSignalingNaN, b: 3.0)
        ]
        pairs.reserveCapacity(2005)
        for _ in 0..<2000 {
            let a = scalbn(1.0 + rng.nextUnitDouble(), Int(rng.nextUInt64() % 2098) - 1074)
            let b = scalbn(1.0 + rng.nextUnitDouble(), Int(rng.nextUInt64() % 2098) - 1074)
            pairs.append(
                BinaryInput(a: (rng.nextUInt64() & 1) == 0 ? a : -a, b: (rng.nextUInt64() & 1) == 0 ? b : -b))
        }
        return pairs
    }

    private static let stepInvariant = BinaryInvariantSpec(
        samplePairs: {
            var rng = DeterministicSplitMix64(seed: 0x57E9_2026)
            return (0..<1000).map { idx in
                let edge =
                    scalbn(1.0 + rng.nextUnitDouble(), Int(rng.nextUInt64() % 2098) - 1074)
                    * ((rng.nextUInt64() & 1) == 0 ? 1 : -1)
                let x: Double =
                    switch idx % 3 {
                    case 0: edge.nextDown.isFinite ? edge.nextDown : edge
                    case 1: edge
                    default: edge.nextUp.isFinite ? edge.nextUp : edge
                    }
                return BinaryInput(a: x, b: edge)
            }
        },
        algebraicChecks: {
            [-100.0, -1.0, 0.0, 1.0, 1.0e100].flatMap { edge in
                [
                    (BinaryInput(a: edge.nextDown, b: edge), .exact(0.0)),
                    (BinaryInput(a: edge, b: edge), .exact(1.0)),
                    (BinaryInput(a: edge.nextUp, b: edge), .exact(1.0))
                ]
            }
        }
    )
}

extension SIMDTernaryOperation {
    var invariantSpec: TernaryInvariantSpec {
        switch self {
        case .clamp:
            TernaryInvariantSpec(enforcesBoundsAndIdempotence: true) {
                var rng = DeterministicSplitMix64(seed: 0xC1A0_2026)
                var triplets: [TernaryInput] = [
                    TernaryInput(x: -0.0, lower: 0.0, upper: 1.0),
                    TernaryInput(x: .nan, lower: -1.0, upper: 1.0),
                    TernaryInput(x: 0.0, lower: .nan, upper: 1.0)
                ]
                triplets.reserveCapacity(2003)
                for _ in 0..<2000 {
                    let x = (rng.nextUnitDouble() * 2.0 - 1.0) * 1e6
                    let a = (rng.nextUnitDouble() * 2.0 - 1.0) * 1e6
                    let b = (rng.nextUnitDouble() * 2.0 - 1.0) * 1e6
                    let swap = (rng.nextUInt64() & 3) == 0
                    let lo = swap ? Swift.max(a, b) : Swift.min(a, b)
                    let hi = swap ? Swift.min(a, b) : Swift.max(a, b)
                    triplets.append(TernaryInput(x: x, lower: lo, upper: hi))
                }
                return triplets
            }

        case .mix:
            TernaryInvariantSpec(
                sampleTriplets: {
                    var rng = DeterministicSplitMix64(seed: 0x4110_2026)
                    return (0..<1000).map { idx in
                        let a = (rng.nextUnitDouble() * 2.0 - 1.0) * 1e4
                        let b = (rng.nextUnitDouble() * 2.0 - 1.0) * 1e4
                        let t: Double =
                            switch idx % 5 {
                            case 0: 0.0
                            case 1: 1.0
                            case 2: 0.5
                            default: rng.nextUnitDouble() * 3.0 - 1.0
                            }
                        return TernaryInput(x: a, lower: b, upper: t)
                    }
                },
                algebraicChecks: {
                    [
                        (TernaryInput(x: -10.0, lower: 20.0, upper: 0.0), .exact(-10.0)),
                        (TernaryInput(x: -10.0, lower: 20.0, upper: 1.0), .exact(20.0)),
                        (TernaryInput(x: 1.0, lower: 5.0, upper: 0.5), .exact(3.0)),
                        (TernaryInput(x: 7.5, lower: 7.5, upper: 0.375), .exact(7.5))
                    ]
                }
            )

        case .smoothstep:
            TernaryInvariantSpec(
                sampleTriplets: {
                    var rng = DeterministicSplitMix64(seed: 0x5400_2026)
                    return (0..<1000).map { idx in
                        let e0 = (rng.nextUnitDouble() * 2.0 - 1.0) * 100.0
                        let e1 = idx.isMultiple(of: 10) ? e0 : (rng.nextUnitDouble() * 2.0 - 1.0) * 100.0
                        let x = (rng.nextUnitDouble() * 2.0 - 1.0) * 150.0
                        return TernaryInput(x: x, lower: e0, upper: e1)
                    }
                },
                algebraicChecks: {
                    [
                        (TernaryInput(x: -1.0, lower: 0.0, upper: 1.0), .exact(0.0)),
                        (TernaryInput(x: 0.0, lower: 0.0, upper: 1.0), .exact(0.0)),
                        (TernaryInput(x: 0.5, lower: 0.0, upper: 1.0), .exact(0.5)),
                        (TernaryInput(x: 1.0, lower: 0.0, upper: 1.0), .exact(1.0)),
                        (TernaryInput(x: 2.0, lower: 0.0, upper: 1.0), .exact(1.0)),
                        (TernaryInput(x: 5.0, lower: 2.0, upper: 8.0), .exact(0.5))
                    ]
                }
            )
        }
    }
}

extension SIMDDualUnaryOperation {
    var invariantSpec: DualUnaryInvariantSpec {
        switch self {
        case .sincos:
            let trigSpec = SIMDUnaryOperation.sin.invariantSpec
            return DualUnaryInvariantSpec { trigSpec.sampleInputs() }

        case .sincospi:
            let piSpec = SIMDUnaryOperation.sinpi.invariantSpec
            return DualUnaryInvariantSpec { piSpec.sampleInputs() }
        }
    }
}
