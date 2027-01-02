import SIMDAuditCore
import SwiftSIMDMathTestSupport
import Testing

@Suite("SIMDAuditDomainSamplers: Reproducibility & Domain Invariants")
struct SIMDAuditDomainSamplersTests {
    @Test("Every SIMDScalarDomain.sampleStratifiedCorpus is bitwise reproducible and stays strictly in-domain")
    func verifyScalarDomainSampleStratifiedCorpusReproducibilityAndBounds() {
        for (index, domain) in SIMDScalarDomain.allCases.enumerated() {
            let seed = 0x517C_C1B7_2722_0A95 &+ UInt64(index)
            let first = domain.sampleStratifiedCorpus(
                count: 600, seed: seed, focusRange: nil, pointsOfInterest: domain.inDomainPointsOfInterest
            )
            let second = domain.sampleStratifiedCorpus(
                count: 600, seed: seed, focusRange: nil, pointsOfInterest: domain.inDomainPointsOfInterest
            )
            #expect(
                first.map(\.bitPattern) == second.map(\.bitPattern),
                "\(domain) sampleStratifiedCorpus not reproducible"
            )
            #expect(
                first.allSatisfy { domain.contains($0) },
                "\(domain) sampleStratifiedCorpus emitted out-of-domain value"
            )
        }
    }

    @Test("Every catalog operation sampleGenerator is bitwise reproducible and stays in-domain")
    func verifyOperationSampleGeneratorsReproducibilityAndBounds() {
        let budget = 512
        for op in SIMDUnaryOperation.allCases {
            let first = op.auditProfile.sampleGenerator(budget)
            let second = op.auditProfile.sampleGenerator(budget)
            #expect(first.map(\.bitPattern) == second.map(\.bitPattern), "\(op.rawValue) not reproducible")
            #expect(
                first.allSatisfy { op.spec.mathProperties.domain.contains($0) },
                "\(op.rawValue) emitted out-of-domain sample"
            )
        }
        for op in SIMDDualUnaryOperation.allCases {
            let first = op.auditProfile.sampleGenerator(budget)
            let second = op.auditProfile.sampleGenerator(budget)
            #expect(first.map(\.bitPattern) == second.map(\.bitPattern), "\(op.rawValue) not reproducible")
            #expect(
                first.allSatisfy { op.spec.mathProperties.domain.contains($0) },
                "\(op.rawValue) emitted out-of-domain sample"
            )
        }
        for op in SIMDBinaryOperation.allCases {
            let first = op.auditProfile.sampleGenerator(budget)
            let second = op.auditProfile.sampleGenerator(budget)
            let domain = op.spec.mathProperties.domain
            #expect(
                first.map { ($0.0.bitPattern, $0.1.bitPattern) }.elementsEqual(
                    second.map { ($0.0.bitPattern, $0.1.bitPattern) }, by: ==
                ),
                "\(op.rawValue) not reproducible"
            )
            #expect(
                first.allSatisfy { domain.contains(BinaryInput(a: $0.0, b: $0.1)) },
                "\(op.rawValue) emitted out-of-domain sample"
            )
        }
        for op in SIMDTernaryOperation.allCases {
            let first = op.auditProfile.sampleGenerator(budget)
            let second = op.auditProfile.sampleGenerator(budget)
            let domain = op.spec.mathProperties.domain
            #expect(
                first.map { ($0.0.bitPattern, $0.1.bitPattern, $0.2.bitPattern) }.elementsEqual(
                    second.map { ($0.0.bitPattern, $0.1.bitPattern, $0.2.bitPattern) }, by: ==
                ),
                "\(op.rawValue) not reproducible"
            )
            #expect(
                first.allSatisfy { sample in
                    domain.contains(TernaryInput(a: sample.0, b: sample.1, c: sample.2))
                },
                "\(op.rawValue) emitted out-of-domain sample"
            )
        }
    }

    @Test("Every catalog operation sampleGenerator satisfies requested count even for odd/non-divisible budgets")
    func verifyAllOperationSampleGeneratorsMeetRequestedBudget() {
        for requested in [65, 100, 1001, 10_001] {
            for op in SIMDUnaryOperation.allCases {
                let count = op.auditProfile.sampleGenerator(requested).count
                #expect(count >= requested, "\(op.rawValue) generated \(count) < \(requested)")
            }
            for op in SIMDBinaryOperation.allCases {
                let count = op.auditProfile.sampleGenerator(requested).count
                #expect(count >= requested, "\(op.rawValue) generated \(count) < \(requested)")
            }
            for op in SIMDTernaryOperation.allCases {
                let count = op.auditProfile.sampleGenerator(requested).count
                #expect(count >= requested, "\(op.rawValue) generated \(count) < \(requested)")
            }
            for op in SIMDDualUnaryOperation.allCases {
                let count = op.auditProfile.sampleGenerator(requested).count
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

        let unitOpen = SIMDUnaryOperation.atanh.auditProfile.sampleGenerator(2500)
        #expect(Set(-1074...(-1)).isSubset(of: Set(unitOpen.filter { $0 > 0.0 }.map(unbiasedExponent))))
        #expect(Set(-1074...(-1)).isSubset(of: Set(unitOpen.filter { $0 < 0.0 }.map(unbiasedExponent))))

        let unitClosed = SIMDUnaryOperation.asin.auditProfile.sampleGenerator(2500)
        #expect(Set(-1074...(-1)).isSubset(of: Set(unitClosed.filter { $0 > 0.0 }.map(unbiasedExponent))))
        #expect(Set(-1074...(-1)).isSubset(of: Set(unitClosed.filter { $0 < 0.0 }.map(unbiasedExponent))))

        let acosh = SIMDUnaryOperation.acosh.auditProfile.sampleGenerator(2500)
        #expect(Set(0...1023).isSubset(of: Set(acosh.filter { $0 >= 1.0 && $0.isFinite }.map(unbiasedExponent))))

        let log1p = SIMDUnaryOperation.log1p.auditProfile.sampleGenerator(5000)
        #expect(Set(-1074...1023).isSubset(of: Set(log1p.filter { $0 > 0.0 && $0.isFinite }.map(unbiasedExponent))))
        #expect(Set(-1074...(-1)).isSubset(of: Set(log1p.filter { $0 < 0.0 && $0 > -1.0 }.map(unbiasedExponent))))

        let gamma = SIMDUnaryOperation.tgamma.auditProfile.sampleGenerator(5000)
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
                    contract: op.spec.regimeContract,
                    samples: op.auditProfile.sampleGenerator(sampleCount)
                )
            }

        case .binary:
            for op in SIMDBinaryOperation.allCases {
                Self.verifyRegimesCovered(
                    op.rawValue,
                    contract: op.spec.regimeContract,
                    samples: op.auditProfile.sampleGenerator(sampleCount)
                )
            }

        case .ternary:
            for op in SIMDTernaryOperation.allCases {
                Self.verifyRegimesCovered(
                    op.rawValue,
                    contract: op.spec.regimeContract,
                    samples: op.auditProfile.sampleGenerator(sampleCount)
                )
            }

        case .dualUnary:
            for op in SIMDDualUnaryOperation.allCases {
                Self.verifyRegimesCovered(
                    op.rawValue,
                    contract: op.spec.regimeContract,
                    samples: op.auditProfile.sampleGenerator(sampleCount)
                )
            }
        }
    }

    private static func verifyRegimesCovered<Input: Sendable>(
        _ opName: String,
        contract: SIMDRegimeContract<Input>,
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
