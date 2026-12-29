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

struct UnaryInvariantSpec: Sendable {
    let monotonicity: MonotonicityInvariant?
    let parity: ParityInvariant?
}

struct BinaryInvariantSpec: Sendable {
    let isCommutative: Bool
    let algebraicChecks: @Sendable () -> [(BinaryInput, ExpectedIEEE754Result)]

    init(
        isCommutative: Bool = false,
        algebraicChecks: @escaping @Sendable () -> [(BinaryInput, ExpectedIEEE754Result)] = { [] }
    ) {
        self.isCommutative = isCommutative
        self.algebraicChecks = algebraicChecks
    }
}

struct TernaryInvariantSpec: Sendable {
    let enforcesBoundsAndIdempotence: Bool
    let algebraicChecks: @Sendable () -> [(TernaryInput, ExpectedIEEE754Result)]

    init(
        enforcesBoundsAndIdempotence: Bool = false,
        algebraicChecks: @escaping @Sendable () -> [(TernaryInput, ExpectedIEEE754Result)] = { [] }
    ) {
        self.enforcesBoundsAndIdempotence = enforcesBoundsAndIdempotence
        self.algebraicChecks = algebraicChecks
    }
}

enum SIMDInvariantSampleFactory {
    static func unarySamples(for spec: SIMDUnarySpec, seed: UInt64, count: Int = 2048) -> [Double] {
        spec.domain.sampleAudit(
            count: count,
            seed: seed,
            focusRange: spec.allCutoffs.derivedFocusRange,
            anchors: spec.criticalAnchors
        )
    }

    static func dualUnarySamples(for spec: SIMDDualUnarySpec, seed: UInt64, count: Int = 2048) -> [Double] {
        spec.domain.sampleAudit(
            count: count,
            seed: seed,
            focusRange: spec.allCutoffs.derivedFocusRange,
            anchors: spec.criticalAnchors
        )
    }

    static func binaryPairs(for spec: SIMDBinarySpec, seed: UInt64, count: Int = 1536) -> [BinaryInput] {
        let xs = spec.domains.0.sampleAudit(
            count: count,
            seed: seed,
            focusRange: spec.allCutoffs.0.derivedFocusRange,
            anchors: spec.criticalAnchors.map(\.0)
        )
        let ys = spec.domains.1.sampleAudit(
            count: count,
            seed: seed &+ 0x9E37_79B9_7F4A_7C15,
            focusRange: spec.allCutoffs.1.derivedFocusRange,
            anchors: spec.criticalAnchors.map(\.1)
        )
        let n = Swift.max(xs.count, ys.count)
        return (0..<n).map { idx in
            BinaryInput(a: xs[idx % xs.count], b: ys[idx % ys.count])
        }
    }

    static func ternaryTriplets(for spec: SIMDTernarySpec, seed: UInt64, count: Int = 1024) -> [TernaryInput] {
        let v0 = spec.domains.0.sampleAudit(
            count: count,
            seed: seed,
            focusRange: spec.allCutoffs.0.derivedFocusRange,
            anchors: spec.criticalAnchors.map(\.0)
        )
        let v1 = spec.domains.1.sampleAudit(
            count: count,
            seed: seed &+ 0x9E37_79B9_7F4A_7C15,
            focusRange: spec.allCutoffs.1.derivedFocusRange,
            anchors: spec.criticalAnchors.map(\.1)
        )
        let v2 = spec.domains.2.sampleAudit(
            count: count,
            seed: seed &+ 0xBF58_476D_1CE4_E5B9,
            focusRange: spec.allCutoffs.2.derivedFocusRange,
            anchors: spec.criticalAnchors.map(\.2)
        )
        let n = Swift.max(v0.count, Swift.max(v1.count, v2.count))
        return (0..<n).map { idx in
            TernaryInput(x: v0[idx % v0.count], lower: v1[idx % v1.count], upper: v2[idx % v2.count])
        }
    }
}

// MARK: - Compile-Time Exhaustive Unary Invariant Specs (Zero default: Branches)

extension SIMDUnaryOperation {
    var invariantSpec: UnaryInvariantSpec {
        switch self {
        case .exp, .exp2, .exp10, .expm1, .log, .log2, .log10, .log1p, .acosh:
            UnaryInvariantSpec(monotonicity: .nonDecreasing, parity: nil)

        case .sin, .tan, .sinpi, .tanpi:
            UnaryInvariantSpec(monotonicity: nil, parity: .odd)

        case .cos, .cospi, .abs, .cosh:
            UnaryInvariantSpec(monotonicity: nil, parity: .even)

        case .asin, .atan, .cbrt, .sign, .sinh, .tanh, .asinh, .atanh, .erf, .erfinv:
            UnaryInvariantSpec(monotonicity: .nonDecreasing, parity: .odd)

        case .acos, .rsqrt, .erfc, .erfcinv:
            UnaryInvariantSpec(monotonicity: .nonIncreasing, parity: nil)

        case .fract, .tgamma, .lgamma:
            UnaryInvariantSpec(monotonicity: nil, parity: nil)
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
        case .regularizedLowerGamma, .regularizedUpperGamma: BinaryInvariantSpec()
        case .regularizedLowerGammaInv, .regularizedUpperGammaInv: BinaryInvariantSpec()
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
            TernaryInvariantSpec {
                [
                    (TernaryInput(x: 0.0, lower: 2.0, upper: 3.0), .positiveZero),
                    (TernaryInput(x: 1.0, lower: 2.0, upper: 3.0), .exact(1.0)),
                    (TernaryInput(x: 0.4, lower: 1.0, upper: 1.0), .finite(0.4, maxULP: 4))
                ]
            }

        case .regularizedIncompleteBetaInv:
            TernaryInvariantSpec {
                [
                    (TernaryInput(x: 0.0, lower: 2.0, upper: 3.0), .positiveZero),
                    (TernaryInput(x: 1.0, lower: 2.0, upper: 3.0), .exact(1.0)),
                    (TernaryInput(x: 0.5, lower: 1.0, upper: 1.0), .finite(0.5, maxULP: 4))
                ]
            }
        }
    }
}
