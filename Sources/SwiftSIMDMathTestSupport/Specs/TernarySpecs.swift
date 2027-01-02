import SwiftSIMDMath
import _SIMDTesting

// MARK: - Compile-Time Exhaustive Ternary Operation Specs (Zero default: Branches)

extension SIMDTernaryOperation {
    public var spec: SIMDTernarySpec {
        switch self {
        case .clamp: Self.clampSpec
        case .mix: Self.mixSpec
        case .smoothstep: Self.smoothstepSpec
        case .regularizedIncompleteBeta: Self.betaCDFSpec
        case .regularizedIncompleteBetaInv: Self.betaInvSpec
        }
    }
}

// MARK: - Ternary Specs

extension SIMDTernaryOperation {
    private static let clampSpec = SIMDTernarySpec(
        maxULP: 0,
        hardwareComplexity: .hardwareTrivial,
        qualityBaseline: .exactIEEE754,
        regimeContract: .branchless,
        ieee754Spec: TernaryIEEE754Spec { x, lo, hi in
            let ref = SIMDExactReferenceOracles.clamp(x, min: lo, max: hi)
            #if !arch(arm64)
                // LLVM's x86_64 lowering of `llvm.minimum`/`llvm.maximum` can pass through unquieted `sNaN`.
                if ref.isNaN, x.isSignalingNaN || lo.isSignalingNaN || hi.isSignalingNaN {
                    return .anyNaN
                }
            #endif
            return ExpectedIEEE754Result.fromOracle(ref, maxULP: 0)
        },
        mathProperties: TernaryMathProperties(
            domain: TernaryDomain(.allFinite, .allFinite, .allFinite),
            codomain: .unbounded,
            laws: [.clampBoundsAndIdempotence()]
        )
    )

    private static let mixSpec = SIMDTernarySpec(
        maxULP: 0,
        hardwareComplexity: .hardwareTrivial,
        qualityBaseline: .exactIEEE754,
        regimeContract: .branchless,
        ieee754Spec: TernaryIEEE754Spec(oracle: SIMDExactReferenceOracles.mix),
        mathProperties: TernaryMathProperties(
            domain: TernaryDomain(.allFinite, .allFinite, .probabilityClosed),
            codomain: .unbounded,
            laws: [
                .pointwiseIdentities {
                    [
                        (TernaryInput(a: -10.0, b: 20.0, c: 0.0), .exact(-10.0)),
                        (TernaryInput(a: -10.0, b: 20.0, c: 1.0), .exact(20.0)),
                        (TernaryInput(a: 1.0, b: 5.0, c: 0.5), .exact(3.0)),
                        (TernaryInput(a: 7.5, b: 7.5, c: 0.375), .exact(7.5))
                    ]
                }
            ]
        )
    )

    private static let smoothstepSpec = SIMDTernarySpec(
        maxULP: 0,
        hardwareComplexity: .hardwareTrivial,
        qualityBaseline: .exactIEEE754,
        regimeContract: .branchless,
        ieee754Spec: TernaryIEEE754Spec(oracle: SIMDExactReferenceOracles.smoothstep),
        mathProperties: TernaryMathProperties(
            domain: TernaryDomain(.allFinite, .allFinite, .allFinite),
            codomain: .closed(0.0...1.0),
            laws: [
                .pointwiseIdentities {
                    [
                        (TernaryInput(a: -1.0, b: 0.0, c: 1.0), .exact(0.0)),
                        (TernaryInput(a: 0.0, b: 0.0, c: 1.0), .exact(0.0)),
                        (TernaryInput(a: 0.5, b: 0.0, c: 1.0), .exact(0.5)),
                        (TernaryInput(a: 1.0, b: 0.0, c: 1.0), .exact(1.0)),
                        (TernaryInput(a: 2.0, b: 0.0, c: 1.0), .exact(1.0)),
                        (TernaryInput(a: 5.0, b: 2.0, c: 8.0), .exact(0.5))
                    ]
                }
            ]
        )
    )

    private static let betaCDFSpec: SIMDTernarySpec = Self.makeBetaCDFSpec()

    private static func isBetaAsymptoticLarge(x: Double, a: Double, b: Double) -> Bool {
        guard x > 0.0, x < 1.0, a.isFinite, b.isFinite else { return false }
        let sMin = Swift.min(a, b)
        guard sMin >= BetaConstants.asymShapeBound.value else { return false }
        let p0 = a / (a + b)
        let minP = Swift.min(p0, 1.0 - p0)
        let dx = Swift.abs(x - p0)
        return dx <= 0.25 * minP && sMin * dx * dx <= 9.0 * minP * minP * (1.0 - minP)
    }

    private static func makeBetaCDFSpec() -> SIMDTernarySpec {
        let asymptoticLarge = SIMDRegime<(Double, Double, Double)>(
            "betaAsymptoticLarge(min(a, b) >= 10000, near mean)",
            cutoffs: [
                [],
                [.oneSided(BetaConstants.asymShapeBound)],
                [.oneSided(BetaConstants.asymShapeBound)]
            ],
            sample: { rng in
                let a =
                    BetaConstants.asymShapeBound.value
                    + rng.nextExponentDouble(minExp: 0, maxExp: 20, signed: false)
                let b =
                    BetaConstants.asymShapeBound.value
                    + rng.nextExponentDouble(minExp: 0, maxExp: 20, signed: false)
                let sMin = Swift.min(a, b)
                let mu = a / (a + b)
                let minP = Swift.min(mu, 1.0 - mu)
                let maxDx = Swift.min(0.25 * minP, (9.0 * minP * minP * (1.0 - minP) / sMin).squareRoot())
                let x = Swift.min(Swift.max(mu + (rng.nextUnitDouble() - 0.5) * maxDx, 1.0e-12), 1.0 - 1.0e-12)
                return (x, a, b)
            },
            matches: { Self.isBetaAsymptoticLarge(x: $0, a: $1, b: $2) }
        )
        let largeAB = SIMDRegime<(Double, Double, Double)>(
            "betaLargeAB(min(a, b) >= 100)",
            cutoffs: [
                [],
                [.oneSided(BetaConstants.largeShapeBound)],
                [.oneSided(BetaConstants.largeShapeBound)]
            ],
            sample: { rng in
                if (rng.nextUInt64() & 1) == 0 {
                    let a = BetaConstants.largeShapeBound.value + rng.nextUnitDouble() * 100.0
                    let b = 1000.0 + rng.nextUnitDouble() * 3000.0
                    let mu = a / (a + b)
                    let x = (0.5 + rng.nextUnitDouble() * 0.15) * mu
                    return (x, a, b)
                }
                let a =
                    BetaConstants.largeShapeBound.value
                    + rng.nextExponentDouble(minExp: 0, maxExp: 12, signed: false)
                let b =
                    BetaConstants.largeShapeBound.value
                    + rng.nextExponentDouble(minExp: 0, maxExp: 12, signed: false)
                let mu = a / (a + b)
                let x = Swift.min(Swift.max(mu + (rng.nextUnitDouble() - 0.5) * 0.1, 1.0e-6), 1.0 - 1.0e-6)
                return (x, a, b)
            },
            matches: { x, a, b in
                x > 0 && x < 1 && Swift.min(a, b) >= BetaConstants.largeShapeBound.value
                    && a.isFinite && b.isFinite && !Self.isBetaAsymptoticLarge(x: x, a: a, b: b)
            }
        )
        let general = SIMDRegime<(Double, Double, Double)>(
            "betaGeneral(min(a, b) < 100)",
            sample: { rng in
                let a = 0.25 + rng.nextUnitDouble() * 15.0
                let b = 0.25 + rng.nextUnitDouble() * 15.0
                let x = 0.05 + rng.nextUnitDouble() * 0.9
                return (x, a, b)
            },
            matches: { x, a, b in
                x > 0 && x < 1 && a > 0 && b > 0
                    && Swift.min(a, b) < BetaConstants.largeShapeBound.value
            }
        )
        return SIMDTernarySpec(
            maxULP: 192,
            qualityBaseline: .boostMPFR,
            performanceBaselineFamily: .boostMath,
            regimeContract: .finiteRegimes(cold: [asymptoticLarge, largeAB], fast: [general]),
            ieee754Spec: TernaryIEEE754Spec { x, a, b in
                if x.isNaN || a.isNaN || b.isNaN || a <= 0.0 || b <= 0.0 || a.isInfinite || b.isInfinite {
                    return .nan
                }
                if x <= 0.0 { return .positiveZero }
                if x >= 1.0 { return .exact(1.0) }
                return .anyFinite
            },
            mathProperties: TernaryMathProperties(
                domain: TernaryDomain(.probabilityClosed, .positive, .positive),
                codomain: .closed(0.0...1.0),
                laws: [
                    .pointwiseIdentities {
                        [
                            (TernaryInput(a: 0.4, b: 1.0, c: 1.0), .finite(0.4, maxULP: 4))
                        ]
                    },
                    .betaReflection()
                ]
            )
        )
    }

    private static let betaInvSpec: SIMDTernarySpec = Self.makeBetaInvSpec()

    private static func makeBetaInvSpec() -> SIMDTernarySpec {
        let tinyShape = SIMDRegime<(Double, Double, Double)>(
            "betaInvTinyShape(min(a, b) < 0.05)",
            sample: { rng in
                let u = 0.05 + rng.nextUnitDouble() * 0.9
                if (rng.nextUInt64() & 1) == 0 {
                    let a = 1.0e-4 + rng.nextUnitDouble() * 0.039
                    let b = 1.0e-4 + rng.nextUnitDouble() * 0.039
                    return (u, a, b)
                }
                let lo = 1.0e-4 + rng.nextUnitDouble() * 0.039
                let hi = 0.5 + rng.nextUnitDouble() * 9.5
                return (rng.nextUInt64() & 2) == 0 ? (u, lo, hi) : (u, hi, lo)
            },
            matches: { u, a, b in
                u > 0 && u < 1 && a > 0 && b > 0 && a.isFinite && b.isFinite && Swift.min(a, b) < 0.05
            }
        )
        let largeAB = SIMDRegime<(Double, Double, Double)>(
            "betaInvLargeAB(min(a, b) >= 100)",
            cutoffs: [
                [],
                [.oneSided(BetaConstants.largeShapeBound)],
                [.oneSided(BetaConstants.largeShapeBound)]
            ],
            sample: { rng in
                let a =
                    BetaConstants.largeShapeBound.value
                    + rng.nextExponentDouble(minExp: 0, maxExp: 20, signed: false)
                let b =
                    BetaConstants.largeShapeBound.value
                    + rng.nextExponentDouble(minExp: 0, maxExp: 20, signed: false)
                let u = 0.02 + rng.nextUnitDouble() * 0.96
                return (u, a, b)
            },
            matches: { u, a, b in
                u > 0 && u < 1 && Swift.min(a, b) >= BetaConstants.largeShapeBound.value
                    && a.isFinite && b.isFinite
            }
        )
        let a1 = SIMDRegime<(Double, Double, Double)>(
            "betaInvA1(a == 1)",
            sample: { rng in
                (0.02 + rng.nextUnitDouble() * 0.96, 1.0, 0.5 + rng.nextUnitDouble() * 20.0)
            },
            matches: { u, a, b in
                u > 0 && u < 1 && a == 1.0 && b >= 0.05 && b < BetaConstants.largeShapeBound.value
            }
        )
        let b1 = SIMDRegime<(Double, Double, Double)>(
            "betaInvB1(b == 1)",
            sample: { rng in
                let a =
                    (rng.nextUInt64() & 1) == 0
                    ? (0.2 + rng.nextUnitDouble() * 0.7)
                    : (1.1 + rng.nextUnitDouble() * 20.0)
                return (0.02 + rng.nextUnitDouble() * 0.96, a, 1.0)
            },
            matches: { u, a, b in
                u > 0 && u < 1 && a >= 0.05 && a != 1.0 && a < BetaConstants.largeShapeBound.value && b == 1.0
            }
        )
        let general = SIMDRegime<(Double, Double, Double)>(
            "betaInvGeneral(a != 1, b != 1)",
            sample: { rng in
                let u = 0.02 + rng.nextUnitDouble() * 0.96
                let a = 1.5 + rng.nextUnitDouble() * 20.0
                let b = 1.5 + rng.nextUnitDouble() * 20.0
                return (u, a, b)
            },
            matches: { u, a, b in
                u > 0 && u < 1 && a != 1.0 && b != 1.0
                    && Swift.min(a, b) >= 0.05
                    && Swift.min(a, b) < BetaConstants.largeShapeBound.value
                    && a.isFinite && b.isFinite
            }
        )
        let contract: SIMDRegimeContract<(Double, Double, Double)> = .finiteRegimes(
            cold: [tinyShape, largeAB],
            fast: [a1, b1, general]
        )
        let ieee754 = TernaryIEEE754Spec { u, a, b in
            if u.isNaN || a.isNaN || b.isNaN || u < 0.0 || u > 1.0 || a <= 0.0 || b <= 0.0 || a.isInfinite
                || b.isInfinite
            {
                return .nan
            }
            if u == 0.0 { return .positiveZero }
            if u == 1.0 { return .exact(1.0) }
            return .anyFinite
        }
        return SIMDTernarySpec(
            maxULP: 128,
            qualityBaseline: .boostMPFR,
            performanceBaselineFamily: .boostMath,
            regimeContract: contract,
            ieee754Spec: ieee754,
            mathProperties: Self.betaInvMathProperties
        )
    }

    private static let betaInvMathProperties = TernaryMathProperties(
        domain: TernaryDomain(.probabilityOpen, .positive, .positive),
        codomain: .closed(0.0...1.0),
        laws: [
            .inverse(of: .regularizedIncompleteBeta, branch: .clamped(0.0...1.0)),
            .pointwiseIdentities {
                [
                    (TernaryInput(a: 0.5, b: 1.0, c: 1.0), .finite(0.5, maxULP: 4))
                ]
            },
            .betaReflection(),
            .betaSymmetricMidpoint()
        ]
    )
}
