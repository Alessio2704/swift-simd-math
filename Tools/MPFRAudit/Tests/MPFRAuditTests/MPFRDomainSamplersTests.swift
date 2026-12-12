import MPFRAuditCore
import SwiftSIMDMathTestSupport
import Testing

@Suite("MPFRDomainSamplers: Reproducibility & Domain Invariants")
struct MPFRDomainSamplersTests {
    @Test("stratifiedExponents covers full subnormal-to-max exponent range and respects signed flag")
    func verifyStratifiedExponentsCoverage() {
        let positiveOnly = MPFRDomainSamplers.stratifiedExponents(
            seed: 0x1111, count: 400, minExp: -1074, maxExp: 1023, signed: false,
            anchors: [Double.leastNonzeroMagnitude, Double.leastNormalMagnitude, 1.0]
        )
        let positiveRepeat = MPFRDomainSamplers.stratifiedExponents(
            seed: 0x1111, count: 400, minExp: -1074, maxExp: 1023, signed: false,
            anchors: [Double.leastNonzeroMagnitude, Double.leastNormalMagnitude, 1.0]
        )
        #expect(positiveOnly.map(\.bitPattern) == positiveRepeat.map(\.bitPattern))
        #expect(positiveOnly.allSatisfy { $0.isFinite && $0 >= 0.0 })
        #expect(positiveOnly.contains { $0.isSubnormal })
        #expect(positiveOnly.contains { $0 >= Double(sign: .plus, exponent: 1023, significand: 1.0) })

        let signedSamples = MPFRDomainSamplers.stratifiedExponents(
            seed: 0x2222, count: 400, minExp: -20, maxExp: 20, signed: true, anchors: [0.0]
        )
        #expect(signedSamples.contains { $0 < 0.0 })
        #expect(signedSamples.contains { $0 > 0.0 })
    }

    @Test(
        "Interval, atLeastOneAndEdge, and nonPoleReals samplers respect domain bounds and exclude poles"
    )
    func verifyDomainSpecializedSamplers() {
        let openUnit = MPFRDomainSamplers.unitIntervalAndEdges(
            seed: 0x3333, count: 500, includeEndpoints: false, anchors: [-1.0, 0.0, 1.0]
        )
        #expect(openUnit.allSatisfy { $0 > -1.0 && $0 < 1.0 })

        let closedUnit = MPFRDomainSamplers.unitIntervalAndEdges(
            seed: 0x4444, count: 500, includeEndpoints: true, anchors: [-1.0, 0.0, 1.0]
        )
        #expect(closedUnit.allSatisfy { $0 >= -1.0 && $0 <= 1.0 })
        #expect(closedUnit.contains(1.0) && closedUnit.contains(-1.0))

        let acosh = MPFRDomainSamplers.atLeastOneAndEdge(seed: 0x5555, count: 400, anchors: [1.0, 2.0])
        #expect(acosh.allSatisfy { $0 >= 1.0 && $0.isFinite })

        let gamma = MPFRDomainSamplers.nonPoleReals(
            seed: 0x6666, count: 400, minX: -170.0, maxX: 170.0, anchors: [-5.5, -0.5, 0.5, 1.0]
        )
        #expect(gamma.allSatisfy { $0 > 0.0 || $0 != $0.rounded(.down) })
        #expect(gamma.contains { $0 < 0.0 })
        #expect(gamma.contains { $0 > 0.0 })
    }

    @Test("Every catalog operation sampleGenerator satisfies requested count even for odd/non-divisible budgets")
    func verifyAllOperationSampleGeneratorsMeetRequestedBudget() {
        for requested in [65, 100, 1001, 10_001] {
            for op in SIMDUnaryOperation.allCases {
                let count = op.mpfrAuditProfile.sampleGenerator(requested).count
                #expect(count >= requested, "\(op.rawValue) generated \(count) < \(requested)")
            }
            for op in SIMDBinaryOperation.allCases {
                let count = op.mpfrAuditProfile.sampleGenerator(requested).count
                #expect(count >= requested, "\(op.rawValue) generated \(count) < \(requested)")
            }
            for op in SIMDTernaryOperation.allCases {
                let count = op.mpfrAuditProfile.sampleGenerator(requested).count
                #expect(count >= requested, "\(op.rawValue) generated \(count) < \(requested)")
            }
            for op in SIMDDualUnaryOperation.allCases {
                let count = op.mpfrAuditProfile.sampleGenerator(requested).count
                #expect(count >= requested, "\(op.rawValue) generated \(count) < \(requested)")
            }
        }
    }

    @Test("All restricted unary domains sweep every valid unbiased exponent")
    func verifyFullExponentCoverage() {
        func unbiasedExponent(_ x: Double) -> Int {
            let biased = Int((x.bitPattern & 0x7FF0_0000_0000_0000) >> 52)
            if biased == 0 {
                let mant = x.bitPattern & 0x000F_FFFF_FFFF_FFFF
                return mant == 0 ? Int.min : -1075 + (64 - mant.leadingZeroBitCount)
            }
            return biased - 1023
        }

        let unitOpen = MPFRDomainSamplers.unitIntervalAndEdges(
            seed: 0x101, count: 2500, includeEndpoints: false, anchors: [0.0]
        )
        #expect(Set(-1074...(-1)).isSubset(of: Set(unitOpen.filter { $0 > 0.0 }.map(unbiasedExponent))))
        #expect(Set(-1074...(-1)).isSubset(of: Set(unitOpen.filter { $0 < 0.0 }.map(unbiasedExponent))))

        let unitClosed = MPFRDomainSamplers.unitIntervalAndEdges(
            seed: 0x102, count: 2500, includeEndpoints: true, anchors: [-1.0, 1.0]
        )
        #expect(Set(-1074...(-1)).isSubset(of: Set(unitClosed.filter { $0 > 0.0 }.map(unbiasedExponent))))
        #expect(Set(-1074...(-1)).isSubset(of: Set(unitClosed.filter { $0 < 0.0 }.map(unbiasedExponent))))

        let acosh = MPFRDomainSamplers.atLeastOneAndEdge(seed: 0x103, count: 1500, anchors: [1.0])
        #expect(Set(0...1023).isSubset(of: Set(acosh.filter { $0 >= 1.0 && $0.isFinite }.map(unbiasedExponent))))

        let log1p = SIMDUnaryOperation.log1p.mpfrAuditProfile.sampleGenerator(5000)
        #expect(Set(-1074...1023).isSubset(of: Set(log1p.filter { $0 > 0.0 && $0.isFinite }.map(unbiasedExponent))))
        #expect(Set(-1074...(-1)).isSubset(of: Set(log1p.filter { $0 < 0.0 && $0 > -1.0 }.map(unbiasedExponent))))

        let gamma = MPFRDomainSamplers.nonPoleReals(
            seed: 0x105, count: 5000, minX: -175.0, maxX: 171.624, anchors: [1.0]
        )
        #expect(Set(-1074...1023).isSubset(of: Set(gamma.filter { $0 > 0.0 && $0.isFinite }.map(unbiasedExponent))))
        #expect(Set(-1074...51).isSubset(of: Set(gamma.filter { $0 < 0.0 && $0.isFinite }.map(unbiasedExponent))))
    }

    @Test(
        "Every operation's MPFR sampleGenerator covers all declared SIMDRegime predicates",
        arguments: SIMDOperationCategory.allCases
    )
    func verifyAllOperationSampleGeneratorsCoverDeclaredRegimes(category: SIMDOperationCategory) {
        let sampleCount = 2048
        switch category {
        case .unary:
            for op in SIMDUnaryOperation.allCases {
                Self.verifyRegimesCovered(
                    op.rawValue,
                    contract: op.spec.coldPathContract,
                    samples: op.mpfrAuditProfile.sampleGenerator(sampleCount)
                )
            }

        case .binary:
            for op in SIMDBinaryOperation.allCases {
                Self.verifyRegimesCovered(
                    op.rawValue,
                    contract: op.spec.coldPathContract,
                    samples: op.mpfrAuditProfile.sampleGenerator(sampleCount)
                )
            }

        case .ternary:
            for op in SIMDTernaryOperation.allCases {
                Self.verifyRegimesCovered(
                    op.rawValue,
                    contract: op.spec.coldPathContract,
                    samples: op.mpfrAuditProfile.sampleGenerator(sampleCount)
                )
            }

        case .dualUnary:
            for op in SIMDDualUnaryOperation.allCases {
                Self.verifyRegimesCovered(
                    op.rawValue,
                    contract: op.spec.coldPathContract,
                    samples: op.mpfrAuditProfile.sampleGenerator(sampleCount)
                )
            }
        }
    }

    private static func verifyRegimesCovered<Input: Sendable>(
        _ opName: String,
        contract: SIMDColdPathContract<Input>,
        samples: [Input]
    ) {
        for regime in contract.allFiniteRegimes {
            #expect(
                samples.contains { regime.matches($0) },
                "\(opName) MPFR sampleGenerator missed declared regime '\(regime.name)'"
            )
        }
    }
}
