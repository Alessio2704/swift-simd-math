import Foundation
import SwiftSIMDMath
import _SIMDTesting

// MARK: - Compile-Time Exhaustive Binary Operation Specs (Zero default: Branches)

extension SIMDBinaryOperation {
    public var spec: SIMDBinarySpec {
        switch self {
        case .pow: Self.powSpec
        case .atan2: Self.atan2Spec
        case .hypot: Self.hypotSpec
        case .min: Self.minSpec
        case .max: Self.maxSpec
        case .step: Self.stepSpec
        case .lbeta: Self.lbetaSpec
        case .regularizedLowerGamma: Self.regularizedLowerGammaSpec
        case .regularizedUpperGamma: Self.regularizedUpperGammaSpec
        case .regularizedLowerGammaInv: Self.regularizedLowerGammaInvSpec
        case .regularizedUpperGammaInv: Self.regularizedUpperGammaInvSpec
        }
    }
}

// MARK: - Binary Specs

extension SIMDBinaryOperation {
    private static let powSpec = SIMDBinarySpec(
        maxULP: 2,
        regimeContract: .finiteRegimes(cold: [
            SIMDRegime(
                "powColdBase(x <= 0 or subnormal)",
                sample: { rng in
                    if (rng.nextUInt64() & 1) == 0 {
                        let base = -(0.05 + rng.nextUnitDouble() * 49.0)
                        let k = Int(rng.nextUInt64() % 9) - 4
                        return (base, Double(k == 0 ? 1 : k))
                    }
                    let sub = rng.nextFiniteDouble(exponent: -1023 - Int(rng.nextUInt64() % 50))
                    return (sub, 0.1 + rng.nextUnitDouble() * 0.4)
                },
                matches: { x, _ in x <= 0.0 || x < Double.leastNormalMagnitude }
            ),
            SIMDRegime(
                "powColdScale(|y*log2(x)| >= 1021)",
                cutoffs: [[], [.symmetric(PowConstants.exp2FastBound)]],
                sample: { rng in
                    let base = 0.05 + rng.nextUnitDouble() * 0.4
                    let span = -(PowConstants.exp2UnderflowLimit.value + PowConstants.exp2FastBound.value)
                    let target = PowConstants.exp2FastBound.value + rng.nextUnitDouble() * span
                    return (base, target / (-Foundation.log2(base)))
                },
                matches: { x, y in
                    x > 0.0 && Swift.abs(y * SIMDMath.log2(x)) >= PowConstants.exp2FastBound.value
                }
            )
        ]),
        ieee754Spec: BinaryIEEE754Spec(Self.powExpectation),
        mathProperties: Self.powMathProperties
    )

    private static let atan2Spec = SIMDBinarySpec(
        maxULP: 2,
        branchlessCutoffs: (
            [.symmetric(InverseTrigConstants.atan2ScaleUpBound), .symmetric(InverseTrigConstants.atan2ScaleDownBound)],
            [.symmetric(InverseTrigConstants.atan2ScaleUpBound), .symmetric(InverseTrigConstants.atan2ScaleDownBound)]
        ),
        regimeContract: .nonFiniteOrOverflowOnly,
        ieee754Spec: BinaryIEEE754Spec(Self.atan2Expectation),
        mathProperties: Self.atan2MathProperties
    )

    private static let hypotSpec = SIMDBinarySpec(
        maxULP: 1,
        regimeContract: .finiteRegimes(cold: [
            .maxAbsBelow(RootHypotConstants.hypotMinSafe, name: "hypotColdSmall(max < 2^-450)"),
            .maxAbsAtLeast(RootHypotConstants.hypotMaxSafe, name: "hypotColdLarge(max >= 2^500)")
        ]),
        ieee754Spec: BinaryIEEE754Spec(Self.hypotExpectation),
        mathProperties: Self.hypotMathProperties
    )

    private static let minSpec = SIMDBinarySpec(
        maxULP: 0,
        hardwareComplexity: .hardwareTrivial,
        qualityBaseline: .exactIEEE754,
        performanceBaselineFamily: .hardwareIntrinsic,
        regimeContract: .branchless,
        ieee754Spec: Self.minMaxIEEE754Spec(oracle: SIMDExactReferenceOracles.ieeeMinimum),
        mathProperties: BinaryMathProperties(
            domain: BinaryDomain(.allFinite, .allFinite),
            codomain: .unbounded,
            laws: [.commutativity()]
        )
    )

    private static let maxSpec = SIMDBinarySpec(
        maxULP: 0,
        hardwareComplexity: .hardwareTrivial,
        qualityBaseline: .exactIEEE754,
        performanceBaselineFamily: .hardwareIntrinsic,
        regimeContract: .branchless,
        ieee754Spec: Self.minMaxIEEE754Spec(oracle: SIMDExactReferenceOracles.ieeeMaximum),
        mathProperties: BinaryMathProperties(
            domain: BinaryDomain(.allFinite, .allFinite),
            codomain: .unbounded,
            laws: [.commutativity()]
        )
    )

    private static let stepSpec = SIMDBinarySpec(
        maxULP: 0,
        hardwareComplexity: .hardwareTrivial,
        qualityBaseline: .exactIEEE754,
        performanceBaselineFamily: .hardwareIntrinsic,
        regimeContract: .branchless,
        ieee754Spec: BinaryIEEE754Spec(oracle: SIMDExactReferenceOracles.step),
        mathProperties: Self.stepMathProperties
    )

    private static let lbetaSpec = SIMDBinarySpec(
        maxULP: 4,
        qualityBaseline: .boostMPFR,
        performanceBaselineFamily: .boostMath,
        regimeContract: .finiteRegimes(
            cold: [
                SIMDRegime(
                    "lbetaOneLarge(min < 8, max >= 8, min <= 0.25*max)",
                    cutoffs: [
                        [.oneSided(GammaConstants.stirlingThreshold)],
                        [.oneSided(GammaConstants.stirlingThreshold)]
                    ],
                    sample: { rng in
                        let lo = 0.05 + rng.nextUnitDouble() * (GammaConstants.stirlingThreshold.value - 0.1)
                        let hi =
                            Swift.max(GammaConstants.stirlingThreshold.value, lo * 4.0)
                            + rng.nextUnitDouble() * 500.0
                        return (rng.nextUInt64() & 1) == 0 ? (lo, hi) : (hi, lo)
                    },
                    matches: { a, b in
                        let lo = Swift.min(a, b)
                        let hi = Swift.max(a, b)
                        return a > 0 && b > 0 && lo < GammaConstants.stirlingThreshold.value
                            && hi >= GammaConstants.stirlingThreshold.value && lo <= 0.25 * hi
                    }
                ),
                SIMDRegime(
                    "lbetaBothLarge(min >= 8, not oneLarge)",
                    sample: { rng in
                        let a = GammaConstants.stirlingThreshold.value + rng.nextUnitDouble() * 500.0
                        let b =
                            Swift.max(GammaConstants.stirlingThreshold.value, a * 0.5)
                            + rng.nextUnitDouble() * 200.0
                        return (a, b)
                    },
                    matches: { a, b in
                        let lo = Swift.min(a, b)
                        let hi = Swift.max(a, b)
                        let isOneLarge =
                            lo < GammaConstants.stirlingThreshold.value
                            && hi >= GammaConstants.stirlingThreshold.value && lo <= 0.25 * hi
                        return lo >= GammaConstants.stirlingThreshold.value
                            && hi >= GammaConstants.stirlingThreshold.value && !isOneLarge
                    }
                )
            ],
            fast: [
                SIMDRegime(
                    "lbetaDirect(small arguments)",
                    sample: { rng in
                        let a = 0.05 + rng.nextUnitDouble() * 7.5
                        let b = 0.05 + rng.nextUnitDouble() * 7.5
                        return (a, b)
                    },
                    matches: { a, b in
                        let lo = Swift.min(a, b)
                        let hi = Swift.max(a, b)
                        let isOneLarge =
                            lo < GammaConstants.stirlingThreshold.value
                            && hi >= GammaConstants.stirlingThreshold.value && lo <= 0.25 * hi
                        let isBothLarge =
                            lo >= GammaConstants.stirlingThreshold.value
                            && hi >= GammaConstants.stirlingThreshold.value && !isOneLarge
                        return a > 0 && b > 0 && !isOneLarge && !isBothLarge
                    }
                )
            ],
            cancellation: [
                SIMDRegime(
                    "lbetaNearZero(|lbeta(a, b)| < 0.025)",
                    sample: { rng in
                        if (rng.nextUInt64() & 1) == 0 {
                            let a = 0.5
                            let b = 3.36 + rng.nextUnitDouble() * 0.04
                            return (rng.nextUInt64() & 2) == 0 ? (a, b) : (b, a)
                        }
                        let a = 0.25
                        let b = 171.0 + rng.nextUnitDouble() * 4.0
                        return (rng.nextUInt64() & 2) == 0 ? (a, b) : (b, a)
                    },
                    matches: { a, b in
                        a > 0 && b > 0 && !(a == 1.0 && b == 1.0) && Swift.abs(SIMDMath.lbeta(a, b)) < 0.025
                    }
                )
            ]
        ),
        ieee754Spec: BinaryIEEE754Spec { a, b in
            if a.isNaN || b.isNaN || a <= 0.0 || b <= 0.0 { return .nan }
            if a.isInfinite || b.isInfinite { return .negativeInfinity }
            return .anyFinite
        },
        mathProperties: Self.lbetaMathProperties
    )

    private static let regularizedLowerGammaSpec = Self.makeGammaCDFSpec(isUpper: false)
    private static let regularizedUpperGammaSpec = Self.makeGammaCDFSpec(isUpper: true)
    private static let regularizedLowerGammaInvSpec = Self.makeGammaInvSpec(isUpper: false)
    private static let regularizedUpperGammaInvSpec = Self.makeGammaInvSpec(isUpper: true)

    private static func makeGammaCDFSpec(isUpper: Bool) -> SIMDBinarySpec {
        SIMDBinarySpec(
            maxULP: 128,
            qualityBaseline: .boostMPFR,
            performanceBaselineFamily: .boostMath,
            regimeContract: .finiteRegimes(
                cold: [
                    SIMDRegime(
                        "gammaLargeShape(shape >= 12)",
                        cutoffs: [[], [.oneSided(IncompleteGammaConstants.largeShapeBound)]],
                        sample: { rng in
                            let a =
                                IncompleteGammaConstants.largeShapeBound.value
                                + rng.nextExponentDouble(minExp: 0, maxExp: 20, signed: false)
                            let x = Swift.max(0.01, a * (0.65 + rng.nextUnitDouble() * 0.7))
                            return (x, a)
                        },
                        matches: { x, a in
                            x > 0 && a >= IncompleteGammaConstants.largeShapeBound.value && a.isFinite
                        }
                    )
                ],
                fast: [
                    SIMDRegime(
                        "gammaSmallShape(0 < shape < 12)",
                        sample: { rng in
                            let a =
                                (rng.nextUInt64() & 1) == 0
                                ? rng.nextExponentDouble(minExp: -40, maxExp: -1, signed: false)
                                : (0.5 + rng.nextUnitDouble() * 11.4)
                            let x = Swift.max(1.0e-12, a * (0.1 + rng.nextUnitDouble() * 2.5))
                            return (x, a)
                        },
                        matches: { x, a in
                            x > 0 && a > 0 && a < IncompleteGammaConstants.largeShapeBound.value
                        }
                    )
                ]
            ),
            ieee754Spec: BinaryIEEE754Spec { x, a in
                if x.isNaN || a.isNaN || a <= 0.0 || a.isInfinite { return .nan }
                if x <= 0.0 { return isUpper ? .exact(1.0) : .positiveZero }
                if x.isInfinite { return isUpper ? .positiveZero : .exact(1.0) }
                return .anyFinite
            },
            mathProperties: BinaryMathProperties(
                domain: BinaryDomain(.nonNegative, .positive),
                codomain: .closed(0.0...1.0),
                laws: isUpper ? [.unitComplement(of: .regularizedLowerGamma)] : []
            )
        )
    }

    private static func makeGammaInvSpec(isUpper: Bool) -> SIMDBinarySpec {
        let smallShape = SIMDRegime<(Double, Double)>(
            "gammaInvSmallShape(shape < 0.05, lower tail)",
            sample: { rng in
                let a = 0.005 + rng.nextUnitDouble() * 0.045
                let u = isUpper ? (0.88 + rng.nextUnitDouble() * 0.11) : (0.01 + rng.nextUnitDouble() * 0.11)
                return (u, a)
            },
            matches: { u, a in
                u > 0 && u < 1 && a > 0 && a < 0.05 && (isUpper ? u > 0.8 : u < 0.2)
            }
        )
        let expRegime = SIMDRegime<(Double, Double)>(
            "gammaInvExp(shape == 1)",
            sample: { rng in
                (0.01 + rng.nextUnitDouble() * 0.98, 1.0)
            },
            matches: { u, a in
                u > 0 && u < 1 && a == 1.0
            }
        )
        let generalRegime = SIMDRegime<(Double, Double)>(
            "gammaInvGeneral(shape != 1)",
            sample: { rng in
                let u = 0.01 + rng.nextUnitDouble() * 0.98
                let a =
                    (rng.nextUInt64() & 1) == 0
                    ? (0.2 + rng.nextUnitDouble() * 0.7)
                    : (1.1 + rng.nextUnitDouble() * 200.0)
                return (u, a)
            },
            matches: { u, a in
                u > 0 && u < 1 && a > 0 && a != 1.0 && a.isFinite
                    && !(a < 0.05 && (isUpper ? u > 0.8 : u < 0.2))
            }
        )
        let contract: SIMDRegimeContract<(Double, Double)> = .finiteRegimes(
            cold: [smallShape],
            fast: [expRegime, generalRegime]
        )
        let ieee754 = BinaryIEEE754Spec { u, a in
            if u.isNaN || a.isNaN || u < 0.0 || u > 1.0 || a <= 0.0 || a.isInfinite { return .nan }
            if u == 0.0 { return isUpper ? .positiveInfinity : .positiveZero }
            if u == 1.0 { return isUpper ? .positiveZero : .positiveInfinity }
            return .anyFinite
        }
        return SIMDBinarySpec(
            maxULP: 128,
            qualityBaseline: .boostMPFR,
            performanceBaselineFamily: .boostMath,
            regimeContract: contract,
            ieee754Spec: ieee754,
            mathProperties: BinaryMathProperties(
                domain: BinaryDomain(.probabilityOpen, .positive),
                codomain: .nonNegative,
                laws: [
                    .inverse(
                        of: isUpper ? .regularizedUpperGamma : .regularizedLowerGamma,
                        branch: .lowerBounded(0.0)
                    )
                ]
            )
        )
    }
}

// MARK: - Binary Mathematical Property & Identity Checks

extension SIMDBinaryOperation {
    private static let powMathProperties = BinaryMathProperties(
        domain: BinaryDomain(.powerOperand, .powerOperand),
        codomain: .unbounded,
        laws: [
            .pointwiseIdentities {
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
        ]
    )

    private static let atan2MathProperties = BinaryMathProperties(
        domain: BinaryDomain(.allFinite, .allFinite),
        codomain: .closed((-Double.pi)...Double.pi),
        laws: [
            .pointwiseIdentities {
                var checks: [(BinaryInput, ExpectedIEEE754Result)] = []
                for v in [
                    Double.leastNonzeroMagnitude, 1.0e-100, 0.5, 1.0, 42.0, 1.0e100,
                    Double.greatestFiniteMagnitude
                ] {
                    checks.append((BinaryInput(a: v, b: v), .finite(Double.pi * 0.25, maxULP: 1)))
                    checks.append((BinaryInput(a: -v, b: v), .finite(-Double.pi * 0.25, maxULP: 1)))
                    checks.append((BinaryInput(a: v, b: -v), .finite(3.0 * Double.pi * 0.25, maxULP: 1)))
                    checks.append((BinaryInput(a: -v, b: -v), .finite(-3.0 * Double.pi * 0.25, maxULP: 1)))
                }
                return checks
            }
        ]
    )

    private static let hypotMathProperties = BinaryMathProperties(
        domain: BinaryDomain(.allFinite, .allFinite),
        codomain: .nonNegative,
        laws: [
            .commutativity(),
            .pointwiseIdentities {
                var checks: [(BinaryInput, ExpectedIEEE754Result)] = []
                for scale in [0x1.0p-1000, 0x1.0p-500, 1.0, 0x1.0p500, 0x1.0p1000] {
                    checks.append((BinaryInput(a: 3.0 * scale, b: 4.0 * scale), .finite(5.0 * scale, maxULP: 1)))
                    checks.append((BinaryInput(a: 5.0 * scale, b: 12.0 * scale), .finite(13.0 * scale, maxULP: 1)))
                }
                return checks
            }
        ]
    )

    private static let stepMathProperties = BinaryMathProperties(
        domain: BinaryDomain(.allFinite, .allFinite),
        codomain: .discreteSet([0.0, 1.0]),
        laws: [
            .pointwiseIdentities {
                [-100.0, -1.0, 0.0, 1.0, 1.0e100].flatMap { edge in
                    [
                        (BinaryInput(a: edge.nextDown, b: edge), .exact(0.0)),
                        (BinaryInput(a: edge, b: edge), .exact(1.0)),
                        (BinaryInput(a: edge.nextUp, b: edge), .exact(1.0))
                    ]
                }
            }
        ]
    )

    private static let lbetaMathProperties = BinaryMathProperties(
        domain: BinaryDomain(.positive, .positive),
        codomain: .unbounded,
        laws: [
            .commutativity(),
            .pointwiseIdentities {
                [
                    (BinaryInput(a: 1.0, b: 1.0), .positiveZero),
                    (BinaryInput(a: 2.0, b: 3.0), .finite(Foundation.log(1.0 / 12.0), maxULP: 4)),
                    (BinaryInput(a: 0.5, b: 0.5), .finite(Foundation.log(.pi), maxULP: 4))
                ]
            }
        ]
    )
}

// MARK: - Binary IEEE-754 Special-Value Expectations

extension SIMDBinaryOperation {
    private static func minMaxIEEE754Spec(oracle: @escaping @Sendable (Double, Double) -> Double) -> BinaryIEEE754Spec {
        BinaryIEEE754Spec { a, b in
            let ref = oracle(a, b)
            #if !arch(arm64)
                // LLVM's x86_64 lowering of `llvm.minimum`/`llvm.maximum` can pass through unquieted `sNaN`.
                if ref.isNaN, a.isSignalingNaN || b.isSignalingNaN { return .anyNaN }
            #endif
            return ExpectedIEEE754Result.fromOracle(ref, maxULP: 0)
        }
    }

    private static func isOddInteger(_ v: Double) -> Bool {
        guard v.isFinite else { return false }
        let half = v * 0.5
        return v == v.rounded(.down) && half != half.rounded(.down)
    }

    private static func isInteger(_ v: Double) -> Bool {
        v.isFinite && v == v.rounded(.down)
    }

    private static func powExpectation(_ x: Double, _ y: Double) -> ExpectedIEEE754Result {
        if x.isSignalingNaN || y.isSignalingNaN { return .nan }
        if y == 0.0 || x == 1.0 { return .exact(1.0) }
        if x.isNaN || y.isNaN { return .nan }
        if x == -1.0, y.isInfinite { return .exact(1.0) }
        if let special = Self.powInfinityOrZeroExpectation(x, y) { return special }
        let yIsInt = Self.isInteger(y)
        let yIsOddInt = Self.isOddInteger(y)
        if x < 0.0, !yIsInt { return .nan }
        return Self.powExtremeMagnitudeExpectation(x, y, isNegSign: x < 0.0 && yIsOddInt)
    }

    private static func powInfinityOrZeroExpectation(_ x: Double, _ y: Double) -> ExpectedIEEE754Result? {
        let yIsOddInt = Self.isOddInteger(y)
        if y == .infinity {
            if Swift.abs(x) == 1.0 { return .exact(1.0) }
            return Swift.abs(x) > 1.0 ? .positiveInfinity : .positiveZero
        }
        if y == -.infinity {
            if Swift.abs(x) == 1.0 { return .exact(1.0) }
            return Swift.abs(x) < 1.0 ? .positiveInfinity : .positiveZero
        }
        if x == 0.0 {
            let negSign = x.sign == .minus && yIsOddInt
            if y < 0.0 { return negSign ? .negativeInfinity : .positiveInfinity }
            return negSign ? .negativeZero : .positiveZero
        }
        if x.isInfinite {
            let negSign = x < 0.0 && yIsOddInt
            if y < 0.0 { return negSign ? .negativeZero : .positiveZero }
            return negSign ? .negativeInfinity : .positiveInfinity
        }
        return nil
    }

    private static func powExtremeMagnitudeExpectation(
        _ x: Double,
        _ y: Double,
        isNegSign: Bool
    ) -> ExpectedIEEE754Result {
        let ax = Swift.abs(x)
        let zero: ExpectedIEEE754Result = isNegSign ? .negativeZero : .positiveZero
        let inf: ExpectedIEEE754Result = isNegSign ? .negativeInfinity : .positiveInfinity
        if y >= 1.0e100 {
            if ax == 1.0 { return .exact(1.0) }
            return ax > 1.0 ? inf : zero
        }
        if y <= -1.0e100 {
            if ax == 1.0 { return .exact(1.0) }
            return ax < 1.0 ? inf : zero
        }
        if ax >= 1.0e100 {
            if y > 1.0 { return inf }
            if y < -1.0 { return zero }
        }
        if x.isSubnormal {
            if y > 1.0 { return zero }
            if y <= -1.0 { return inf }
        }
        return .anyFinite
    }

    private static func atan2Expectation(_ y: Double, _ x: Double) -> ExpectedIEEE754Result {
        if y.isNaN || x.isNaN { return .nan }
        if y == 0.0 {
            if x.sign == .minus {
                return y.sign == .minus ? .finite(-Double.pi, maxULP: 1) : .finite(Double.pi, maxULP: 1)
            }
            return y.sign == .minus ? .negativeZero : .positiveZero
        }
        if x == 0.0 {
            return y < 0.0 ? .finite(-Double.pi * 0.5, maxULP: 1) : .finite(Double.pi * 0.5, maxULP: 1)
        }
        if y.isInfinite, x.isInfinite {
            let base = x > 0.0 ? Double.pi * 0.25 : 3.0 * Double.pi * 0.25
            return .finite(y < 0.0 ? -base : base, maxULP: 1)
        }
        if y.isInfinite {
            return y < 0.0 ? .finite(-Double.pi * 0.5, maxULP: 1) : .finite(Double.pi * 0.5, maxULP: 1)
        }
        if x.isInfinite {
            if x > 0.0 { return y < 0.0 ? .negativeZero : .positiveZero }
            return y < 0.0 ? .finite(-Double.pi, maxULP: 1) : .finite(Double.pi, maxULP: 1)
        }
        return .anyFinite
    }

    private static func hypotExpectation(_ a: Double, _ b: Double) -> ExpectedIEEE754Result {
        if a.isSignalingNaN || b.isSignalingNaN { return .nan }
        if a.isInfinite || b.isInfinite { return .positiveInfinity }
        if a.isNaN || b.isNaN { return .nan }
        if a == 0.0, b == 0.0 { return .positiveZero }
        return .anyFinite
    }
}
