import SIMDBenchCore
import SwiftSIMDMathTestSupport
import Testing

@Suite("SIMDBench Coverage, 42-Op Baseline Parity & Fault Injection")
struct SIMDBenchTests {
    @Test(
        "Every operation category is wired into SIMDBench runner",
        arguments: SIMDOperationCategory.allCases
    )
    func verifyCategoryCoverage(category: SIMDOperationCategory) {
        let names = SIMDBenchRunner.benchmarkedOperationNames(for: category)
        #expect(names == category.operationNames)
    }

    @Test(
        "All 31 unary ops pass baseline ULP and accumulator parity",
        arguments: SIMDUnaryOperation.allCases
    )
    func verifyUnaryParity(op: SIMDUnaryOperation) {
        #if arch(arm64)
            let outcome = SIMDBenchRunner.runUnaryBenchmark(op, isQuick: true)
            #expect(
                outcome.parityPassed,
                "Unary op \(op.rawValue) failed parity (ULP=\(outcome.maxInitULP), accRel=\(outcome.maxAccRelDiff))"
            )
            #expect(outcome.swiftMOps > 0.0 && outcome.baselineMOps > 0.0)
        #endif
    }

    @Test(
        "All 6 binary ops pass baseline ULP and accumulator parity",
        arguments: SIMDBinaryOperation.allCases
    )
    func verifyBinaryParity(op: SIMDBinaryOperation) {
        #if arch(arm64)
            let outcome = SIMDBenchRunner.runBinaryBenchmark(op, isQuick: true)
            #expect(
                outcome.parityPassed,
                "Binary op \(op.rawValue) failed parity (ULP=\(outcome.maxInitULP), accRel=\(outcome.maxAccRelDiff))"
            )
            #expect(outcome.swiftMOps > 0.0 && outcome.baselineMOps > 0.0)
        #endif
    }

    @Test(
        "All 3 ternary ops pass baseline ULP and accumulator parity",
        arguments: SIMDTernaryOperation.allCases
    )
    func verifyTernaryParity(op: SIMDTernaryOperation) {
        #if arch(arm64)
            let outcome = SIMDBenchRunner.runTernaryBenchmark(op, isQuick: true)
            #expect(
                outcome.parityPassed,
                "Ternary op \(op.rawValue) failed parity (ULP=\(outcome.maxInitULP), accRel=\(outcome.maxAccRelDiff))"
            )
            #expect(outcome.swiftMOps > 0.0 && outcome.baselineMOps > 0.0)
        #endif
    }

    @Test(
        "All 2 dual-unary ops pass baseline ULP and accumulator parity",
        arguments: SIMDDualUnaryOperation.allCases
    )
    func verifyDualUnaryParity(op: SIMDDualUnaryOperation) {
        #if arch(arm64)
            let outcome = SIMDBenchRunner.runDualUnaryBenchmark(op, isQuick: true)
            #expect(
                outcome.parityPassed,
                "Dual-unary op \(op.rawValue) failed parity (ULP=\(outcome.maxInitULP), accRel=\(outcome.maxAccRelDiff))"
            )
            #expect(outcome.swiftMOps > 0.0 && outcome.baselineMOps > 0.0)
        #endif
    }

    @Test("End-to-end runAll(isQuick: true) covers all cataloged operations")
    func verifyEndToEndRunAll() {
        #if arch(arm64)
            let outcomes = SIMDBenchRunner.runAll(isQuick: true)
            #expect(outcomes.count == SIMDOperationCategory.totalOperationCount)
            for item in outcomes {
                #expect(item.parityPassed, "\(item.label) failed parity in runAll")
                #expect(item.ratio > 0.0)
            }
        #endif
    }

    @Test("End-to-end runAll(mode: .divergent, isQuick: true) covers all cataloged operations")
    func verifyEndToEndDivergentRunAll() {
        #if arch(arm64)
            let outcomes = SIMDBenchRunner.runAll(mode: .divergent, isQuick: true)
            #expect(outcomes.count == SIMDOperationCategory.totalOperationCount)
            for item in outcomes {
                #expect(item.parityPassed, "\(item.label) failed parity in divergent runAll")
                #expect(item.ratio > 0.0)
            }
        #endif
    }

    @Test("Fault injection catches ULP drift, non-finite lanes, accumulator drift, and ratio regressions")
    func verifyParityAndThresholdFaultInjection() {
        let base = SIMD8<Double>(1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0)
        #expect(SIMDBenchParity.verifyVectorParity(swift: base, ref: base, maxULP: 0).passed)

        var ulpDrifted = base
        ulpDrifted[3] = Double(bitPattern: base[3].bitPattern &+ 20)
        let ulpFail = SIMDBenchParity.verifyVectorParity(swift: ulpDrifted, ref: base, maxULP: 16)
        #expect(!ulpFail.passed && ulpFail.maxObservedULP == 20)

        var nanLane = base
        nanLane[0] = .nan
        #expect(!SIMDBenchParity.verifyVectorParity(swift: nanLane, ref: base, maxULP: 16).passed)

        var accDrifted = base
        accDrifted[5] = base[5] * (1.0 + 1.0e-6)
        let accFail = SIMDBenchParity.verifyAccumulatorParity(swiftAcc: accDrifted, refAcc: base)
        #expect(!accFail.passed && accFail.maxRelDiff > 1.0e-10)
        #expect(!SIMDBenchParity.verifyAccumulatorParity(swiftAcc: nanLane, refAcc: base).passed)

        let slowOutcome = SIMDBenchmarkOutcome(
            label: "slow",
            baseline: .sleef,
            iters: 100_000,
            swiftMOps: 80.0,
            baselineMOps: 100.0,
            ratio: 0.80,
            parityPassed: true
        )
        #expect(!SIMDBenchParity.evaluateOutcome(slowOutcome, minRatio: 0.90))

        let parityFailOutcome = SIMDBenchmarkOutcome(
            label: "bad",
            baseline: .appleSIMD,
            iters: 100_000,
            swiftMOps: 200.0,
            baselineMOps: 100.0,
            ratio: 2.00,
            parityPassed: false
        )
        #expect(!SIMDBenchParity.evaluateOutcome(parityFailOutcome, minRatio: 0.90))
    }
}
