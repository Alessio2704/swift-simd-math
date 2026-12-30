import Foundation
import SwiftSIMDMathTestSupport
import _SIMDTesting

// MARK: - Global Mathematical & Algebraic Invariant Spec Containers

enum MonotonicityInvariant: Sendable {
    case nonDecreasing
    case nonIncreasing
}

enum ParityInvariant: Sendable {
    case odd
    case even
}

struct UnaryInverseSpec: Sendable {
    let forward: SIMDUnaryOperation
    let branchBounds: ClosedRange<Double>?
    let openPoleBounds: Bool

    init(
        forward: SIMDUnaryOperation,
        branchBounds: ClosedRange<Double>? = nil,
        openPoleBounds: Bool = false
    ) {
        self.forward = forward
        self.branchBounds = branchBounds
        self.openPoleBounds = openPoleBounds
    }
}

struct UnaryInvariantSpec: Sendable {
    let monotonicity: MonotonicityInvariant?
    let parity: ParityInvariant?
    let inverseOf: UnaryInverseSpec?
    let complement: SIMDUnaryOperation?
    let satisfiesEulerReflection: Bool

    init(
        monotonicity: MonotonicityInvariant? = nil,
        parity: ParityInvariant? = nil,
        inverseOf: UnaryInverseSpec? = nil,
        complement: SIMDUnaryOperation? = nil,
        satisfiesEulerReflection: Bool = false
    ) {
        self.monotonicity = monotonicity
        self.parity = parity
        self.inverseOf = inverseOf
        self.complement = complement
        self.satisfiesEulerReflection = satisfiesEulerReflection
    }
}

struct BinaryInvariantSpec: Sendable {
    let isCommutative: Bool
    let inverseOf: SIMDBinaryOperation?
    let complement: SIMDBinaryOperation?
    let algebraicChecks: @Sendable () -> [(BinaryInput, ExpectedIEEE754Result)]

    init(
        isCommutative: Bool = false,
        inverseOf: SIMDBinaryOperation? = nil,
        complement: SIMDBinaryOperation? = nil,
        algebraicChecks: @escaping @Sendable () -> [(BinaryInput, ExpectedIEEE754Result)] = { [] }
    ) {
        self.isCommutative = isCommutative
        self.inverseOf = inverseOf
        self.complement = complement
        self.algebraicChecks = algebraicChecks
    }
}

struct TernaryInvariantSpec: Sendable {
    let enforcesBoundsAndIdempotence: Bool
    let inverseOf: SIMDTernaryOperation?
    let hasSymmetricComplement: Bool
    let hasSymmetricMidpoint: Bool
    let algebraicChecks: @Sendable () -> [(TernaryInput, ExpectedIEEE754Result)]

    init(
        enforcesBoundsAndIdempotence: Bool = false,
        inverseOf: SIMDTernaryOperation? = nil,
        hasSymmetricComplement: Bool = false,
        hasSymmetricMidpoint: Bool = false,
        algebraicChecks: @escaping @Sendable () -> [(TernaryInput, ExpectedIEEE754Result)] = { [] }
    ) {
        self.enforcesBoundsAndIdempotence = enforcesBoundsAndIdempotence
        self.inverseOf = inverseOf
        self.hasSymmetricComplement = hasSymmetricComplement
        self.hasSymmetricMidpoint = hasSymmetricMidpoint
        self.algebraicChecks = algebraicChecks
    }
}

struct DualUnaryInvariantSpec: Sendable {
    let firstComponent: SIMDUnaryOperation
    let secondComponent: SIMDUnaryOperation
    let firstParity: ParityInvariant?
    let secondParity: ParityInvariant?
    let pythagoreanSumIsOne: Bool

    init(
        firstComponent: SIMDUnaryOperation,
        secondComponent: SIMDUnaryOperation,
        firstParity: ParityInvariant? = nil,
        secondParity: ParityInvariant? = nil,
        pythagoreanSumIsOne: Bool = false
    ) {
        self.firstComponent = firstComponent
        self.secondComponent = secondComponent
        self.firstParity = firstParity
        self.secondParity = secondParity
        self.pythagoreanSumIsOne = pythagoreanSumIsOne
    }
}

enum SIMDInvariantSampleFactory {
    static func unarySamples(for spec: SIMDUnarySpec, seed: UInt64, count: Int = 2048) -> [Double] {
        spec.domain.sampleStratifiedCorpus(
            count: count,
            seed: seed,
            focusRange: spec.allCutoffs.derivedFocusRange,
            pointsOfInterest: spec.pointsOfInterest
        )
    }

    static func dualUnarySamples(for spec: SIMDDualUnarySpec, seed: UInt64, count: Int = 2048) -> [Double] {
        spec.domain.sampleStratifiedCorpus(
            count: count,
            seed: seed,
            focusRange: spec.allCutoffs.derivedFocusRange,
            pointsOfInterest: spec.pointsOfInterest
        )
    }

    static func binaryPairs(for spec: SIMDBinarySpec, seed: UInt64, count: Int = 1536) -> [BinaryInput] {
        let xs = spec.domains.0.sampleStratifiedCorpus(
            count: count,
            seed: seed,
            focusRange: spec.allCutoffs.0.derivedFocusRange,
            pointsOfInterest: spec.pointsOfInterest.map(\.0)
        )
        let ys = spec.domains.1.sampleStratifiedCorpus(
            count: count,
            seed: seed &+ 0x9E37_79B9_7F4A_7C15,
            focusRange: spec.allCutoffs.1.derivedFocusRange,
            pointsOfInterest: spec.pointsOfInterest.map(\.1)
        )
        let n = Swift.max(xs.count, ys.count)
        return (0..<n).map { idx in
            BinaryInput(a: xs[idx % xs.count], b: ys[idx % ys.count])
        }
    }

    static func ternaryTriplets(for spec: SIMDTernarySpec, seed: UInt64, count: Int = 1024) -> [TernaryInput] {
        let v0 = spec.domains.0.sampleStratifiedCorpus(
            count: count,
            seed: seed,
            focusRange: spec.allCutoffs.0.derivedFocusRange,
            pointsOfInterest: spec.pointsOfInterest.map(\.0)
        )
        let v1 = spec.domains.1.sampleStratifiedCorpus(
            count: count,
            seed: seed &+ 0x9E37_79B9_7F4A_7C15,
            focusRange: spec.allCutoffs.1.derivedFocusRange,
            pointsOfInterest: spec.pointsOfInterest.map(\.1)
        )
        let v2 = spec.domains.2.sampleStratifiedCorpus(
            count: count,
            seed: seed &+ 0xBF58_476D_1CE4_E5B9,
            focusRange: spec.allCutoffs.2.derivedFocusRange,
            pointsOfInterest: spec.pointsOfInterest.map(\.2)
        )
        let n = Swift.max(v0.count, Swift.max(v1.count, v2.count))
        return (0..<n).map { idx in
            TernaryInput(x: v0[idx % v0.count], lower: v1[idx % v1.count], upper: v2[idx % v2.count])
        }
    }
}

extension SIMDDualUnaryOperation {
    var invariantSpec: DualUnaryInvariantSpec {
        switch self {
        case .sincos:
            DualUnaryInvariantSpec(
                firstComponent: .sin,
                secondComponent: .cos,
                firstParity: .odd,
                secondParity: .even,
                pythagoreanSumIsOne: true
            )

        case .sincospi:
            DualUnaryInvariantSpec(
                firstComponent: .sinpi,
                secondComponent: .cospi,
                firstParity: .odd,
                secondParity: .even,
                pythagoreanSumIsOne: true
            )
        }
    }
}

// MARK: - Compile-Time Exhaustive Unary Invariant Specs (Zero default: Branches)

extension SIMDUnaryOperation {
    var invariantSpec: UnaryInvariantSpec {
        switch self {
        case .exp, .exp2, .exp10, .expm1:
            UnaryInvariantSpec(monotonicity: .nonDecreasing)

        case .log:
            UnaryInvariantSpec(monotonicity: .nonDecreasing, inverseOf: UnaryInverseSpec(forward: .exp))

        case .log2:
            UnaryInvariantSpec(monotonicity: .nonDecreasing, inverseOf: UnaryInverseSpec(forward: .exp2))

        case .log10:
            UnaryInvariantSpec(monotonicity: .nonDecreasing, inverseOf: UnaryInverseSpec(forward: .exp10))

        case .log1p:
            UnaryInvariantSpec(monotonicity: .nonDecreasing, inverseOf: UnaryInverseSpec(forward: .expm1))

        case .sin, .tan, .sinpi, .tanpi:
            UnaryInvariantSpec(parity: .odd)

        case .cos, .cospi, .abs, .cosh:
            UnaryInvariantSpec(parity: .even)

        case .asin:
            UnaryInvariantSpec(
                monotonicity: .nonDecreasing,
                parity: .odd,
                inverseOf: UnaryInverseSpec(forward: .sin, branchBounds: -Double.pi * 0.5...Double.pi * 0.5)
            )

        case .acos:
            UnaryInvariantSpec(
                monotonicity: .nonIncreasing,
                inverseOf: UnaryInverseSpec(forward: .cos, branchBounds: 0.0...Double.pi)
            )

        case .atan:
            UnaryInvariantSpec(
                monotonicity: .nonDecreasing,
                parity: .odd,
                inverseOf: UnaryInverseSpec(
                    forward: .tan,
                    branchBounds: -Double.pi * 0.5...Double.pi * 0.5,
                    openPoleBounds: true
                )
            )

        case .asinh:
            UnaryInvariantSpec(monotonicity: .nonDecreasing, parity: .odd, inverseOf: UnaryInverseSpec(forward: .sinh))

        case .acosh:
            UnaryInvariantSpec(
                monotonicity: .nonDecreasing,
                inverseOf: UnaryInverseSpec(forward: .cosh, branchBounds: 0.0...Double.greatestFiniteMagnitude)
            )

        case .atanh:
            UnaryInvariantSpec(monotonicity: .nonDecreasing, parity: .odd, inverseOf: UnaryInverseSpec(forward: .tanh))

        case .cbrt, .sign, .sinh, .tanh, .erf:
            UnaryInvariantSpec(monotonicity: .nonDecreasing, parity: .odd)

        case .erfc:
            UnaryInvariantSpec(monotonicity: .nonIncreasing, complement: .erf)

        case .erfinv:
            UnaryInvariantSpec(monotonicity: .nonDecreasing, parity: .odd, inverseOf: UnaryInverseSpec(forward: .erf))

        case .erfcinv:
            UnaryInvariantSpec(monotonicity: .nonIncreasing, inverseOf: UnaryInverseSpec(forward: .erfc))

        case .rsqrt:
            UnaryInvariantSpec(monotonicity: .nonIncreasing)

        case .lgamma:
            UnaryInvariantSpec(satisfiesEulerReflection: true)

        case .fract, .tgamma:
            UnaryInvariantSpec()
        }
    }
}

// MARK: - Compile-Time Exhaustive Binary & Ternary Invariant Specs (Zero default: Branches)

extension SIMDBinaryOperation {
    var invariantSpec: BinaryInvariantSpec {
        switch self {
        case .pow: Self.powInvariant
        case .atan2: Self.atan2Invariant
        case .hypot: Self.hypotInvariant
        case .min, .max: BinaryInvariantSpec(isCommutative: true)
        case .step: Self.stepInvariant
        case .lbeta: Self.lbetaInvariant
        case .regularizedLowerGamma: BinaryInvariantSpec()
        case .regularizedUpperGamma: BinaryInvariantSpec(complement: .regularizedLowerGamma)
        case .regularizedLowerGammaInv: BinaryInvariantSpec(inverseOf: .regularizedLowerGamma)
        case .regularizedUpperGammaInv: BinaryInvariantSpec(inverseOf: .regularizedUpperGamma)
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

    private static let hypotInvariant = BinaryInvariantSpec(isCommutative: true) {
        var checks: [(BinaryInput, ExpectedIEEE754Result)] = []
        for scale in [0x1.0p-1000, 0x1.0p-500, 1.0, 0x1.0p500, 0x1.0p1000] {
            checks.append((BinaryInput(a: 3.0 * scale, b: 4.0 * scale), .finite(5.0 * scale, maxULP: 1)))
            checks.append((BinaryInput(a: 5.0 * scale, b: 12.0 * scale), .finite(13.0 * scale, maxULP: 1)))
        }
        return checks
    }

    private static let stepInvariant = BinaryInvariantSpec {
        [-100.0, -1.0, 0.0, 1.0, 1.0e100].flatMap { edge in
            [
                (BinaryInput(a: edge.nextDown, b: edge), .exact(0.0)),
                (BinaryInput(a: edge, b: edge), .exact(1.0)),
                (BinaryInput(a: edge.nextUp, b: edge), .exact(1.0))
            ]
        }
    }

    private static let lbetaInvariant = BinaryInvariantSpec(isCommutative: true) {
        [
            (BinaryInput(a: 1.0, b: 1.0), .positiveZero),
            (BinaryInput(a: 2.0, b: 3.0), .finite(Foundation.log(1.0 / 12.0), maxULP: 4)),
            (BinaryInput(a: 0.5, b: 0.5), .finite(Foundation.log(.pi), maxULP: 4))
        ]
    }
}

extension SIMDTernaryOperation {
    var invariantSpec: TernaryInvariantSpec {
        switch self {
        case .clamp:
            TernaryInvariantSpec(enforcesBoundsAndIdempotence: true)

        case .mix:
            TernaryInvariantSpec {
                [
                    (TernaryInput(x: -10.0, lower: 20.0, upper: 0.0), .exact(-10.0)),
                    (TernaryInput(x: -10.0, lower: 20.0, upper: 1.0), .exact(20.0)),
                    (TernaryInput(x: 1.0, lower: 5.0, upper: 0.5), .exact(3.0)),
                    (TernaryInput(x: 7.5, lower: 7.5, upper: 0.375), .exact(7.5))
                ]
            }

        case .smoothstep:
            TernaryInvariantSpec {
                [
                    (TernaryInput(x: -1.0, lower: 0.0, upper: 1.0), .exact(0.0)),
                    (TernaryInput(x: 0.0, lower: 0.0, upper: 1.0), .exact(0.0)),
                    (TernaryInput(x: 0.5, lower: 0.0, upper: 1.0), .exact(0.5)),
                    (TernaryInput(x: 1.0, lower: 0.0, upper: 1.0), .exact(1.0)),
                    (TernaryInput(x: 2.0, lower: 0.0, upper: 1.0), .exact(1.0)),
                    (TernaryInput(x: 5.0, lower: 2.0, upper: 8.0), .exact(0.5))
                ]
            }

        case .regularizedIncompleteBeta:
            TernaryInvariantSpec(hasSymmetricComplement: true) {
                [
                    (TernaryInput(x: 0.4, lower: 1.0, upper: 1.0), .finite(0.4, maxULP: 4))
                ]
            }

        case .regularizedIncompleteBetaInv:
            TernaryInvariantSpec(
                inverseOf: .regularizedIncompleteBeta,
                hasSymmetricComplement: true,
                hasSymmetricMidpoint: true
            ) {
                [
                    (TernaryInput(x: 0.5, lower: 1.0, upper: 1.0), .finite(0.5, maxULP: 4))
                ]
            }
        }
    }
}
