import CMPFRBridge
import Foundation
package import SwiftSIMDMathTestSupport

package struct MPFRUnaryAuditProfile: Sendable {
    package let maxULP: UInt64
    package let nearZeroNegativeAbsTolerance: SIMDNearZeroNegativeAbsTolerance?
    package let referenceEvaluator: @Sendable (Double) -> Double
    package let sampleGenerator: @Sendable (_ count: Int) -> [Double]
    package let goldenAnchors: [Double]

    package init(
        maxULP: UInt64,
        nearZeroNegativeAbsTolerance: SIMDNearZeroNegativeAbsTolerance? = nil,
        referenceEvaluator: @escaping @Sendable (Double) -> Double,
        sampleGenerator: @escaping @Sendable (_ count: Int) -> [Double],
        goldenAnchors: [Double]
    ) {
        self.maxULP = maxULP
        self.nearZeroNegativeAbsTolerance = nearZeroNegativeAbsTolerance
        self.referenceEvaluator = referenceEvaluator
        self.sampleGenerator = sampleGenerator
        self.goldenAnchors = goldenAnchors
    }
}

package struct MPFRBinaryAuditProfile: Sendable {
    package let maxULP: UInt64
    package let referenceEvaluator: @Sendable (Double, Double) -> Double
    package let sampleGenerator: @Sendable (_ count: Int) -> [(Double, Double)]
    package let goldenAnchors: [(Double, Double)]

    package init(
        maxULP: UInt64,
        referenceEvaluator: @escaping @Sendable (Double, Double) -> Double,
        sampleGenerator: @escaping @Sendable (_ count: Int) -> [(Double, Double)],
        goldenAnchors: [(Double, Double)]
    ) {
        self.maxULP = maxULP
        self.referenceEvaluator = referenceEvaluator
        self.sampleGenerator = sampleGenerator
        self.goldenAnchors = goldenAnchors
    }
}

package struct MPFRTernaryAuditProfile: Sendable {
    package let maxULP: UInt64
    package let referenceEvaluator: @Sendable (Double, Double, Double) -> Double
    package let sampleGenerator: @Sendable (_ count: Int) -> [(Double, Double, Double)]
    package let goldenAnchors: [(Double, Double, Double)]

    package init(
        maxULP: UInt64,
        referenceEvaluator: @escaping @Sendable (Double, Double, Double) -> Double,
        sampleGenerator: @escaping @Sendable (_ count: Int) -> [(Double, Double, Double)],
        goldenAnchors: [(Double, Double, Double)]
    ) {
        self.maxULP = maxULP
        self.referenceEvaluator = referenceEvaluator
        self.sampleGenerator = sampleGenerator
        self.goldenAnchors = goldenAnchors
    }
}

package struct MPFRDualUnaryAuditProfile: Sendable {
    package let maxULP: UInt64
    package let referenceEvaluator: @Sendable (Double) -> (first: Double, second: Double)
    package let sampleGenerator: @Sendable (_ count: Int) -> [Double]
    package let goldenAnchors: [Double]

    package init(
        maxULP: UInt64,
        referenceEvaluator: @escaping @Sendable (Double) -> (first: Double, second: Double),
        sampleGenerator: @escaping @Sendable (_ count: Int) -> [Double],
        goldenAnchors: [Double]
    ) {
        self.maxULP = maxULP
        self.referenceEvaluator = referenceEvaluator
        self.sampleGenerator = sampleGenerator
        self.goldenAnchors = goldenAnchors
    }
}

extension SIMDUnaryOperation {
    /// Exhaustive MPFR certification profile for every unary operation (zero `default:` branches).
    /// Adding a new case to `SIMDUnaryOperation` causes a hard compile error here until certified.
    package var mpfrAuditProfile: MPFRUnaryAuditProfile {
        switch self {
        case .exp: Self.expProfile
        case .exp2: Self.exp2Profile
        case .exp10: Self.exp10Profile
        case .expm1: Self.expm1Profile
        case .log: Self.logProfile
        case .log2: Self.log2Profile
        case .log10: Self.log10Profile
        case .log1p: Self.log1pProfile
        case .sin: Self.sinProfile
        case .cos: Self.cosProfile
        case .tan: Self.tanProfile
        case .asin: Self.asinProfile
        case .acos: Self.acosProfile
        case .atan: Self.atanProfile
        case .sinpi: Self.sinpiProfile
        case .cospi: Self.cospiProfile
        case .tanpi: Self.tanpiProfile
        case .abs: Self.absProfile
        case .cbrt: Self.cbrtProfile
        case .sign: Self.signProfile
        case .fract: Self.fractProfile
        case .sinh: Self.sinhProfile
        case .cosh: Self.coshProfile
        case .tanh: Self.tanhProfile
        case .asinh: Self.asinhProfile
        case .acosh: Self.acoshProfile
        case .atanh: Self.atanhProfile
        case .erf: Self.erfProfile
        case .erfc: Self.erfcProfile
        case .tgamma: Self.tgammaProfile
        case .lgamma: Self.lgammaProfile
        }
    }

    private static let expProfile = MPFRUnaryAuditProfile(
        maxULP: Self.exp.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_exp($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.uniformInterval(
                seed: 0xE001, count: count, low: -750.0, high: 715.0,
                anchors: Self.exp.spec.criticalAnchors
            )
                + MPFRDomainSamplers.stratifiedExponents(
                    seed: 0xE002, count: count / 4, minExp: -1074, maxExp: 1023, signed: true, anchors: []
                )
        },
        goldenAnchors: Self.exp.spec.criticalAnchors
    )

    private static let exp2Profile = MPFRUnaryAuditProfile(
        maxULP: Self.exp2.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_exp2($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.uniformInterval(
                seed: 0xE003, count: count, low: -1080.0, high: 1030.0,
                anchors: Self.exp2.spec.criticalAnchors
            )
                + MPFRDomainSamplers.stratifiedExponents(
                    seed: 0xE103, count: Swift.max(1, count / 8), minExp: -1074, maxExp: 1023, signed: true, anchors: []
                )
        },
        goldenAnchors: Self.exp2.spec.criticalAnchors
    )

    private static let exp10Profile = MPFRUnaryAuditProfile(
        maxULP: Self.exp10.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_exp10($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.uniformInterval(
                seed: 0xE004, count: count, low: -326.0, high: 312.0,
                anchors: Self.exp10.spec.criticalAnchors
            )
                + MPFRDomainSamplers.stratifiedExponents(
                    seed: 0xE104, count: Swift.max(1, count / 8), minExp: -1074, maxExp: 1023, signed: true, anchors: []
                )
        },
        goldenAnchors: Self.exp10.spec.criticalAnchors
    )

    private static let expm1Profile = MPFRUnaryAuditProfile(
        maxULP: Self.expm1.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_expm1($0) },
        sampleGenerator: { count in
            let half = (count + 1) / 2
            return MPFRDomainSamplers.uniformInterval(
                seed: 0xE005, count: half, low: -45.0, high: 712.0,
                anchors: Self.expm1.spec.criticalAnchors
            )
                + MPFRDomainSamplers.stratifiedExponents(
                    seed: 0xE006, count: half, minExp: -1074, maxExp: 1023, signed: true, anchors: [0.0]
                )
        },
        goldenAnchors: Self.expm1.spec.criticalAnchors
    )

    private static let logProfile = MPFRUnaryAuditProfile(
        maxULP: Self.log.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_log($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE007, count: count, minExp: -1074, maxExp: 1023, signed: false,
                anchors: Self.log.spec.criticalAnchors
            )
        },
        goldenAnchors: Self.log.spec.criticalAnchors
    )

    private static let log2Profile = MPFRUnaryAuditProfile(
        maxULP: Self.log2.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_log2($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE008, count: count, minExp: -1074, maxExp: 1023, signed: false,
                anchors: Self.log2.spec.criticalAnchors
            )
        },
        goldenAnchors: Self.log2.spec.criticalAnchors
    )

    private static let log10Profile = MPFRUnaryAuditProfile(
        maxULP: Self.log10.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_log10($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE009, count: count, minExp: -1074, maxExp: 1023, signed: false,
                anchors: Self.log10.spec.criticalAnchors
            )
        },
        goldenAnchors: Self.log10.spec.criticalAnchors
    )

    private static let log1pProfile = MPFRUnaryAuditProfile(
        maxULP: Self.log1p.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_log1p($0) },
        sampleGenerator: { count in
            let half = (count + 1) / 2
            var negRng = DeterministicSplitMix64(seed: 0xE10A)
            let negExps = (-1074...(-1)).map { -negRng.nextFiniteDouble(exponent: $0) }
            return negExps
                + MPFRDomainSamplers.stratifiedExponents(
                    seed: 0xE00A, count: half, minExp: -1074, maxExp: 1023, signed: false,
                    anchors: Self.log1p.spec.criticalAnchors.filter { $0 > 0.0 }
                )
                + MPFRDomainSamplers.uniformInterval(
                    seed: 0xE00B, count: half, low: -0.9999999999999999, high: 1.0,
                    anchors: Self.log1p.spec.criticalAnchors.filter { $0 > -1.0 && $0 <= 1.0 }
                )
        },
        goldenAnchors: Self.log1p.spec.criticalAnchors
    )

    private static let sinProfile = MPFRUnaryAuditProfile(
        maxULP: Self.sin.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_sin($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE00C, count: count, minExp: -1074, maxExp: 1023, signed: true,
                anchors: Self.sin.spec.criticalAnchors
            )
        },
        goldenAnchors: Self.sin.spec.criticalAnchors
    )

    private static let cosProfile = MPFRUnaryAuditProfile(
        maxULP: Self.cos.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_cos($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE00D, count: count, minExp: -1074, maxExp: 1023, signed: true,
                anchors: Self.cos.spec.criticalAnchors
            )
        },
        goldenAnchors: Self.cos.spec.criticalAnchors
    )

    private static let tanProfile = MPFRUnaryAuditProfile(
        maxULP: Self.tan.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_tan($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE00E, count: count, minExp: -1074, maxExp: 1023, signed: true,
                anchors: Self.tan.spec.criticalAnchors
            )
        },
        goldenAnchors: Self.tan.spec.criticalAnchors
    )

    private static let asinProfile = MPFRUnaryAuditProfile(
        maxULP: Self.asin.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_asin($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.unitIntervalAndEdges(
                seed: 0xE00F, count: count, includeEndpoints: true, anchors: Self.asin.spec.criticalAnchors
            )
        },
        goldenAnchors: Self.asin.spec.criticalAnchors
    )

    private static let acosProfile = MPFRUnaryAuditProfile(
        maxULP: Self.acos.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_acos($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.unitIntervalAndEdges(
                seed: 0xE010, count: count, includeEndpoints: true, anchors: Self.acos.spec.criticalAnchors
            )
        },
        goldenAnchors: Self.acos.spec.criticalAnchors
    )

    private static let atanProfile = MPFRUnaryAuditProfile(
        maxULP: Self.atan.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_atan($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE011, count: count, minExp: -1074, maxExp: 1023, signed: true,
                anchors: Self.atan.spec.criticalAnchors
            )
        },
        goldenAnchors: Self.atan.spec.criticalAnchors
    )

    private static let sinpiProfile = MPFRUnaryAuditProfile(
        maxULP: Self.sinpi.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_sinpi($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE012, count: count, minExp: -1074, maxExp: 1023, signed: true,
                anchors: Self.sinpi.spec.criticalAnchors
            )
        },
        goldenAnchors: Self.sinpi.spec.criticalAnchors
    )

    private static let cospiProfile = MPFRUnaryAuditProfile(
        maxULP: Self.cospi.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_cospi($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE013, count: count, minExp: -1074, maxExp: 1023, signed: true,
                anchors: Self.cospi.spec.criticalAnchors
            )
        },
        goldenAnchors: Self.cospi.spec.criticalAnchors
    )

    private static let tanpiProfile = MPFRUnaryAuditProfile(
        maxULP: Self.tanpi.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_tanpi($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE014, count: count, minExp: -1074, maxExp: 1023, signed: true,
                anchors: Self.tanpi.spec.criticalAnchors
            )
        },
        goldenAnchors: Self.tanpi.spec.criticalAnchors
    )

    private static let absProfile = MPFRUnaryAuditProfile(
        maxULP: Self.abs.spec.maxULP,
        referenceEvaluator: { Swift.abs($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE015, count: count, minExp: -1074, maxExp: 1023, signed: true,
                anchors: Self.abs.spec.criticalAnchors
            )
        },
        goldenAnchors: Self.abs.spec.criticalAnchors
    )

    private static let cbrtProfile = MPFRUnaryAuditProfile(
        maxULP: Self.cbrt.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_cbrt($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE016, count: count, minExp: -1074, maxExp: 1023, signed: true,
                anchors: Self.cbrt.spec.criticalAnchors
            )
        },
        goldenAnchors: Self.cbrt.spec.criticalAnchors
    )

    private static let signProfile = MPFRUnaryAuditProfile(
        maxULP: Self.sign.spec.maxULP,
        referenceEvaluator: { SIMDExactReferenceOracles.sign($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE017, count: count, minExp: -1074, maxExp: 1023, signed: true,
                anchors: Self.sign.spec.criticalAnchors
            )
        },
        goldenAnchors: Self.sign.spec.criticalAnchors
    )

    private static let fractProfile = MPFRUnaryAuditProfile(
        maxULP: Self.fract.spec.maxULP,
        referenceEvaluator: { SIMDExactReferenceOracles.fract($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE018, count: count, minExp: -1074, maxExp: 1023, signed: true,
                anchors: Self.fract.spec.criticalAnchors
            )
        },
        goldenAnchors: Self.fract.spec.criticalAnchors
    )

    private static let sinhProfile = MPFRUnaryAuditProfile(
        maxULP: Self.sinh.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_sinh($0) },
        sampleGenerator: { count in
            let third = Swift.max(64, (count + 2) / 3)
            return MPFRDomainSamplers.uniformInterval(
                seed: 0xE019, count: third, low: -712.0, high: 712.0,
                anchors: Self.sinh.spec.criticalAnchors
            )
                + MPFRDomainSamplers.uniformInterval(
                    seed: 0xE119, count: third, low: -20.0, high: 20.0,
                    anchors: Self.sinh.spec.criticalAnchors.filter { Swift.abs($0) <= 20.0 }
                )
                + MPFRDomainSamplers.stratifiedExponents(
                    seed: 0xE01A, count: third, minExp: -1074, maxExp: 1023, signed: true, anchors: [0.0]
                )
        },
        goldenAnchors: Self.sinh.spec.criticalAnchors
    )

    private static let coshProfile = MPFRUnaryAuditProfile(
        maxULP: Self.cosh.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_cosh($0) },
        sampleGenerator: { count in
            let half = Swift.max(64, (count + 1) / 2)
            return MPFRDomainSamplers.uniformInterval(
                seed: 0xE01B, count: half, low: -712.0, high: 712.0,
                anchors: Self.cosh.spec.criticalAnchors
            )
                + MPFRDomainSamplers.uniformInterval(
                    seed: 0xE11B, count: half, low: -20.0, high: 20.0,
                    anchors: Self.cosh.spec.criticalAnchors.filter { Swift.abs($0) <= 20.0 }
                )
                + MPFRDomainSamplers.stratifiedExponents(
                    seed: 0xE21B, count: Swift.max(1, count / 8), minExp: -1074, maxExp: 1023, signed: true, anchors: []
                )
        },
        goldenAnchors: Self.cosh.spec.criticalAnchors
    )

    private static let tanhProfile = MPFRUnaryAuditProfile(
        maxULP: Self.tanh.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_tanh($0) },
        sampleGenerator: { count in
            let half = (count + 1) / 2
            return MPFRDomainSamplers.uniformInterval(
                seed: 0xE01C, count: half, low: -25.0, high: 25.0,
                anchors: Self.tanh.spec.criticalAnchors.filter { Swift.abs($0) <= 25.0 }
            )
                + MPFRDomainSamplers.stratifiedExponents(
                    seed: 0xE01D, count: half, minExp: -1074, maxExp: 1023, signed: true, anchors: [352.0]
                )
        },
        goldenAnchors: Self.tanh.spec.criticalAnchors
    )

    private static let asinhProfile = MPFRUnaryAuditProfile(
        maxULP: Self.asinh.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_asinh($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE01E, count: count, minExp: -1074, maxExp: 1023, signed: true,
                anchors: Self.asinh.spec.criticalAnchors
            )
        },
        goldenAnchors: Self.asinh.spec.criticalAnchors
    )

    private static let acoshProfile = MPFRUnaryAuditProfile(
        maxULP: Self.acosh.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_acosh($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.atLeastOneAndEdge(seed: 0xE01F, count: count, anchors: Self.acosh.spec.criticalAnchors)
        },
        goldenAnchors: Self.acosh.spec.criticalAnchors
    )

    private static let atanhProfile = MPFRUnaryAuditProfile(
        maxULP: Self.atanh.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_atanh($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.unitIntervalAndEdges(
                seed: 0xE020, count: count, includeEndpoints: false,
                anchors: Self.atanh.spec.criticalAnchors
            )
        },
        goldenAnchors: Self.atanh.spec.criticalAnchors
    )

    private static let erfProfile = MPFRUnaryAuditProfile(
        maxULP: Self.erf.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_erf($0) },
        sampleGenerator: { count in
            let half = (count + 1) / 2
            return MPFRDomainSamplers.uniformInterval(
                seed: 0xE021, count: half, low: -7.0, high: 7.0,
                anchors: Self.erf.spec.criticalAnchors
            )
                + MPFRDomainSamplers.stratifiedExponents(
                    seed: 0xE022, count: half, minExp: -1074, maxExp: 1023, signed: true, anchors: [0.0]
                )
        },
        goldenAnchors: Self.erf.spec.criticalAnchors
    )

    private static let erfcProfile = MPFRUnaryAuditProfile(
        maxULP: Self.erfc.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_erfc($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.uniformInterval(
                seed: 0xE023, count: count, low: -7.0, high: 28.0,
                anchors: Self.erfc.spec.criticalAnchors
            )
                + MPFRDomainSamplers.stratifiedExponents(
                    seed: 0xE123, count: Swift.max(1, count / 8), minExp: -1074, maxExp: 1023, signed: true, anchors: []
                )
        },
        goldenAnchors: Self.erfc.spec.criticalAnchors
    )

    private static let tgammaProfile = MPFRUnaryAuditProfile(
        maxULP: Self.tgamma.spec.maxULP,
        referenceEvaluator: { mpfr_ieee754_tgamma($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.nonPoleReals(
                seed: 0xE024, count: count, minX: -175.0, maxX: 171.624,
                anchors: Self.tgamma.spec.criticalAnchors
            )
        },
        goldenAnchors: Self.tgamma.spec.criticalAnchors
    )

    private static let lgammaProfile = MPFRUnaryAuditProfile(
        maxULP: Self.lgamma.spec.maxULP,
        nearZeroNegativeAbsTolerance: Self.lgamma.spec.nearZeroNegativeAbsTolerance,
        referenceEvaluator: { mpfr_ieee754_lgamma($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.nonPoleReals(
                seed: 0xE025, count: count, minX: -200.0, maxX: 1.0e6,
                anchors: Self.lgamma.spec.criticalAnchors
            )
        },
        goldenAnchors: Self.lgamma.spec.criticalAnchors
    )
}

extension SIMDBinaryOperation {
    package var mpfrAuditProfile: MPFRBinaryAuditProfile {
        switch self {
        case .pow: Self.powProfile
        case .atan2: Self.atan2Profile
        case .hypot: Self.hypotProfile
        case .min: Self.minProfile
        case .max: Self.maxProfile
        case .minimum: Self.minimumProfile
        case .maximum: Self.maximumProfile
        case .step: Self.stepProfile
        }
    }

    private static let powProfile = MPFRBinaryAuditProfile(
        maxULP: Self.pow.spec.maxULP,
        referenceEvaluator: { x, y in
            if x.isSignalingNaN || y.isSignalingNaN { return .nan }
            return mpfr_ieee754_pow(x, y)
        },
        sampleGenerator: { count in
            var rng = DeterministicSplitMix64(seed: 0xB001)
            var pairs: [(Double, Double)] = []
            pairs.reserveCapacity(count + 256)
            for idx in 0..<256 {
                let mid = 1.0 + (Double(idx) + 0.5) / 256.0
                let target = rng.nextSignedUnitDouble() * 1018.0
                let lm = Foundation.log2(mid)
                if lm != 0.0 { pairs.append((mid, target / lm)) }
                let exp = Int(rng.nextUInt64() % 2046) - 1022
                let carry = Double(sign: .plus, exponent: exp, significand: 2.0 - (1.0 / 512.0) * rng.nextUnitDouble())
                let lc = Foundation.log2(carry)
                if lc != 0.0 { pairs.append((carry, target / lc)) }
            }
            for _ in 0..<(count / 4) {
                let x = 0.01 + rng.nextUnitDouble() * 100.0
                if x == 1.0 { continue }
                pairs.append((x, (rng.nextSignedUnitDouble() * 1076.0) / Foundation.log2(x)))
            }
            for _ in 0..<(count / 4) {
                let x = 1.0 + rng.nextSignedUnitDouble() * 0.02
                if x <= 0.0 || x == 1.0 { continue }
                pairs.append((x, (rng.nextSignedUnitDouble() * 1076.0) / Foundation.log2(x)))
            }
            for _ in 0..<(count / 5) {
                let x = -(0.01 + rng.nextUnitDouble() * 10.0)
                switch rng.nextUInt64() % 3 {
                case 0:
                    pairs.append((x, Double(Int64(rng.nextUInt64() % 2000) - 1000)))

                case 1:
                    let nearNegOne = -(0.9999999999999 + rng.nextUnitDouble() * 2.0e-13)
                    pairs.append((nearNegOne, Double((1 << 52) + Int64(rng.nextUInt64() % 1000))))

                default:
                    pairs.append((x, Double(Int64(rng.nextUInt64() % 100) - 50) + 0.25))
                }
            }
            while pairs.count < count {
                pairs.append(
                    (
                        rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: false),
                        rng.nextSignedUnitDouble() * 4.0
                    ))
            }
            return pairs
        },
        goldenAnchors: Self.pow.spec.criticalAnchors
    )

    private static let atan2Profile = MPFRBinaryAuditProfile(
        maxULP: Self.atan2.spec.maxULP,
        referenceEvaluator: { y, x in mpfr_ieee754_atan2(y, x) },
        sampleGenerator: { count in
            var rng = DeterministicSplitMix64(seed: 0xB002)
            return (0..<count).map { _ in
                (
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true),
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true)
                )
            }
        },
        goldenAnchors: Self.atan2.spec.criticalAnchors
    )

    private static let hypotProfile = MPFRBinaryAuditProfile(
        maxULP: Self.hypot.spec.maxULP,
        referenceEvaluator: { x, y in mpfr_ieee754_hypot(x, y) },
        sampleGenerator: { count in
            var rng = DeterministicSplitMix64(seed: 0xB003)
            return (0..<count).map { idx in
                if idx.isMultiple(of: 2) {
                    let exp = Int(rng.nextUInt64() % 2098) - 1074
                    let a = Double(sign: .plus, exponent: exp, significand: 1.0 + rng.nextUnitDouble())
                    let b = Double(sign: .plus, exponent: exp, significand: 1.0 + rng.nextUnitDouble())
                    return ((rng.nextUInt64() & 1) == 0 ? a : -a, (rng.nextUInt64() & 2) == 0 ? b : -b)
                }
                return (
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true),
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true)
                )
            }
        },
        goldenAnchors: Self.hypot.spec.criticalAnchors
    )

    private static let minProfile = MPFRBinaryAuditProfile(
        maxULP: Self.min.spec.maxULP,
        referenceEvaluator: { SIMDExactReferenceOracles.ieeeMinimumNumber($0, $1) },
        sampleGenerator: { count in
            var rng = DeterministicSplitMix64(seed: 0xB004)
            return (0..<count).map { _ in
                (
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true),
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true)
                )
            }
        },
        goldenAnchors: Self.min.spec.criticalAnchors
    )

    private static let maxProfile = MPFRBinaryAuditProfile(
        maxULP: Self.max.spec.maxULP,
        referenceEvaluator: { SIMDExactReferenceOracles.ieeeMaximumNumber($0, $1) },
        sampleGenerator: { count in
            var rng = DeterministicSplitMix64(seed: 0xB005)
            return (0..<count).map { _ in
                (
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true),
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true)
                )
            }
        },
        goldenAnchors: Self.max.spec.criticalAnchors
    )

    private static let minimumProfile = MPFRBinaryAuditProfile(
        maxULP: Self.minimum.spec.maxULP,
        referenceEvaluator: { SIMDExactReferenceOracles.ieeeMinimum($0, $1) },
        sampleGenerator: { count in
            var rng = DeterministicSplitMix64(seed: 0xB007)
            return (0..<count).map { _ in
                (
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true),
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true)
                )
            }
        },
        goldenAnchors: Self.minimum.spec.criticalAnchors
    )

    private static let maximumProfile = MPFRBinaryAuditProfile(
        maxULP: Self.maximum.spec.maxULP,
        referenceEvaluator: { SIMDExactReferenceOracles.ieeeMaximum($0, $1) },
        sampleGenerator: { count in
            var rng = DeterministicSplitMix64(seed: 0xB008)
            return (0..<count).map { _ in
                (
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true),
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true)
                )
            }
        },
        goldenAnchors: Self.maximum.spec.criticalAnchors
    )

    private static let stepProfile = MPFRBinaryAuditProfile(
        maxULP: Self.step.spec.maxULP,
        referenceEvaluator: { SIMDExactReferenceOracles.step($0, edge: $1) },
        sampleGenerator: { count in
            var rng = DeterministicSplitMix64(seed: 0xB006)
            return (0..<count).map { _ in
                (
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true),
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true)
                )
            }
        },
        goldenAnchors: Self.step.spec.criticalAnchors
    )
}

extension SIMDTernaryOperation {
    package var mpfrAuditProfile: MPFRTernaryAuditProfile {
        switch self {
        case .clamp:
            MPFRTernaryAuditProfile(
                maxULP: Self.clamp.spec.maxULP,
                referenceEvaluator: { SIMDExactReferenceOracles.clamp($0, min: $1, max: $2) },
                sampleGenerator: { count in Self.ternarySamples(seed: 0xC001, count: count) },
                goldenAnchors: Self.clamp.spec.criticalAnchors
            )

        case .clampPropagating:
            MPFRTernaryAuditProfile(
                maxULP: Self.clampPropagating.spec.maxULP,
                referenceEvaluator: { SIMDExactReferenceOracles.clampPropagating($0, min: $1, max: $2) },
                sampleGenerator: { count in Self.ternarySamples(seed: 0xC004, count: count) },
                goldenAnchors: Self.clampPropagating.spec.criticalAnchors
            )

        case .mix:
            MPFRTernaryAuditProfile(
                maxULP: Self.mix.spec.maxULP,
                referenceEvaluator: { SIMDExactReferenceOracles.mix($0, $1, t: $2) },
                sampleGenerator: { count in Self.ternarySamples(seed: 0xC002, count: count) },
                goldenAnchors: Self.mix.spec.criticalAnchors
            )

        case .smoothstep:
            MPFRTernaryAuditProfile(
                maxULP: Self.smoothstep.spec.maxULP,
                referenceEvaluator: { SIMDExactReferenceOracles.smoothstep($0, edge0: $1, edge1: $2) },
                sampleGenerator: { count in Self.ternarySamples(seed: 0xC003, count: count) },
                goldenAnchors: Self.smoothstep.spec.criticalAnchors
            )
        }
    }

    private static func ternarySamples(seed: UInt64, count: Int) -> [(Double, Double, Double)] {
        var rng = DeterministicSplitMix64(seed: seed)
        return (0..<count).map { _ in
            let a = rng.nextSignedUnitDouble() * 100.0
            let b = a + rng.nextUnitDouble() * 100.0
            let swap = (rng.nextUInt64() & 3) == 0
            let lo = swap ? b : a
            let hi = swap ? a : b
            let x = a + (rng.nextUnitDouble() * 3.0 - 1.0) * (b - a)
            return (x, lo, hi)
        }
    }
}

extension SIMDDualUnaryOperation {
    package var mpfrAuditProfile: MPFRDualUnaryAuditProfile {
        switch self {
        case .sincos:
            MPFRDualUnaryAuditProfile(
                maxULP: Self.sincos.spec.maxULP,
                referenceEvaluator: { x in
                    var sinOut = 0.0
                    var cosOut = 0.0
                    mpfr_ieee754_sincos(x, &sinOut, &cosOut)
                    return (first: sinOut, second: cosOut)
                },
                sampleGenerator: { count in
                    MPFRDomainSamplers.stratifiedExponents(
                        seed: 0xD001, count: count, minExp: -1074, maxExp: 1023, signed: true,
                        anchors: Self.sincos.spec.criticalAnchors
                    )
                },
                goldenAnchors: Self.sincos.spec.criticalAnchors
            )

        case .sincospi:
            MPFRDualUnaryAuditProfile(
                maxULP: Self.sincospi.spec.maxULP,
                referenceEvaluator: { x in
                    var sinOut = 0.0
                    var cosOut = 0.0
                    mpfr_ieee754_sincospi(x, &sinOut, &cosOut)
                    return (first: sinOut, second: cosOut)
                },
                sampleGenerator: { count in
                    MPFRDomainSamplers.stratifiedExponents(
                        seed: 0xD002, count: count, minExp: -1074, maxExp: 1023, signed: true,
                        anchors: Self.sincospi.spec.criticalAnchors
                    )
                },
                goldenAnchors: Self.sincospi.spec.criticalAnchors
            )
        }
    }
}
