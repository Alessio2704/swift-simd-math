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
        domains: (.allFinite, .allFinite, .allFinite),
        codomain: .unbounded,
        coldPathContract: .branchless,
        ieee754Spec: TernaryIEEE754Spec(domains: (.allFinite, .allFinite, .allFinite)) { x, lo, hi in
            let ref = SIMDExactReferenceOracles.clamp(x, min: lo, max: hi)
            #if !arch(arm64)
                // LLVM's x86_64 lowering of `llvm.minimum`/`llvm.maximum` can pass through unquieted `sNaN`.
                if ref.isNaN, x.isSignalingNaN || lo.isSignalingNaN || hi.isSignalingNaN {
                    return .anyNaN
                }
            #endif
            return ExpectedIEEE754Result.fromOracle(ref, maxULP: 0)
        }
    )

    private static let mixSpec = SIMDTernarySpec(
        maxULP: 0,
        hardwareComplexity: .hardwareTrivial,
        qualityBaseline: .exactIEEE754,
        domains: (.allFinite, .allFinite, .probabilityClosed),
        codomain: .unbounded,
        coldPathContract: .branchless,
        ieee754Spec: TernaryIEEE754Spec(
            domains: (.allFinite, .allFinite, .probabilityClosed),
            oracle: SIMDExactReferenceOracles.mix
        )
    )

    private static let smoothstepSpec = SIMDTernarySpec(
        maxULP: 0,
        hardwareComplexity: .hardwareTrivial,
        qualityBaseline: .exactIEEE754,
        domains: (.allFinite, .allFinite, .allFinite),
        codomain: .closed(0.0...1.0),
        coldPathContract: .branchless,
        ieee754Spec: TernaryIEEE754Spec(
            domains: (.allFinite, .allFinite, .allFinite),
            oracle: SIMDExactReferenceOracles.smoothstep
        )
    )

    private static let betaCDFSpec = SIMDTernarySpec(
        maxULP: 192,
        qualityBaseline: .boostMPFR,
        performanceBaselineFamily: .boostMath,
        domains: (.probabilityClosed, .positive, .positive),
        codomain: .closed(0.0...1.0),
        coldPathContract: .finiteRegimes(
            cold: [
                SIMDRegime(
                    "betaLargeAB(min(a, b) >= 100)",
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
                        let mu = a / (a + b)
                        let x = Swift.min(Swift.max(mu + (rng.nextUnitDouble() - 0.5) * 0.1, 1.0e-6), 1.0 - 1.0e-6)
                        return (x, a, b)
                    },
                    matches: { x, a, b in
                        x > 0 && x < 1 && Swift.min(a, b) >= BetaConstants.largeShapeBound.value
                            && a.isFinite && b.isFinite
                    }
                )
            ],
            fast: [
                SIMDRegime(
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
            ]
        ),
        ieee754Spec: TernaryIEEE754Spec(
            domains: (.probabilityClosed, .positive, .positive)
        ) { x, a, b in
            if x.isNaN || a.isNaN || b.isNaN || a <= 0.0 || b <= 0.0 || a.isInfinite || b.isInfinite { return .nan }
            if x <= 0.0 { return .positiveZero }
            if x >= 1.0 { return .exact(1.0) }
            return .anyFinite
        }
    )

    private static let betaInvSpec = SIMDTernarySpec(
        maxULP: 128,
        qualityBaseline: .boostMPFR,
        performanceBaselineFamily: .boostMath,
        domains: (.probabilityOpen, .positive, .positive),
        codomain: .closed(0.0...1.0),
        coldPathContract: .finiteRegimes(
            cold: [
                SIMDRegime(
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
                ),
                SIMDRegime(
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
            ],
            fast: [
                SIMDRegime(
                    "betaInvA1(a == 1)",
                    sample: { rng in
                        (0.02 + rng.nextUnitDouble() * 0.96, 1.0, 0.5 + rng.nextUnitDouble() * 20.0)
                    },
                    matches: { u, a, b in
                        u > 0 && u < 1 && a == 1.0 && b >= 0.05 && b < BetaConstants.largeShapeBound.value
                    }
                ),
                SIMDRegime(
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
                ),
                SIMDRegime(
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
            ]
        ),
        ieee754Spec: TernaryIEEE754Spec(domains: (.probabilityOpen, .positive, .positive)) { u, a, b in
            if u.isNaN || a.isNaN || b.isNaN || u < 0.0 || u > 1.0 || a <= 0.0 || b <= 0.0 || a.isInfinite
                || b.isInfinite
            {
                return .nan
            }
            if u == 0.0 { return .positiveZero }
            if u == 1.0 { return .exact(1.0) }
            return .anyFinite
        }
    )
}
