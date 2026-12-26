import SIMDBenchCore
import SwiftSIMDMathTestSupport
import Testing
import _SIMDTesting

@Suite("SIMDBench Coverage, 43-Op Baseline Parity & Fault Injection")
struct SIMDBenchTests {
    @Test(
        "All 43 operations pass baseline ULP and accumulator parity",
        arguments: SIMDOperation.allCases
    )
    func verifyOperationParity(op: SIMDOperation) {
        let outcome = SIMDBenchRunner.runBenchmark(op)
        #expect(
            outcome.parityPassed,
            "\(op.rawValue) failed parity (ULP=\(outcome.maxInitULP), accRel=\(outcome.maxAccRelDiff))"
        )
        #expect(outcome.swiftMOps > 0.0 && outcome.baselineMOps > 0.0)
    }

    @Test(
        "End-to-end runAll supports all SIMD widths in coherent and divergent modes",
        arguments: SIMDVectorWidth.allCases
    )
    func verifyWidthRunAll(width: SIMDVectorWidth) {
        for mode in [SIMDBenchMode.coherent, SIMDBenchMode.divergent] {
            let outcomes = SIMDBenchRunner.runAll(mode: mode, width: width)
            #expect(outcomes.map(\.label) == SIMDOperation.allCases.map(\.rawValue))
            for item in outcomes {
                #expect(
                    item.parityPassed, "\(item.label) failed parity for \(width.swiftTypeName) (\(mode.rawValue))")
                #expect(item.ratio > 0.0)
            }
        }
    }

    @Test("Fault injection catches ULP drift, non-finite lanes, accumulator drift, and ratio regressions")
    func verifyParityAndThresholdFaultInjection() {
        let base = SIMD8<Double>(1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0)
        #expect(
            Set([SIMDBaselineKind.appleSIMD, .sleef, .neon, .avx2].map(\.rawValue))
                == ["Apple", "SLEEF", "NEON", "AVX2"]
        )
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

    @Test("isLowHeadroom flags algorithmic ops in [minRatio, warnRatio) and exempts hardware-trivial ops")
    func verifyLowHeadroomWarningFilter() {
        let lowHeadroomOutcome = SIMDBenchmarkOutcome(
            label: "lowHeadroom",
            baseline: .appleSIMD,
            iters: 100_000,
            swiftMOps: 100.0,
            baselineMOps: 100.0,
            ratio: 1.00,
            parityPassed: true
        )
        #expect(
            SIMDBenchParity.isLowHeadroom(
                lowHeadroomOutcome, operation: .unary(.lgamma), minRatio: 0.90, warnRatio: 1.10))
        #expect(
            SIMDBenchParity.isLowHeadroom(
                lowHeadroomOutcome, operation: .binary(.pow), minRatio: 0.90, warnRatio: 1.10))
        #expect(
            !SIMDBenchParity.isLowHeadroom(
                lowHeadroomOutcome, operation: .unary(.abs), minRatio: 0.90, warnRatio: 1.10))
        #expect(
            !SIMDBenchParity.isLowHeadroom(
                lowHeadroomOutcome, operation: .binary(.min), minRatio: 0.90, warnRatio: 1.10))
        #expect(
            !SIMDBenchParity.isLowHeadroom(
                lowHeadroomOutcome, operation: .ternary(.clamp), minRatio: 0.90, warnRatio: 1.10))
        #expect(
            !SIMDBenchParity.isLowHeadroom(
                lowHeadroomOutcome, operation: .ternary(.smoothstep), minRatio: 0.90, warnRatio: 1.10))
        #expect(
            !SIMDBenchParity.isLowHeadroom(
                lowHeadroomOutcome, operation: .unary(.rsqrt), minRatio: 0.90, warnRatio: 1.10))

        let healthyOutcome = SIMDBenchmarkOutcome(
            label: "healthy",
            baseline: .appleSIMD,
            iters: 100_000,
            swiftMOps: 115.0,
            baselineMOps: 100.0,
            ratio: 1.15,
            parityPassed: true
        )
        #expect(
            !SIMDBenchParity.isLowHeadroom(
                healthyOutcome, operation: .unary(.lgamma), minRatio: 0.90, warnRatio: 1.10))

        let failingOutcome = SIMDBenchmarkOutcome(
            label: "failing",
            baseline: .appleSIMD,
            iters: 100_000,
            swiftMOps: 85.0,
            baselineMOps: 100.0,
            ratio: 0.85,
            parityPassed: true
        )
        #expect(
            !SIMDBenchParity.isLowHeadroom(
                failingOutcome, operation: .unary(.lgamma), minRatio: 0.90, warnRatio: 1.10))
    }
}

extension SIMDBenchTests {
    @Test("effectiveMinRatio applies trivialMinRatio only to hardware-trivial ops")
    func verifyEffectiveMinRatioForTrivialOps() {
        #expect(
            SIMDBenchParity.effectiveMinRatio(for: .ternary(.smoothstep), minRatio: 0.90, trivialMinRatio: 0.75)
                == 0.75
        )
        #expect(SIMDBenchParity.effectiveMinRatio(for: .unary(.abs), minRatio: 0.90, trivialMinRatio: 0.75) == 0.75)
        #expect(SIMDBenchParity.effectiveMinRatio(for: .unary(.rsqrt), minRatio: 0.90, trivialMinRatio: 0.75) == 0.75)
        #expect(SIMDBenchParity.effectiveMinRatio(for: .ternary(.clamp), minRatio: 0.50, trivialMinRatio: 0.75) == 0.50)
        #expect(SIMDBenchParity.effectiveMinRatio(for: .unary(.lgamma), minRatio: 0.90, trivialMinRatio: 0.75) == 0.90)
        #expect(SIMDBenchParity.effectiveMinRatio(for: .binary(.pow), minRatio: 0.90, trivialMinRatio: 0.75) == 0.90)

        let outcome082 = SIMDBenchmarkOutcome(
            label: "0.82", baseline: .appleSIMD, iters: 100_000,
            swiftMOps: 82.0, baselineMOps: 100.0, ratio: 0.82, parityPassed: true
        )
        let outcome074 = SIMDBenchmarkOutcome(
            label: "0.74", baseline: .appleSIMD, iters: 100_000,
            swiftMOps: 74.0, baselineMOps: 100.0, ratio: 0.74, parityPassed: true
        )
        let outcome090 = SIMDBenchmarkOutcome(
            label: "0.90", baseline: .appleSIMD, iters: 100_000,
            swiftMOps: 90.0, baselineMOps: 100.0, ratio: 0.90, parityPassed: true
        )
        #expect(
            SIMDBenchParity.evaluateOutcome(
                outcome082, operation: .ternary(.smoothstep), minRatio: 0.90, trivialMinRatio: 0.75
            )
        )
        #expect(
            SIMDBenchParity.evaluateOutcome(
                outcome082, operation: .unary(.abs), minRatio: 0.90, trivialMinRatio: 0.75
            )
        )
        #expect(
            !SIMDBenchParity.evaluateOutcome(
                outcome074, operation: .ternary(.clamp), minRatio: 0.90, trivialMinRatio: 0.75
            )
        )
        #expect(
            !SIMDBenchParity.evaluateOutcome(
                outcome082, operation: .unary(.lgamma), minRatio: 0.90, trivialMinRatio: 0.75
            )
        )
        #expect(
            SIMDBenchParity.evaluateOutcome(
                outcome090, operation: .unary(.exp), minRatio: 0.90, trivialMinRatio: 0.75
            )
        )
    }
}
