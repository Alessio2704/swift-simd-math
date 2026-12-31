import SwiftSIMDMath
import _SIMDTesting

// MARK: - Compile-Time Exhaustive Unary Operation Specs (Zero default: Branches)

extension SIMDUnaryOperation {
    public var spec: SIMDUnarySpec {
        switch self {
        case .exp: Self.expSpec
        case .exp2: Self.exp2Spec
        case .exp10: Self.exp10Spec
        case .expm1: Self.expm1Spec
        case .log: Self.logSpec
        case .log2: Self.log2Spec
        case .log10: Self.log10Spec
        case .log1p: Self.log1pSpec
        case .sin: Self.sinSpec
        case .cos: Self.cosSpec
        case .tan: Self.tanSpec
        case .asin: Self.asinSpec
        case .acos: Self.acosSpec
        case .atan: Self.atanSpec
        case .sinpi: Self.sinpiSpec
        case .cospi: Self.cospiSpec
        case .tanpi: Self.tanpiSpec
        case .abs: Self.absSpec
        case .cbrt: Self.cbrtSpec
        case .rsqrt: Self.rsqrtSpec
        case .sign: Self.signSpec
        case .fract: Self.fractSpec
        case .sinh: Self.sinhSpec
        case .cosh: Self.coshSpec
        case .tanh: Self.tanhSpec
        case .asinh: Self.asinhSpec
        case .acosh: Self.acoshSpec
        case .atanh: Self.atanhSpec
        case .erf: Self.erfSpec
        case .erfc: Self.erfcSpec
        case .erfinv: Self.erfinvSpec
        case .erfcinv: Self.erfcinvSpec
        case .tgamma: Self.tgammaSpec
        case .lgamma: Self.lgammaSpec
        }
    }
}

// MARK: - Reusable IEEE-754 Expectations

extension SIMDUnaryOperation {
    private static func makeTrigIEEE754(domain: SIMDScalarDomain = .allFinite) -> UnaryIEEE754Spec {
        UnaryIEEE754Spec(domain: domain) { x in
            if x.isNaN || x.isInfinite { return .nan }
            if x == 0.0 { return x.sign == .minus ? .negativeZero : .positiveZero }
            if x.isSubnormal { return .anySubnormal }
            return .anyFinite
        }
    }

    private static let expIEEE754 = UnaryIEEE754Spec(domain: .allFinite) { x in
        if x.isNaN { return .nan }
        if x == -.infinity { return .positiveZero }
        if x == .infinity { return .positiveInfinity }
        if x == 0.0 || x.isSubnormal { return .exact(1.0) }
        return .anyFinite
    }

    private static let logIEEE754 = UnaryIEEE754Spec(domain: .positive) { x in
        if x.isNaN || x < 0.0 { return .nan }
        if x == 0.0 { return .negativeInfinity }
        if x == .infinity { return .positiveInfinity }
        return .anyFinite
    }

    private static let cosIEEE754 = UnaryIEEE754Spec(domain: .allFinite) { x in
        if x.isNaN || x.isInfinite { return .nan }
        if x == 0.0 || x.isSubnormal { return .exact(1.0) }
        return .anyFinite
    }

    private static let sinhIEEE754 = UnaryIEEE754Spec(domain: .allFinite) { x in
        if x.isNaN { return .nan }
        if x == -.infinity { return .negativeInfinity }
        if x == .infinity { return .positiveInfinity }
        if x == 0.0 { return x.sign == .minus ? .negativeZero : .positiveZero }
        if x.isSubnormal { return .anySubnormal }
        return .anyFinite
    }

    private static let tanhIEEE754 = UnaryIEEE754Spec(domain: .allFinite) { x in
        if x.isNaN { return .nan }
        if x == -.infinity { return .exact(-1.0) }
        if x == .infinity { return .exact(1.0) }
        if x == 0.0 { return x.sign == .minus ? .negativeZero : .positiveZero }
        if x.isSubnormal { return .anySubnormal }
        return .anyFinite
    }
}

// MARK: - Exponential & Logarithmic Specs

extension SIMDUnaryOperation {
    private static let expSpec = SIMDUnarySpec(
        maxULP: 1,
        domain: .allFinite,
        codomain: .nonNegative,
        branchlessCutoffs: [.oneSided(ExpConstants.expMinClamp), .oneSided(ExpConstants.expMaxClamp)],
        regimeContract: .branchless,
        ieee754Spec: expIEEE754,
        invariantSpec: UnaryInvariantSpec(monotonicity: .nonDecreasing)
    )

    private static let exp2Spec = SIMDUnarySpec(
        maxULP: 1,
        domain: .allFinite,
        codomain: .nonNegative,
        branchlessCutoffs: [.oneSided(ExpConstants.exp2MinClamp), .oneSided(ExpConstants.exp2MaxClamp)],
        regimeContract: .branchless,
        ieee754Spec: expIEEE754,
        invariantSpec: UnaryInvariantSpec(monotonicity: .nonDecreasing)
    )

    private static let exp10Spec = SIMDUnarySpec(
        maxULP: 1,
        domain: .allFinite,
        codomain: .nonNegative,
        branchlessCutoffs: [.oneSided(ExpConstants.exp10MinClamp), .oneSided(ExpConstants.exp10MaxClamp)],
        regimeContract: .branchless,
        ieee754Spec: expIEEE754,
        invariantSpec: UnaryInvariantSpec(monotonicity: .nonDecreasing)
    )

    private static let expm1Spec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .atLeast(-1.0),
        branchlessCutoffs: [.oneSided(ExpConstants.expm1MinClamp), .oneSided(ExpConstants.expMaxClamp)],
        regimeContract: .branchless,
        ieee754Spec: UnaryIEEE754Spec(domain: .allFinite) { x in
            if x.isNaN { return .nan }
            if x == -.infinity { return .exact(-1.0) }
            if x == .infinity { return .positiveInfinity }
            if x == 0.0 { return x.sign == .minus ? .negativeZero : .positiveZero }
            if x.isSubnormal { return .anySubnormal }
            return .anyFinite
        },
        invariantSpec: UnaryInvariantSpec(monotonicity: .nonDecreasing)
    )

    private static let logSpec = SIMDUnarySpec(
        maxULP: 1,
        domain: .positive,
        codomain: .unbounded,
        regimeContract: .nonFiniteOrOverflowOnly,
        ieee754Spec: logIEEE754,
        invariantSpec: UnaryInvariantSpec(monotonicity: .nonDecreasing, inverseOf: UnaryInverseSpec(forward: .exp))
    )

    private static let log2Spec = SIMDUnarySpec(
        maxULP: 1,
        domain: .positive,
        codomain: .unbounded,
        regimeContract: .nonFiniteOrOverflowOnly,
        ieee754Spec: logIEEE754,
        invariantSpec: UnaryInvariantSpec(monotonicity: .nonDecreasing, inverseOf: UnaryInverseSpec(forward: .exp2))
    )

    private static let log10Spec = SIMDUnarySpec(
        maxULP: 1,
        domain: .positive,
        codomain: .unbounded,
        regimeContract: .nonFiniteOrOverflowOnly,
        ieee754Spec: logIEEE754,
        invariantSpec: UnaryInvariantSpec(monotonicity: .nonDecreasing, inverseOf: UnaryInverseSpec(forward: .exp10))
    )

    private static let log1pSpec = SIMDUnarySpec(
        maxULP: 1,
        domain: .greaterThanMinusOne,
        codomain: .unbounded,
        branchlessCutoffs: [.oneSided(LogConstants.log1pFastBound)],
        regimeContract: .nonFiniteOrOverflowOnly,
        ieee754Spec: UnaryIEEE754Spec(domain: .greaterThanMinusOne) { x in
            if x.isNaN || x < -1.0 { return .nan }
            if x == -1.0 { return .negativeInfinity }
            if x == .infinity { return .positiveInfinity }
            if x == 0.0 { return x.sign == .minus ? .negativeZero : .positiveZero }
            if x.isSubnormal { return .anySubnormal }
            return .anyFinite
        },
        invariantSpec: UnaryInvariantSpec(monotonicity: .nonDecreasing, inverseOf: UnaryInverseSpec(forward: .expm1))
    )
}

// MARK: - Trigonometric & Inverse Trigonometric Specs

extension SIMDUnaryOperation {
    private static let payneHanekRegime = SIMDRegime.symmetricAbove(
        TrigConstants.payneHanekThreshold,
        name: "payneHanek(|x| >= 2^27)"
    )

    private static let sinSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .closed(-1.0...1.0),
        regimeContract: .finiteRegimes(cold: [payneHanekRegime]),
        ieee754Spec: makeTrigIEEE754(),
        invariantSpec: UnaryInvariantSpec(parity: .odd)
    )

    private static let cosSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .closed(-1.0...1.0),
        regimeContract: .finiteRegimes(cold: [payneHanekRegime]),
        ieee754Spec: cosIEEE754,
        invariantSpec: UnaryInvariantSpec(parity: .even)
    )

    private static let tanSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .unbounded,
        regimeContract: .finiteRegimes(cold: [payneHanekRegime]),
        ieee754Spec: makeTrigIEEE754(),
        invariantSpec: UnaryInvariantSpec(parity: .odd)
    )

    private static let sinpiSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .closed(-1.0...1.0),
        branchlessCutoffs: [.symmetric(PiTrigConstants.quarterPeriod)],
        regimeContract: .branchless,
        ieee754Spec: makeTrigIEEE754(),
        invariantSpec: UnaryInvariantSpec(parity: .odd)
    )

    private static let cospiSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .closed(-1.0...1.0),
        branchlessCutoffs: [.symmetric(PiTrigConstants.quarterPeriod)],
        regimeContract: .branchless,
        ieee754Spec: cosIEEE754,
        invariantSpec: UnaryInvariantSpec(parity: .even)
    )

    private static let tanpiSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .nonHalfIntegerReal,
        codomain: .unbounded,
        branchlessCutoffs: [.symmetric(PiTrigConstants.quarterPeriod)],
        regimeContract: .branchless,
        ieee754Spec: UnaryIEEE754Spec(domain: .nonHalfIntegerReal) { x in
            if x.isNaN || x.isInfinite { return .nan }
            if x == 0.0 { return x.sign == .minus ? .negativeZero : .positiveZero }
            if x.isSubnormal { return .anySubnormal }
            let n = (x - 0.5).rounded(.toNearestOrAwayFromZero)
            if x == n + 0.5 {
                let halfN = n * 0.5
                return halfN == halfN.rounded(.down) ? .positiveInfinity : .negativeInfinity
            }
            return .anyFinite
        },
        invariantSpec: UnaryInvariantSpec(parity: .odd)
    )

    private static let asinSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .unitClosed,
        codomain: .closed((-Double.pi * 0.5)...(Double.pi * 0.5)),
        regimeContract: .branchless,
        ieee754Spec: UnaryIEEE754Spec(domain: .unitClosed) { x in
            if x.isNaN || x.isInfinite || Swift.abs(x) > 1.0 { return .nan }
            if x == 0.0 { return x.sign == .minus ? .negativeZero : .positiveZero }
            if x.isSubnormal { return .anySubnormal }
            return .anyFinite
        },
        invariantSpec: UnaryInvariantSpec(
            monotonicity: .nonDecreasing,
            parity: .odd,
            inverseOf: UnaryInverseSpec(forward: .sin, branchBounds: -Double.pi * 0.5...Double.pi * 0.5)
        )
    )

    private static let acosSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .unitClosed,
        codomain: .closed(0.0...Double.pi),
        regimeContract: .branchless,
        ieee754Spec: UnaryIEEE754Spec(domain: .unitClosed) { x in
            if x.isNaN || x.isInfinite || Swift.abs(x) > 1.0 { return .nan }
            return .anyFinite
        },
        invariantSpec: UnaryInvariantSpec(
            monotonicity: .nonIncreasing,
            inverseOf: UnaryInverseSpec(forward: .cos, branchBounds: 0.0...Double.pi)
        )
    )

    private static let atanSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .closed((-Double.pi * 0.5)...(Double.pi * 0.5)),
        regimeContract: .branchless,
        ieee754Spec: UnaryIEEE754Spec(domain: .allFinite) { x in
            if x.isNaN { return .nan }
            if x == -.infinity { return .finite(-Double.pi * 0.5, maxULP: 1) }
            if x == .infinity { return .finite(Double.pi * 0.5, maxULP: 1) }
            if x == 0.0 { return x.sign == .minus ? .negativeZero : .positiveZero }
            if x.isSubnormal { return .anySubnormal }
            return .anyFinite
        },
        invariantSpec: UnaryInvariantSpec(
            monotonicity: .nonDecreasing,
            parity: .odd,
            inverseOf: UnaryInverseSpec(
                forward: .tan,
                branchBounds: -Double.pi * 0.5...Double.pi * 0.5,
                openPoleBounds: true
            )
        )
    )
}

// MARK: - Algebraic, Hyperbolic & Special Function Specs

extension SIMDUnaryOperation {
    private static let absSpec = SIMDUnarySpec(
        maxULP: 0,
        hardwareComplexity: .hardwareTrivial,
        qualityBaseline: .exactIEEE754,
        domain: .allFinite,
        codomain: .nonNegative,
        regimeContract: .branchless,
        ieee754Spec: UnaryIEEE754Spec(domain: .allFinite, oracle: SIMDExactReferenceOracles.abs),
        invariantSpec: UnaryInvariantSpec(parity: .even)
    )

    private static let cbrtSpec = SIMDUnarySpec(
        maxULP: 1,
        domain: .allFinite,
        codomain: .unbounded,
        regimeContract: .branchless,
        ieee754Spec: UnaryIEEE754Spec(domain: .allFinite) { x in
            if x.isNaN { return .nan }
            if x == -.infinity { return .negativeInfinity }
            if x == .infinity { return .positiveInfinity }
            if x == 0.0 { return x.sign == .minus ? .negativeZero : .positiveZero }
            return .anyFinite
        },
        invariantSpec: UnaryInvariantSpec(monotonicity: .nonDecreasing, parity: .odd)
    )

    private static let rsqrtSpec = SIMDUnarySpec(
        maxULP: 1,
        hardwareComplexity: .hardwareTrivial,
        performanceBaselineFamily: .hardwareIntrinsic,
        domain: .positive,
        codomain: .nonNegative,
        regimeContract: .branchless,
        ieee754Spec: UnaryIEEE754Spec(domain: .positive) { x in
            if x.isNaN || x < 0.0 { return .nan }
            if x == 0.0 { return x.sign == .minus ? .negativeInfinity : .positiveInfinity }
            if x == .infinity { return .positiveZero }
            return .anyFinite
        },
        invariantSpec: UnaryInvariantSpec(monotonicity: .nonIncreasing)
    )

    private static let signSpec = SIMDUnarySpec(
        maxULP: 0,
        hardwareComplexity: .hardwareTrivial,
        qualityBaseline: .exactIEEE754,
        performanceBaselineFamily: .hardwareIntrinsic,
        domain: .allFinite,
        codomain: .discreteSet([-1.0, 0.0, 1.0]),
        regimeContract: .branchless,
        ieee754Spec: UnaryIEEE754Spec(domain: .allFinite, oracle: SIMDExactReferenceOracles.sign),
        invariantSpec: UnaryInvariantSpec(monotonicity: .nonDecreasing, parity: .odd)
    )

    private static let fractSpec = SIMDUnarySpec(
        maxULP: 0,
        hardwareComplexity: .hardwareTrivial,
        qualityBaseline: .exactIEEE754,
        performanceBaselineFamily: .hardwareIntrinsic,
        domain: .allFinite,
        codomain: .halfOpenUpper(low: 0.0, high: 1.0),
        regimeContract: .branchless,
        ieee754Spec: UnaryIEEE754Spec(domain: .allFinite, oracle: SIMDExactReferenceOracles.fract),
        invariantSpec: UnaryInvariantSpec()
    )

    private static let sinhSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .unbounded,
        branchlessCutoffs: [
            .symmetric(HyperbolicConstants.sinhCoshFastBound),
            .symmetric(HyperbolicConstants.sinhCoshOverflowLimit)
        ],
        regimeContract: .nonFiniteOrOverflowOnly,
        ieee754Spec: sinhIEEE754,
        invariantSpec: UnaryInvariantSpec(monotonicity: .nonDecreasing, parity: .odd)
    )

    private static let coshSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .atLeast(1.0),
        branchlessCutoffs: [
            .symmetric(HyperbolicConstants.sinhCoshFastBound),
            .symmetric(HyperbolicConstants.sinhCoshOverflowLimit)
        ],
        regimeContract: .nonFiniteOrOverflowOnly,
        ieee754Spec: UnaryIEEE754Spec(domain: .allFinite) { x in
            if x.isNaN { return .nan }
            if x.isInfinite { return .positiveInfinity }
            if x == 0.0 || x.isSubnormal { return .exact(1.0) }
            return .anyFinite
        },
        invariantSpec: UnaryInvariantSpec(parity: .even)
    )

    private static let tanhSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .closed(-1.0...1.0),
        branchlessCutoffs: [
            .symmetric(HyperbolicConstants.tanhPolyBound),
            .symmetric(HyperbolicConstants.tanhMaxClamp)
        ],
        regimeContract: .branchless,
        ieee754Spec: tanhIEEE754,
        invariantSpec: UnaryInvariantSpec(monotonicity: .nonDecreasing, parity: .odd)
    )

    private static let asinhSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .unbounded,
        branchlessCutoffs: [.symmetric(HyperbolicConstants.asinhPolyBound)],
        regimeContract: .finiteRegimes(cold: [
            .symmetricAbove(HyperbolicConstants.invHypFastBound, name: "asinhAsymptotic(|x| >= 2^28)")
        ]),
        ieee754Spec: sinhIEEE754,
        invariantSpec: UnaryInvariantSpec(
            monotonicity: .nonDecreasing,
            parity: .odd,
            inverseOf: UnaryInverseSpec(forward: .sinh)
        )
    )

    private static let acoshSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .atLeastOne,
        codomain: .nonNegative,
        regimeContract: .finiteRegimes(cold: [
            .above(HyperbolicConstants.invHypFastBound, name: "acoshAsymptotic(x >= 2^28)")
        ]),
        ieee754Spec: UnaryIEEE754Spec(domain: .atLeastOne) { x in
            if x.isNaN || x < 1.0 { return .nan }
            if x == 1.0 { return .positiveZero }
            if x == .infinity { return .positiveInfinity }
            return .anyFinite
        },
        invariantSpec: UnaryInvariantSpec(
            monotonicity: .nonDecreasing,
            inverseOf: UnaryInverseSpec(forward: .cosh, branchBounds: 0.0...Double.greatestFiniteMagnitude)
        )
    )

    private static let atanhSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .unitOpen,
        codomain: .unbounded,
        regimeContract: .nonFiniteOrOverflowOnly,
        ieee754Spec: UnaryIEEE754Spec(domain: .unitOpen) { x in
            if x.isNaN || x.isInfinite || Swift.abs(x) > 1.0 { return .nan }
            if x == -1.0 { return .negativeInfinity }
            if x == 1.0 { return .positiveInfinity }
            if x == 0.0 { return x.sign == .minus ? .negativeZero : .positiveZero }
            if x.isSubnormal { return .anySubnormal }
            return .anyFinite
        },
        invariantSpec: UnaryInvariantSpec(
            monotonicity: .nonDecreasing,
            parity: .odd,
            inverseOf: UnaryInverseSpec(forward: .tanh)
        )
    )

    private static let erfSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .closed(-1.0...1.0),
        branchlessCutoffs: [.symmetric(ErfConstants.erfSaturationLimit)],
        regimeContract: .branchless,
        ieee754Spec: tanhIEEE754,
        invariantSpec: UnaryInvariantSpec(monotonicity: .nonDecreasing, parity: .odd)
    )

    private static let erfcSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .closed(0.0...2.0),
        branchlessCutoffs: [.symmetric(ErfConstants.erfSaturationLimit), .oneSided(ErfConstants.erfcUnderflowLimit)],
        regimeContract: .branchless,
        ieee754Spec: UnaryIEEE754Spec(domain: .allFinite) { x in
            if x.isNaN { return .nan }
            if x == -.infinity { return .exact(2.0) }
            if x == .infinity { return .positiveZero }
            if x == 0.0 || x.isSubnormal { return .exact(1.0) }
            return .anyFinite
        },
        invariantSpec: UnaryInvariantSpec(monotonicity: .nonIncreasing, complement: .erf)
    )

    private static let erfinvSpec = SIMDUnarySpec(
        maxULP: 2,
        qualityBaseline: .boostMPFR,
        performanceBaselineFamily: .boostMath,
        domain: .unitOpen,
        codomain: .unbounded,
        branchlessCutoffs: [.symmetric(ErfInvConstants.tailNearCentralBound)],
        regimeContract: .finiteRegimes(
            cold: [
                .symmetricBetween(
                    ErfInvConstants.centralBound,
                    .one,
                    logApproachHigh: true,
                    name: "erfinvTail(0.5 < |x| < 1)"
                )
            ],
            fast: [
                .between(
                    -ErfInvConstants.centralBound,
                    ErfInvConstants.centralBound,
                    closedLow: true,
                    closedHigh: true,
                    name: "erfinvCentral(|x| <= 0.5)"
                )
            ]
        ),
        ieee754Spec: UnaryIEEE754Spec(domain: .unitOpen) { x in
            if x.isNaN || x.isInfinite || Swift.abs(x) > 1.0 { return .nan }
            if x == -1.0 { return .negativeInfinity }
            if x == 1.0 { return .positiveInfinity }
            if x == 0.0 { return x.sign == .minus ? .negativeZero : .positiveZero }
            if x.isSubnormal { return .anySubnormal }
            return .anyFinite
        },
        invariantSpec: UnaryInvariantSpec(
            monotonicity: .nonDecreasing,
            parity: .odd,
            inverseOf: UnaryInverseSpec(forward: .erf)
        )
    )

    private static let erfcinvSpec = SIMDUnarySpec(
        maxULP: 2,
        qualityBaseline: .boostMPFR,
        performanceBaselineFamily: .boostMath,
        domain: .zeroToTwoOpen,
        codomain: .unbounded,
        regimeContract: .finiteRegimes(
            cold: [
                SIMDRegime(
                    "erfcinvTail(x < 0.5 or x > 1.5)",
                    sample: { rng in
                        let central = ErfInvConstants.centralBound.value
                        let maxDist = central.nextDown
                        if (rng.nextUInt64() & 1) == 0 {
                            return Swift.min(rng.nextExponentDouble(minExp: -1074, maxExp: -2, signed: false), maxDist)
                        }
                        let rightDist = Swift.min(
                            rng.nextExponentDouble(minExp: -52, maxExp: -2, signed: false), maxDist
                        )
                        return Swift.max((2.0 - central).nextUp, Swift.min(2.0 - rightDist, Double(2.0).nextDown))
                    },
                    matches: { x in
                        (x > 0.0 && x < ErfInvConstants.centralBound.value)
                            || (x > 2.0 - ErfInvConstants.centralBound.value && x < 2.0)
                    }
                )
            ],
            fast: [
                SIMDRegime(
                    "erfcinvCentral(0.5 <= x <= 1.5)",
                    sample: { rng in
                        let lo = ErfInvConstants.centralBound.value
                        let hi = 2.0 - lo
                        return lo + rng.nextUnitDouble() * (hi - lo)
                    },
                    matches: { x in
                        x >= ErfInvConstants.centralBound.value && x <= 2.0 - ErfInvConstants.centralBound.value
                    }
                )
            ]
        ),
        ieee754Spec: UnaryIEEE754Spec(domain: .zeroToTwoOpen) { x in
            if x.isNaN || x.isInfinite || x < 0.0 || x > 2.0 { return .nan }
            if x == 0.0 { return .positiveInfinity }
            if x == 1.0 { return .positiveZero }
            if x == 2.0 { return .negativeInfinity }
            return .anyFinite
        },
        invariantSpec: UnaryInvariantSpec(monotonicity: .nonIncreasing, inverseOf: UnaryInverseSpec(forward: .erfc))
    )

    private static let tgammaSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .nonPoleReal,
        codomain: .unbounded,
        branchlessCutoffs: [
            .oneSided(GammaConstants.stirlingThreshold),
            .oneSided(GammaConstants.tgammaOverflowLimit)
        ],
        regimeContract: .finiteRegimes(
            cold: [
                .below(
                    GammaConstants.tgammaFastMin,
                    min: GammaConstants.tgammaNegUnderflowLimit,
                    avoidNegativeIntegers: true,
                    name: "tgammaCold(x < 0.5)"
                ),
                SIMDRegime(
                    "tgammaNegSmall(-8 < x < 0, non-integer)",
                    sample: { rng in
                        let n = Int(rng.nextUInt64() % 7)
                        let frac = 0.15 + rng.nextUnitDouble() * 0.7
                        return -Double(n) - frac
                    },
                    matches: { x in
                        x > -GammaConstants.stirlingThreshold.value && x < 0.0 && x != x.rounded(.down)
                    }
                ),
                SIMDRegime(
                    "tgammaNegSubnormal(-178 < x < -171, non-integer)",
                    sample: { rng in
                        let n = 172 + Int(rng.nextUInt64() % 6)
                        let frac = 0.15 + rng.nextUnitDouble() * 0.7
                        return -Double(n) - frac
                    },
                    matches: { x in
                        x > -178.0 && x < -171.0 && x != x.rounded(.down)
                    }
                )
            ],
            fast: [
                .between(
                    GammaConstants.tgammaFastMin,
                    GammaConstants.tgammaFastBound,
                    closedHigh: true,
                    name: "fastPositive(0.5 <= x <= 171.624)"
                )
            ]
        ),
        ieee754Spec: UnaryIEEE754Spec(domain: .nonPoleReal) { x in
            if x.isNaN || x == -.infinity { return .nan }
            if x == .infinity { return .positiveInfinity }
            if x == 0.0 { return x.sign == .minus ? .negativeInfinity : .positiveInfinity }
            if x < 0.0, x == x.rounded(.down) { return .nan }
            if x.isSubnormal { return x < 0.0 ? .negativeInfinity : .positiveInfinity }
            return .anyFinite
        },
        invariantSpec: UnaryInvariantSpec()
    )

    private static let lgammaSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .nonPoleReal,
        codomain: .unbounded,
        nearZeroNegativeAbsTolerance: SIMDNearZeroNegativeAbsTolerance(
            absThreshold: 0.5, absTolerance: 4.0 * Double.ulpOfOne
        ),
        regimeContract: .finiteRegimes(
            cold: [
                .below(
                    SIMDThreshold.zero,
                    min: -GammaConstants.lgammaOverflowLimit,
                    closedHigh: false,
                    avoidNegativeIntegers: true,
                    name: "lgammaCold(x < 0)"
                )
            ],
            fast: [
                .between(
                    SIMDThreshold.zero, GammaConstants.stirlingThreshold, closedLow: false,
                    name: "fastSmall(0 < x < 8)"
                ),
                .above(
                    GammaConstants.stirlingThreshold,
                    max: GammaConstants.lgammaOverflowLimit,
                    name: "fastStirling(x >= 8)"
                )
            ],
            cancellation: [
                SIMDRegime(
                    "lgammaNegNearInteger(-16 < x < -8, near zero-crossing)",
                    sample: { rng in
                        let invPiFact: [Double] = [7.895e-6, 8.773e-7, 8.773e-8, 7.975e-9, 6.646e-10]
                        let idx = Int(rng.nextUInt64() % 5)
                        let n = 8 + idx
                        let delta = invPiFact[idx] * (0.2 + rng.nextUnitDouble() * 4.0)
                        return -Double(n) - delta
                    },
                    matches: { x in
                        let r = x.rounded(.toNearestOrAwayFromZero)
                        return x < -GammaConstants.stirlingThreshold.value && x > -16.0
                            && x != r && Swift.abs(x - r) < 1.0e-4
                    }
                )
            ]
        ),
        ieee754Spec: UnaryIEEE754Spec(domain: .nonPoleReal) { x in
            if x.isNaN { return .nan }
            if x.isInfinite || x == 0.0 { return .positiveInfinity }
            if x < 0.0, x == x.rounded(.down) { return .positiveInfinity }
            return .anyFinite
        },
        invariantSpec: UnaryInvariantSpec(satisfiesEulerReflection: true)
    )
}
