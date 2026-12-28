import CMPFRBridge
import Foundation
package import SwiftSIMDMathTestSupport

package struct MPFRAuditProfile<Input: Sendable, Reference: Sendable>: Sendable {
    package let maxULP: UInt64
    package let nearZeroNegativeAbsTolerance: SIMDNearZeroNegativeAbsTolerance?
    package let referenceEvaluator: @Sendable (Input) -> Reference
    package let sampleGenerator: @Sendable (_ count: Int) -> [Input]
    package let goldenAnchors: [Input]

    package init(
        maxULP: UInt64,
        nearZeroNegativeAbsTolerance: SIMDNearZeroNegativeAbsTolerance? = nil,
        referenceEvaluator: @escaping @Sendable (Input) -> Reference,
        sampleGenerator: @escaping @Sendable (_ count: Int) -> [Input],
        goldenAnchors: [Input]
    ) {
        self.maxULP = maxULP
        self.nearZeroNegativeAbsTolerance = nearZeroNegativeAbsTolerance
        self.referenceEvaluator = referenceEvaluator
        self.sampleGenerator = sampleGenerator
        self.goldenAnchors = goldenAnchors
    }
}

package typealias MPFRUnaryAuditProfile = MPFRAuditProfile<Double, Double>
package typealias MPFRBinaryAuditProfile = MPFRAuditProfile<(Double, Double), Double>
package typealias MPFRTernaryAuditProfile = MPFRAuditProfile<(Double, Double, Double), Double>
package typealias MPFRDualUnaryAuditProfile = MPFRAuditProfile<Double, (first: Double, second: Double)>

private func stableProfileSeed(_ name: String, salt: UInt64) -> UInt64 {
    var hash: UInt64 = 0xCBF2_9CE4_8422_2325 ^ salt
    for byte in name.utf8 {
        hash ^= UInt64(byte)
        hash &*= 0x0100_0000_01B3
    }
    return hash
}

// MARK: - Compile-Time Exhaustive Oracle Bindings (Zero default: Branches)

extension SIMDUnaryOperation {
    /// Exhaustive MPFR certification profile derived from `self.spec` plus its external oracle binding.
    package var mpfrAuditProfile: MPFRUnaryAuditProfile {
        let oracle: @Sendable (Double) -> Double =
            switch self {
            case .exp: { mpfr_ieee754_exp($0) }
            case .exp2: { mpfr_ieee754_exp2($0) }
            case .exp10: { mpfr_ieee754_exp10($0) }
            case .expm1: { mpfr_ieee754_expm1($0) }
            case .log: { mpfr_ieee754_log($0) }
            case .log2: { mpfr_ieee754_log2($0) }
            case .log10: { mpfr_ieee754_log10($0) }
            case .log1p: { mpfr_ieee754_log1p($0) }
            case .sin: { mpfr_ieee754_sin($0) }
            case .cos: { mpfr_ieee754_cos($0) }
            case .tan: { mpfr_ieee754_tan($0) }
            case .asin: { mpfr_ieee754_asin($0) }
            case .acos: { mpfr_ieee754_acos($0) }
            case .atan: { mpfr_ieee754_atan($0) }
            case .sinpi: { mpfr_ieee754_sinpi($0) }
            case .cospi: { mpfr_ieee754_cospi($0) }
            case .tanpi: { mpfr_ieee754_tanpi($0) }
            case .abs: { SIMDExactReferenceOracles.abs($0) }
            case .cbrt: { mpfr_ieee754_cbrt($0) }
            case .rsqrt: { mpfr_ieee754_rsqrt($0) }
            case .sign: { SIMDExactReferenceOracles.sign($0) }
            case .fract: { SIMDExactReferenceOracles.fract($0) }
            case .sinh: { mpfr_ieee754_sinh($0) }
            case .cosh: { mpfr_ieee754_cosh($0) }
            case .tanh: { mpfr_ieee754_tanh($0) }
            case .asinh: { mpfr_ieee754_asinh($0) }
            case .acosh: { mpfr_ieee754_acosh($0) }
            case .atanh: { mpfr_ieee754_atanh($0) }
            case .erf: { mpfr_ieee754_erf($0) }
            case .erfc: { mpfr_ieee754_erfc($0) }
            case .tgamma: { mpfr_ieee754_tgamma($0) }
            case .lgamma: { mpfr_ieee754_lgamma($0) }
            }
        let spec = self.spec
        let seed = stableProfileSeed(self.rawValue, salt: 0xE000_0001)
        return MPFRUnaryAuditProfile(
            maxULP: spec.maxULP,
            nearZeroNegativeAbsTolerance: spec.nearZeroNegativeAbsTolerance,
            referenceEvaluator: oracle,
            sampleGenerator: { count in MPFRDomainSamplers.unarySamples(for: spec, count: count, seed: seed) },
            goldenAnchors: spec.criticalAnchors
        )
    }
}

extension SIMDBinaryOperation {
    package var mpfrAuditProfile: MPFRBinaryAuditProfile {
        let oracle: @Sendable ((Double, Double)) -> Double =
            switch self {
            case .pow:
                { pair in
                    if pair.0.isSignalingNaN || pair.1.isSignalingNaN { return .nan }
                    return mpfr_ieee754_pow(pair.0, pair.1)
                }

            case .atan2: { mpfr_ieee754_atan2($0.0, $0.1) }

            case .hypot:
                { pair in
                    if pair.0.isSignalingNaN || pair.1.isSignalingNaN { return .nan }
                    return mpfr_ieee754_hypot(pair.0, pair.1)
                }

            case .min: { SIMDExactReferenceOracles.ieeeMinimum($0.0, $0.1) }
            case .max: { SIMDExactReferenceOracles.ieeeMaximum($0.0, $0.1) }
            case .step: { SIMDExactReferenceOracles.step($0.0, edge: $0.1) }
            }
        let spec = self.spec
        let seed = stableProfileSeed(self.rawValue, salt: 0xB000_0001)
        let isPow = self == .pow
        return MPFRBinaryAuditProfile(
            maxULP: spec.maxULP,
            referenceEvaluator: oracle,
            sampleGenerator: { count in
                MPFRDomainSamplers.binarySamples(for: spec, count: count, seed: seed, isPow: isPow)
            },
            goldenAnchors: spec.criticalAnchors
        )
    }
}

extension SIMDTernaryOperation {
    package var mpfrAuditProfile: MPFRTernaryAuditProfile {
        let oracle: @Sendable ((Double, Double, Double)) -> Double =
            switch self {
            case .clamp: { SIMDExactReferenceOracles.clamp($0.0, min: $0.1, max: $0.2) }
            case .mix: { SIMDExactReferenceOracles.mix($0.0, $0.1, t: $0.2) }
            case .smoothstep: { SIMDExactReferenceOracles.smoothstep($0.0, edge0: $0.1, edge1: $0.2) }
            }
        let spec = self.spec
        let seed = stableProfileSeed(self.rawValue, salt: 0xC000_0001)
        return MPFRTernaryAuditProfile(
            maxULP: spec.maxULP,
            referenceEvaluator: oracle,
            sampleGenerator: { count in MPFRDomainSamplers.ternarySamples(for: spec, count: count, seed: seed) },
            goldenAnchors: spec.criticalAnchors
        )
    }
}

extension SIMDDualUnaryOperation {
    package var mpfrAuditProfile: MPFRDualUnaryAuditProfile {
        let oracle: @Sendable (Double) -> (first: Double, second: Double) =
            switch self {
            case .sincos:
                { x in
                    var sinOut = 0.0
                    var cosOut = 0.0
                    mpfr_ieee754_sincos(x, &sinOut, &cosOut)
                    return (first: sinOut, second: cosOut)
                }

            case .sincospi:
                { x in
                    var sinOut = 0.0
                    var cosOut = 0.0
                    mpfr_ieee754_sincospi(x, &sinOut, &cosOut)
                    return (first: sinOut, second: cosOut)
                }
            }
        let spec = self.spec
        let seed = stableProfileSeed(self.rawValue, salt: 0xD000_0001)
        return MPFRDualUnaryAuditProfile(
            maxULP: spec.maxULP,
            referenceEvaluator: oracle,
            sampleGenerator: { count in MPFRDomainSamplers.dualUnarySamples(for: spec, count: count, seed: seed) },
            goldenAnchors: spec.criticalAnchors
        )
    }
}
