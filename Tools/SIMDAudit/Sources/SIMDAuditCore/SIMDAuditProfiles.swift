import Foundation
package import SwiftSIMDMathTestSupport

package struct SIMDAuditProfile<Input: Sendable, Reference: Sendable>: Sendable {
    package let qualityBaseline: SIMDQualityBaseline
    package let maxULP: UInt64
    package let nearZeroNegativeAbsTolerance: SIMDNearZeroNegativeAbsTolerance?
    package let referenceEvaluator: @Sendable (Input) -> Reference
    package let sampleGenerator: @Sendable (_ count: Int) -> [Input]
    package let goldenAnchors: [Input]

    package init(
        qualityBaseline: SIMDQualityBaseline = .mpfr,
        maxULP: UInt64,
        nearZeroNegativeAbsTolerance: SIMDNearZeroNegativeAbsTolerance? = nil,
        referenceEvaluator: @escaping @Sendable (Input) -> Reference,
        sampleGenerator: @escaping @Sendable (_ count: Int) -> [Input],
        goldenAnchors: [Input]
    ) {
        self.qualityBaseline = qualityBaseline
        self.maxULP = maxULP
        self.nearZeroNegativeAbsTolerance = nearZeroNegativeAbsTolerance
        self.referenceEvaluator = referenceEvaluator
        self.sampleGenerator = sampleGenerator
        self.goldenAnchors = goldenAnchors
    }
}

package typealias SIMDUnaryAuditProfile = SIMDAuditProfile<Double, Double>
package typealias SIMDBinaryAuditProfile = SIMDAuditProfile<(Double, Double), Double>
package typealias SIMDTernaryAuditProfile = SIMDAuditProfile<(Double, Double, Double), Double>
package typealias SIMDDualUnaryAuditProfile = SIMDAuditProfile<Double, (first: Double, second: Double)>

private func stableProfileSeed(_ name: String, salt: UInt64) -> UInt64 {
    var hash: UInt64 = 0xCBF2_9CE4_8422_2325 ^ salt
    for byte in name.utf8 {
        hash ^= UInt64(byte)
        hash &*= 0x0100_0000_01B3
    }
    return hash
}

// MARK: - Baseline-Driven Oracle Dispatch (Zero C Imports, Zero default: Branches)

extension SIMDUnaryOperation {
    /// Exhaustive accuracy certification profile dispatched strictly from `spec.qualityBaseline`.
    package var auditProfile: SIMDUnaryAuditProfile {
        let spec = self.spec
        let oracle: (@Sendable (Double) -> Double)? =
            switch spec.qualityBaseline {
            case .mpfr: self.mpfrOracle
            case .exactIEEE754: self.exactOracle
            case .boostMPFR: self.boostOracle
            }
        guard let oracle else {
            preconditionFailure("No \(spec.qualityBaseline.rawValue) oracle registered for \(self.rawValue)")
        }
        let seed = stableProfileSeed(self.rawValue, salt: 0xE000_0001)
        return SIMDUnaryAuditProfile(
            qualityBaseline: spec.qualityBaseline,
            maxULP: spec.maxULP,
            nearZeroNegativeAbsTolerance: spec.nearZeroNegativeAbsTolerance,
            referenceEvaluator: oracle,
            sampleGenerator: { count in SIMDAuditDomainSamplers.unarySamples(for: spec, count: count, seed: seed) },
            goldenAnchors: spec.pointsOfInterest
        )
    }
}

extension SIMDBinaryOperation {
    /// Exhaustive accuracy certification profile dispatched strictly from `spec.qualityBaseline`.
    package var auditProfile: SIMDBinaryAuditProfile {
        let spec = self.spec
        let oracle: (@Sendable ((Double, Double)) -> Double)? =
            switch spec.qualityBaseline {
            case .mpfr: self.mpfrOracle
            case .exactIEEE754: self.exactOracle
            case .boostMPFR: self.boostOracle
            }
        guard let oracle else {
            preconditionFailure("No \(spec.qualityBaseline.rawValue) oracle registered for \(self.rawValue)")
        }
        let seed = stableProfileSeed(self.rawValue, salt: 0xB000_0001)
        let isPow = self == .pow
        return SIMDBinaryAuditProfile(
            qualityBaseline: spec.qualityBaseline,
            maxULP: spec.maxULP,
            referenceEvaluator: oracle,
            sampleGenerator: { count in
                SIMDAuditDomainSamplers.binarySamples(for: spec, count: count, seed: seed, isPow: isPow)
            },
            goldenAnchors: spec.pointsOfInterest
        )
    }
}

extension SIMDTernaryOperation {
    /// Exhaustive accuracy certification profile dispatched strictly from `spec.qualityBaseline`.
    package var auditProfile: SIMDTernaryAuditProfile {
        let spec = self.spec
        let oracle: (@Sendable ((Double, Double, Double)) -> Double)? =
            switch spec.qualityBaseline {
            case .mpfr: self.mpfrOracle
            case .exactIEEE754: self.exactOracle
            case .boostMPFR: self.boostOracle
            }
        guard let oracle else {
            preconditionFailure("No \(spec.qualityBaseline.rawValue) oracle registered for \(self.rawValue)")
        }
        let seed = stableProfileSeed(self.rawValue, salt: 0xC000_0001)
        return SIMDTernaryAuditProfile(
            qualityBaseline: spec.qualityBaseline,
            maxULP: spec.maxULP,
            referenceEvaluator: oracle,
            sampleGenerator: { count in SIMDAuditDomainSamplers.ternarySamples(for: spec, count: count, seed: seed) },
            goldenAnchors: spec.pointsOfInterest
        )
    }
}

extension SIMDDualUnaryOperation {
    /// Exhaustive accuracy certification profile dispatched strictly from `spec.qualityBaseline`.
    package var auditProfile: SIMDDualUnaryAuditProfile {
        let spec = self.spec
        let oracle: (@Sendable (Double) -> (first: Double, second: Double))? =
            switch spec.qualityBaseline {
            case .mpfr: self.mpfrOracle
            case .exactIEEE754: self.exactOracle
            case .boostMPFR: self.boostOracle
            }
        guard let oracle else {
            preconditionFailure("No \(spec.qualityBaseline.rawValue) oracle registered for \(self.rawValue)")
        }
        let seed = stableProfileSeed(self.rawValue, salt: 0xD000_0001)
        return SIMDDualUnaryAuditProfile(
            qualityBaseline: spec.qualityBaseline,
            maxULP: spec.maxULP,
            referenceEvaluator: oracle,
            sampleGenerator: { count in SIMDAuditDomainSamplers.dualUnarySamples(for: spec, count: count, seed: seed) },
            goldenAnchors: spec.pointsOfInterest
        )
    }
}
