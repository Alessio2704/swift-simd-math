import SIMDBenchCore
import SwiftSIMDMathTestSupport
import Testing

@Suite("SIMDBench Coverage, 45-Op Baseline Parity & Fault Injection")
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
        "All 8 binary ops pass baseline ULP and accumulator parity",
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
        "All 4 ternary ops pass baseline ULP and accumulator parity",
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

    @Test(
        "End-to-end runAll supports all SIMD widths in coherent and divergent modes",
        arguments: SIMDVectorWidth.allCases
    )
    func verifyWidthRunAll(width: SIMDVectorWidth) {
        #if arch(arm64)
            for mode in [SIMDBenchMode.coherent, SIMDBenchMode.divergent] {
                let outcomes = SIMDBenchRunner.runAll(mode: mode, width: width, isQuick: true)
                #expect(outcomes.count == SIMDOperationCategory.totalOperationCount)
                for item in outcomes {
                    #expect(
                        item.parityPassed, "\(item.label) failed parity for \(width.swiftTypeName) (\(mode.rawValue))")
                    #expect(item.ratio > 0.0)
                }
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

        let zeroSwiftOutcome = SIMDBenchmarkOutcome(
            label: "zeroSwift",
            baseline: .appleSIMD,
            iters: 100_000,
            swiftMOps: 0.0,
            baselineMOps: 100.0,
            ratio: 1.0,
            parityPassed: true
        )
        #expect(!SIMDBenchParity.evaluateOutcome(zeroSwiftOutcome, minRatio: 0.90))

        let nonFiniteSwiftOutcome = SIMDBenchmarkOutcome(
            label: "infSwift",
            baseline: .appleSIMD,
            iters: 100_000,
            swiftMOps: .infinity,
            baselineMOps: 100.0,
            ratio: 2.0,
            parityPassed: true
        )
        #expect(!SIMDBenchParity.evaluateOutcome(nonFiniteSwiftOutcome, minRatio: 0.90))

        let zeroBaseOutcome = SIMDBenchmarkOutcome(
            label: "zeroBase",
            baseline: .appleSIMD,
            iters: 100_000,
            swiftMOps: 100.0,
            baselineMOps: 0.0,
            ratio: 2.0,
            parityPassed: true
        )
        #expect(!SIMDBenchParity.evaluateOutcome(zeroBaseOutcome, minRatio: 0.90))

        let nonFiniteRatioOutcome = SIMDBenchmarkOutcome(
            label: "infRatio",
            baseline: .appleSIMD,
            iters: 100_000,
            swiftMOps: 100.0,
            baselineMOps: 100.0,
            ratio: .infinity,
            parityPassed: true
        )
        #expect(!SIMDBenchParity.evaluateOutcome(nonFiniteRatioOutcome, minRatio: 0.90))

        let lowButValidOutcome = SIMDBenchmarkOutcome(
            label: "lowValid",
            baseline: .appleSIMD,
            iters: 100_000,
            swiftMOps: 0.25,
            baselineMOps: 0.20,
            ratio: 1.25,
            parityPassed: true
        )
        #expect(SIMDBenchParity.evaluateOutcome(lowButValidOutcome, minRatio: 0.90))
    }
}

extension SIMDBenchTests {
    @Test(
        "Every operation's divergent table triggers all declared coldPathContract regimes across all SIMD widths",
        arguments: SIMDOperationCategory.allCases
    )
    func verifyDivergentTablesCoverColdPaths(category: SIMDOperationCategory) {
        switch category {
        case .unary:
            for op in SIMDUnaryOperation.allCases {
                let table = SIMDBenchRunner.divergentUnaryTable(for: op)
                Self.verifyRegimes(op.rawValue, contract: op.spec.coldPathContract) { laneCount, predicate in
                    table.contains { vec in (0..<laneCount).contains { lane in predicate.matches(vec[lane]) } }
                }
            }

        case .binary:
            for op in SIMDBinaryOperation.allCases {
                let tables = SIMDBenchRunner.divergentBinaryTables(for: op)
                Self.verifyRegimes(op.rawValue, contract: op.spec.coldPathContract) { laneCount, predicate in
                    zip(tables.a, tables.b).contains { vecA, vecB in
                        (0..<laneCount).contains { lane in predicate.matches((vecA[lane], vecB[lane])) }
                    }
                }
            }

        case .ternary:
            for op in SIMDTernaryOperation.allCases {
                let tables = SIMDBenchRunner.divergentTernaryTables(for: op)
                Self.verifyRegimes(op.rawValue, contract: op.spec.coldPathContract) { laneCount, predicate in
                    tables.a.indices.contains { idx in
                        (0..<laneCount).contains { lane in
                            predicate.matches((tables.a[idx][lane], tables.b[idx][lane], tables.c[idx][lane]))
                        }
                    }
                }
            }

        case .dualUnary:
            for op in SIMDDualUnaryOperation.allCases {
                let table = SIMDBenchRunner.divergentDualUnaryTable(for: op)
                Self.verifyRegimes(op.rawValue, contract: op.spec.coldPathContract) { laneCount, predicate in
                    table.contains { vec in (0..<laneCount).contains { lane in predicate.matches(vec[lane]) } }
                }
            }
        }
    }

    private static func verifyRegimes<Input>(
        _ opName: String,
        contract: SIMDColdPathContract<Input>,
        hasMatch: (Int, SIMDRegime<Input>) -> Bool
    ) {
        for predicate in contract.allFiniteRegimes {
            for width in SIMDVectorWidth.allCases {
                #expect(
                    hasMatch(width.laneCount, predicate),
                    "\(opName) divergent table for \(width.swiftTypeName) missed cold/regime '\(predicate.name)'"
                )
            }
        }
    }

    @Test(
        "Every operation's coherent table stays strictly off all cold paths across all SIMD widths",
        arguments: SIMDOperationCategory.allCases
    )
    func verifyCoherentTablesAvoidColdPaths(category: SIMDOperationCategory) {
        switch category {
        case .unary:
            for op in SIMDUnaryOperation.allCases {
                let table = SIMDBenchRunner.coherentUnaryTable(for: op)
                Self.verifyNoColdHits(op.rawValue, contract: op.spec.coldPathContract) { predicate in
                    table.contains { vec in (0..<8).contains { lane in predicate.matches(vec[lane]) } }
                }
            }

        case .binary:
            for op in SIMDBinaryOperation.allCases {
                let tables = SIMDBenchRunner.coherentBinaryTables(for: op)
                Self.verifyNoColdHits(op.rawValue, contract: op.spec.coldPathContract) { predicate in
                    zip(tables.a, tables.b).contains { vecA, vecB in
                        (0..<8).contains { lane in predicate.matches((vecA[lane], vecB[lane])) }
                    }
                }
            }

        case .ternary:
            for op in SIMDTernaryOperation.allCases {
                let tables = SIMDBenchRunner.coherentTernaryTables(for: op)
                Self.verifyNoColdHits(op.rawValue, contract: op.spec.coldPathContract) { predicate in
                    tables.a.indices.contains { idx in
                        (0..<8).contains { lane in
                            predicate.matches((tables.a[idx][lane], tables.b[idx][lane], tables.c[idx][lane]))
                        }
                    }
                }
            }

        case .dualUnary:
            for op in SIMDDualUnaryOperation.allCases {
                let table = SIMDBenchRunner.coherentDualUnaryTable(for: op)
                Self.verifyNoColdHits(op.rawValue, contract: op.spec.coldPathContract) { predicate in
                    table.contains { vec in (0..<8).contains { lane in predicate.matches(vec[lane]) } }
                }
            }
        }
    }

    private static func verifyNoColdHits<Input>(
        _ opName: String,
        contract: SIMDColdPathContract<Input>,
        hasMatch: (SIMDRegime<Input>) -> Bool
    ) {
        for predicate in contract.coldRegimes {
            #expect(
                !hasMatch(predicate),
                "\(opName) coherent table unexpectedly hit cold path '\(predicate.name)'"
            )
        }
    }
}
