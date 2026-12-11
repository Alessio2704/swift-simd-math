// MARK: - Shared PRNG & Stratified ULP Neighborhood Utilities

/// Deterministic SplitMix64 generator for reproducible multi-million-point audits and invariant sweeps.
public struct DeterministicSplitMix64: Sendable {
    private var state: UInt64

    public init(seed: UInt64) {
        state = seed
    }

    public mutating func nextUInt64() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    public mutating func nextUnitDouble() -> Double {
        Double(nextUInt64() >> 11) * 0x1.0p-53
    }

    public mutating func nextSignedUnitDouble() -> Double {
        nextUnitDouble() * 2.0 - 1.0
    }

    public mutating func nextSignificand() -> Double {
        1.0 + Double(nextUInt64() >> 12) * 0x1.0p-52
    }

    public mutating func nextFiniteDouble(exponent exp: Int) -> Double {
        if exp < -1022 {
            let subBit = Swift.max(0, Swift.min(51, exp + 1074))
            let lead = UInt64(1) << subBit
            return Double(bitPattern: lead | (nextUInt64() & (lead - 1)))
        }
        return Double(sign: .plus, exponent: exp, significand: nextSignificand())
    }

    public mutating func nextExponentDouble(minExp: Int, maxExp: Int, signed: Bool) -> Double {
        let span = UInt64(maxExp - minExp + 1)
        let exp = minExp + Int(nextUInt64() % span)
        let magnitude = nextFiniteDouble(exponent: exp)
        if signed, (nextUInt64() & 1) != 0 {
            return -magnitude
        }
        return magnitude
    }
}

/// Shared critical anchors and ULP neighborhood generators for both `SwiftSIMDMathTests` and `Tools/MPFRAudit`.
public enum SIMDDomainSamplers: Sendable {
    /// Kahan's hardest Binary64 near-multiples of `pi/2` plus extreme magnitudes up to `greatestFiniteMagnitude`.
    public static let trigCriticalAnchors: [Double] = [
        -Double.greatestFiniteMagnitude, -1.0e200, -1.0e100, -1.0e22,
        -Double(sign: .plus, exponent: 797, significand: 6_381_956_970_095_103.0),
        -524_288.0.nextUp, -524_288.0, -524_288.0.nextDown,
        -Double.pi * 2.0, -Double.pi, -Double.pi * 0.5, -Double.pi * 0.25,
        -Double.leastNonzeroMagnitude, -0.0, 0.0, Double.leastNonzeroMagnitude,
        Double.pi * 0.25, Double.pi * 0.5, Double.pi, Double.pi * 2.0,
        524_288.0.nextDown, 524_288.0, 524_288.0.nextUp,
        Double(bitPattern: 0x4164_5525_B1B6_F85C),
        7.43570781478630000e+13, 2.14112296674652000e+14,
        5.92078722874239300e+15, 6.13489952541704500e+15,
        Double(bitPattern: 0x43CE_3957_08F0_5C22),
        Double(bitPattern: 0x4679_397E_307C_D3AA),
        5.319372648326541e+255,
        Double(sign: .plus, exponent: 797, significand: 6_381_956_970_095_103.0),
        Double(bitPattern: 0x7506_AC5B_262C_A1FF),
        Double(bitPattern: 0x7FE9_21FB_5444_2D18),
        1.0e22, 1.0e100, 1.0e200, 1.0e300, Double.greatestFiniteMagnitude
    ]

    public static let piTrigCriticalAnchors: [Double] = [
        -Double.greatestFiniteMagnitude, -0x1.0p53, -0x1.0p52 - 1.0, -0x1.0p52,
        -0x1.0p52 + 0.5, -2.5, -1.5, -1.0, -0.5, -0.25, -Double.leastNonzeroMagnitude,
        -0.0, 0.0, Double.leastNonzeroMagnitude, 0.25, 0.5, 1.0, 1.5, 2.5,
        0x1.0p50.nextDown, 0x1.0p50, 0x1.0p52 - 0.5, 0x1.0p52, 0x1.0p52 + 1.0,
        0x1.0p53, Double.greatestFiniteMagnitude
    ]

    public static func denseULPWindow(around center: Double, radius: Int = 16) -> [Double] {
        guard center.isFinite else { return [center] }
        var values: [Double] = [center]
        values.reserveCapacity(radius * 2 + 1)
        var up = center
        var down = center
        for _ in 0..<radius {
            up = up.nextUp
            down = down.nextDown
            if up.isFinite { values.append(up) }
            if down.isFinite { values.append(down) }
        }
        return values
    }

    public static func anchorULPNeighborhood(
        around center: Double,
        denseRadius: Int = 8,
        includePrimeStrides: Bool
    ) -> [Double] {
        var values = Self.denseULPWindow(around: center, radius: denseRadius)
        guard includePrimeStrides, center.isFinite else { return values }

        let maxOrdered = Int64(Double.greatestFiniteMagnitude.bitPattern)
        let centerOrdered: Int64 =
            center < 0.0
            ? -Int64(center.bitPattern & 0x7FFF_FFFF_FFFF_FFFF)
            : Int64(center.bitPattern & 0x7FFF_FFFF_FFFF_FFFF)

        func doubleFromOrdered(_ ord: Int64) -> Double {
            let clamped = Swift.min(Swift.max(ord, -maxOrdered), maxOrdered)
            if clamped < 0 {
                return Double(bitPattern: UInt64(-clamped) | 0x8000_0000_0000_0000)
            }
            return Double(bitPattern: UInt64(clamped))
        }

        if denseRadius < 32 {
            for offset in Int64(denseRadius + 1)...Int64(32) {
                values.append(doubleFromOrdered(centerOrdered + offset))
                values.append(doubleFromOrdered(centerOrdered - offset))
            }
        }
        for step in stride(from: Int64(93), through: Int64(24_576), by: 61) {
            values.append(doubleFromOrdered(centerOrdered + step))
            values.append(doubleFromOrdered(centerOrdered - step))
        }
        return values
    }
}

// MARK: - Shared Domain & Codomain Contracts

/// Mathematical domain of a unary operation over finite `Double` inputs.
public enum SIMDUnaryDomain: Sendable {
    case allFinite
    case positive
    case greaterThanMinusOne
    case unitClosed
    case unitOpen
    case atLeastOne
    case nonPoleReal

    public func contains(_ x: Double) -> Bool {
        guard x.isFinite else { return false }
        return switch self {
        case .allFinite: true
        case .positive: x > 0.0
        case .greaterThanMinusOne: x > -1.0
        case .unitClosed: x >= -1.0 && x <= 1.0
        case .unitOpen: x > -1.0 && x < 1.0
        case .atLeastOne: x >= 1.0
        case .nonPoleReal: x > 0.0 || x != x.rounded(.down)
        }
    }
}

/// Mathematical codomain contract of an operation (accepts `NaN` for out-of-domain inputs).
public enum SIMDCodomain: Sendable {
    case unbounded
    case nonNegative
    case atLeast(Double)
    case closed(ClosedRange<Double>)
    case halfOpenUpper(low: Double, high: Double)
    case discreteSet([Double])

    public func contains(_ y: Double) -> Bool {
        if y.isNaN { return true }
        return switch self {
        case .unbounded: true
        case .nonNegative: y >= 0.0
        case .atLeast(let low): y >= low
        case .closed(let range): y >= range.lowerBound && y <= range.upperBound
        case let .halfOpenUpper(low, high): y >= low && y < high
        case .discreteSet(let values): values.contains(y)
        }
    }
}

/// Optional absolute-error tolerance for negative arguments near a zero of the target function
/// (for example `lgamma(x)` near negative roots where relative ULP blows up).
public struct SIMDNearZeroNegativeAbsTolerance: Sendable, Equatable {
    public let absThreshold: Double
    public let absTolerance: Double

    public init(absThreshold: Double, absTolerance: Double) {
        self.absThreshold = absThreshold
        self.absTolerance = absTolerance
    }
}

// MARK: - Compile-Time Exhaustive Unary Operation Contracts (Zero default: Branches)

extension SIMDUnaryOperation {
    /// Negative-argument near-zero absolute tolerance (compile-time exhaustive, zero `default:` branches).
    public var nearZeroNegativeAbsTolerance: SIMDNearZeroNegativeAbsTolerance? {
        switch self {
        case .lgamma:
            SIMDNearZeroNegativeAbsTolerance(absThreshold: 0.5, absTolerance: 4.0 * Double.ulpOfOne)

        case .exp, .exp2, .exp10, .expm1, .log, .log2, .log10, .log1p,
            .sin, .cos, .tan, .asin, .acos, .atan, .sinpi, .cospi, .tanpi,
            .abs, .cbrt, .sign, .fract, .sinh, .cosh, .tanh, .asinh, .acosh, .atanh,
            .erf, .erfc, .tgamma:
            nil
        }
    }

    /// Verifies `actual` against a golden vector using this operation's full accuracy contract
    /// (exact special-value semantics, ULP bound, and any negative near-zero absolute tolerance).
    public func matchesGoldenVector(_ vector: UnaryGoldenVector, actual: Double) -> Bool {
        if ieee754MatchesReference(actual, expectedBits: vector.expectedBits, maxULP: vector.maxULP) {
            return true
        }
        guard let nearZero = self.nearZeroNegativeAbsTolerance else {
            return false
        }
        let expected = vector.expected
        guard vector.input < 0.0, actual.isFinite, expected.isFinite, !(expected == 0.0 && actual == 0.0) else {
            return false
        }
        return Swift.abs(expected) < nearZero.absThreshold
            && Swift.abs(actual - expected) <= nearZero.absTolerance
    }
    public var contractMaxULP: UInt64 {
        switch self {
        case .abs, .sign, .fract: 0
        case .exp, .exp2, .exp10, .log, .log2, .log10, .log1p, .cbrt: 1

        case .expm1, .sin, .cos, .tan, .asin, .acos, .atan, .sinpi, .cospi, .tanpi,
            .sinh, .cosh, .tanh, .asinh, .acosh, .atanh, .erf:
            2

        case .tgamma, .lgamma: 4

        case .erfc: 6
        }
    }

    public var domain: SIMDUnaryDomain {
        switch self {
        case .log, .log2, .log10: .positive
        case .log1p: .greaterThanMinusOne
        case .asin, .acos: .unitClosed
        case .acosh: .atLeastOne
        case .atanh: .unitOpen
        case .tgamma, .lgamma: .nonPoleReal

        case .exp, .exp2, .exp10, .expm1, .sin, .cos, .tan, .atan,
            .sinpi, .cospi, .tanpi, .abs, .cbrt, .sign, .fract,
            .sinh, .cosh, .tanh, .asinh, .erf, .erfc:
            .allFinite
        }
    }

    public var codomain: SIMDCodomain {
        switch self {
        case .exp, .exp2, .exp10, .abs, .acosh: .nonNegative
        case .expm1: .atLeast(-1.0)
        case .sin, .cos, .sinpi, .cospi, .tanh, .erf: .closed(-1.0...1.0)
        case .asin, .atan: .closed((-Double.pi * 0.5)...(Double.pi * 0.5))
        case .acos: .closed(0.0...Double.pi)
        case .sign: .discreteSet([-1.0, 0.0, 1.0])
        case .fract: .halfOpenUpper(low: 0.0, high: 1.0)
        case .cosh: .atLeast(1.0)
        case .erfc: .closed(0.0...2.0)

        case .log, .log2, .log10, .log1p, .tan, .tanpi, .cbrt, .sinh, .asinh, .atanh, .tgamma, .lgamma:
            .unbounded
        }
    }

    public var criticalAnchors: [Double] {
        switch self {
        case .exp:
            [
                -746.0, -745.1332191019412, -715.785592, -708.3964185322641, -708.0,
                -1.0, -0.0, 0.0, 1.0, 708.0, 709.782712893384,
                Double(bitPattern: 0x4086_2E42_FEFA_39EF),
                Double(bitPattern: 0xC087_4910_D52D_3052)
            ]

        case .exp2:
            [-1075.0, -1074.0, -1022.0, -0.0, 0.0, 0.5, 1022.0, 1023.0, 1023.9999999999999, 1024.0]

        case .exp10:
            [
                -324.0, -323.3062153431158, -307.6526555685888, -307.0, -0.0, 0.0, 1.0, 22.0, 307.0, 308.2547155599167,
                309.0
            ]

        case .expm1:
            [
                -40.0, -37.0, -0.35, -0.34657359027997264, -1.0e-12, -0.0, 0.0,
                1.0e-12, 0.34657359027997264, 0.3760586277533662, 0.69314718, 708.0, 709.782712893384
            ]

        case .log:
            [
                Double.leastNonzeroMagnitude, Double.leastNormalMagnitude, 0.5,
                0.7071067811865476, 1.0.nextDown, 1.0, 1.4142135623730951, 2.0, 10.0
            ]

        case .log2:
            [Double.leastNonzeroMagnitude, Double.leastNormalMagnitude, 0.5, 1.0.nextDown, 1.0, 2.0, 0x1.0p500]

        case .log10:
            [Double.leastNonzeroMagnitude, Double.leastNormalMagnitude, 0.1, 1.0.nextDown, 1.0, 10.0, 1.0e100]

        case .log1p:
            [
                -1.0.nextUp, -0.9999999999999999, -0.5, -0.2928932188134525,
                -0.0, 0.0, 0.4142135623730951, 1.0, Double.greatestFiniteMagnitude
            ]

        case .sin, .cos, .tan:
            SIMDDomainSamplers.trigCriticalAnchors

        case .asin, .acos:
            [-1.0, -1.0.nextUp, -0.5, -0.0, 0.0, 0.5, 1.0.nextDown, 1.0]

        case .atan:
            [
                -Double.greatestFiniteMagnitude, -2.414213562373095, -0.414213562373095,
                -0.0, 0.0, 0.414213562373095, 2.414213562373095, 1.0e10, Double.greatestFiniteMagnitude
            ]

        case .sinpi, .cospi, .tanpi:
            SIMDDomainSamplers.piTrigCriticalAnchors

        case .abs:
            [-Double.greatestFiniteMagnitude, -Double.leastNonzeroMagnitude, -0.0, 0.0, 1.0]

        case .cbrt:
            [
                -Double.greatestFiniteMagnitude, -Double.leastNormalMagnitude, -Double.leastNonzeroMagnitude,
                -0.0, 0.0, Double.leastNormalMagnitude, 1.0, 2.0, 4.0, 8.0, 27.0, 64.0,
                0x1.0p300, 8.455e+266, 2.364e+284, 6.492e+298, Double.greatestFiniteMagnitude
            ]

        case .sign:
            [
                -Double.greatestFiniteMagnitude, -Double.leastNormalMagnitude, -Double.leastNonzeroMagnitude,
                -0.0, 0.0, Double.leastNonzeroMagnitude, Double.leastNormalMagnitude, 1.0
            ]

        case .fract:
            [-0x1.0p52, -1.0, -1.0.nextUp, -Double.leastNonzeroMagnitude, -0.0, 0.0, 1.0.nextDown, 1.0, 0x1.0p52]

        case .sinh:
            [
                -711.0, -710.4758600739439, -708.0, -1.0, -0.8828125, -0.7982323160529248, -0.5,
                -0.0, 0.0, 0.34657359, 0.5, 0.7982323160529248, 0.8828125, 1.0, 22.0, 708.0, 709.78, 710.4758600739439
            ]

        case .cosh:
            [-711.0, -710.4758600739439, -708.0, -1.0, -0.5, -0.0, 0.0, 0.5, 1.0, 708.0, 710.4758600739439]

        case .tanh:
            [
                -25.0, -20.0, -0.5625, -0.5, -0.0, 0.0, 0.34657359, 0.5, 0.500000000000002,
                0.5625, 1.0, 19.5, 20.0, 25.0, 352.0
            ]

        case .asinh:
            [
                -Double.greatestFiniteMagnitude, -0.5, -0.0, 0.0, 0.125, 0.5, 1.0, 0x1.0p26, 0x1.0p28, 1.0e100,
                Double.greatestFiniteMagnitude
            ]

        case .acosh:
            [1.0, 1.0.nextUp, 1.0001, 1.5, 2.0, 0x1.0p26, 0x1.0p28, 1.0e100, Double.greatestFiniteMagnitude]

        case .atanh:
            [-1.0.nextUp, -0.5, -Double.leastNonzeroMagnitude, -0.0, 0.0, 0.5, 1.0.nextDown]

        case .erf:
            [-6.5, -6.0, -1.84, -0.84375, -0.0, 0.0, 0.84375, 1.84, 4.5, 6.0, 6.5]

        case .erfc:
            [-6.0, -0.84375, 0.0, 0.84375, 1.84, 4.5, 26.54, 27.1, 27.2, 27.35]

        case .tgamma:
            [-171.5, -170.5, -24.821860057464534, -10.5, -0.5, 0.5, 1.0, 8.0, 170.0, 171.624]

        case .lgamma:
            [-100.5, -10.5, -2.7467848223885483, -1.5, -0.5, 0.5, 1.0, 1.5, 2.0, 8.0, 1.0e100]
        }
    }
}

// MARK: - Compile-Time Exhaustive Multi-Arity Operation Contracts (Zero default: Branches)

extension SIMDBinaryOperation {
    public var contractMaxULP: UInt64 {
        switch self {
        case .min, .max, .minimum, .maximum, .step: 0
        case .hypot: 1
        case .pow, .atan2: 2
        }
    }

    public var codomain: SIMDCodomain {
        switch self {
        case .atan2: .closed((-Double.pi)...Double.pi)
        case .hypot: .nonNegative
        case .step: .discreteSet([0.0, 1.0])
        case .pow, .min, .max, .minimum, .maximum: .unbounded
        }
    }

    public var criticalAnchors: [(Double, Double)] {
        switch self {
        case .pow:
            [
                (2.0, 1023.0), (2.0, -1074.0), (1.0.nextUp, 1.0e18), (-2.0, -3.0),
                (1.0, SIMDIEEE754Constants.canonicalSignalingNaN),
                (SIMDIEEE754Constants.canonicalSignalingNaN, 0.0),
                (1.0, Double(bitPattern: 0x7FF8_0000_0000_0042))
            ]

        case .atan2:
            [
                (1.0, 1.0), (-1.0, -1.0), (0.0, -0.0), (-0.0, -0.0),
                (-4.0 * Double.leastNonzeroMagnitude, 2.0 * Double.leastNonzeroMagnitude),
                (Double.greatestFiniteMagnitude, Double.greatestFiniteMagnitude),
                (1.0e-300, 1.0e300)
            ]

        case .hypot:
            [
                (3.0, 4.0), (0x1.0p500, 0x1.0p500), (0x1.0p-450, 0x1.0p-450),
                (1.0e308, 1.0e308), (Double.leastNonzeroMagnitude, Double.leastNonzeroMagnitude),
                (.infinity, .nan)
            ]

        case .min, .max:
            [(-5.0, 0.0), (-0.0, 0.0), (0.0, -0.0), (.nan, 3.0), (SIMDIEEE754Constants.canonicalSignalingNaN, 3.0)]

        case .minimum, .maximum:
            [
                (-5.0, 0.0), (-0.0, 0.0), (0.0, -0.0), (.nan, 3.0), (3.0, .nan),
                (SIMDIEEE754Constants.canonicalSignalingNaN, 3.0)
            ]

        case .step:
            [(1.0.nextDown, 1.0), (1.0, 1.0), (1.0.nextUp, 1.0), (-0.0, 0.0), (.nan, 0.0)]
        }
    }
}

extension SIMDTernaryOperation {
    public var contractMaxULP: UInt64 {
        switch self {
        case .clamp, .clampPropagating, .mix, .smoothstep: 0
        }
    }

    public var codomain: SIMDCodomain {
        switch self {
        case .smoothstep: .closed(0.0...1.0)
        case .clamp, .clampPropagating, .mix: .unbounded
        }
    }

    public var criticalAnchors: [(Double, Double, Double)] {
        switch self {
        case .clamp:
            [(-15.0, -10.0, 10.0), (0.0, -10.0, 10.0), (15.0, -10.0, 10.0), (.nan, -1.0, 1.0)]

        case .clampPropagating:
            [
                (-15.0, -10.0, 10.0), (0.0, -10.0, 10.0), (15.0, -10.0, 10.0),
                (.nan, -1.0, 1.0), (0.0, .nan, 1.0), (0.0, -1.0, .nan)
            ]

        case .mix:
            [(1.0, 5.0, 0.0), (1.0, 5.0, 0.5), (1.0, 5.0, 1.0), (-10.0, 20.0, 0.25)]

        case .smoothstep:
            [(-1.0, 0.0, 1.0), (0.25, 0.0, 1.0), (0.5, 0.0, 1.0), (2.0, 0.0, 1.0)]
        }
    }
}

extension SIMDDualUnaryOperation {
    public var contractMaxULP: UInt64 {
        switch self {
        case .sincos, .sincospi: 2
        }
    }

    public var domain: SIMDUnaryDomain {
        switch self {
        case .sincos, .sincospi: .allFinite
        }
    }

    public var codomain: (first: SIMDCodomain, second: SIMDCodomain) {
        switch self {
        case .sincos, .sincospi: (first: .closed(-1.0...1.0), second: .closed(-1.0...1.0))
        }
    }

    public var criticalAnchors: [Double] {
        switch self {
        case .sincos: SIMDDomainSamplers.trigCriticalAnchors
        case .sincospi: SIMDDomainSamplers.piTrigCriticalAnchors
        }
    }
}
