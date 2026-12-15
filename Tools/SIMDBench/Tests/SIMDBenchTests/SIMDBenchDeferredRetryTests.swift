import SIMDBenchCore
import SwiftSIMDMathTestSupport
import Testing

@Suite("SIMDBench Deferred End-of-Sweep Retries")
struct SIMDBenchDeferredRetryTests {
    @Test("1. No retries when all entries pass threshold and parity")
    func noRetriesWhenAllPass() {
        var entries = [
            Self.entry(.lanes2, .unary(.exp), ratio: 1.05),
            Self.entry(.lanes4, .binary(.pow), ratio: 0.90),
            Self.entry(.lanes8, .ternary(.mix), ratio: 1.40)
        ]

        var sleepCalls: [Int] = []
        var rerunTargets: [String] = []
        var events: [SIMDBenchDeferredRetryEvent] = []

        let summary = SIMDBenchDeferredRetry.execute(
            entries: &entries,
            minRatio: 0.90,
            sleep: { sleepCalls.append($0) },
            rerun: { width, op in
                rerunTargets.append("\(width.swiftTypeName):\(op.rawValue)")
                return Self.makeOutcome(op, ratio: 1.00)
            },
            onEvent: { events.append($0) }
        )

        #expect(summary.retriedCount == 0)
        #expect(summary.recoveredCount == 0)
        #expect(summary.executedPasses == 0)
        #expect(sleepCalls.isEmpty)
        #expect(rerunTargets.isEmpty)
        #expect(events.isEmpty)
        #expect(entries.map(\.outcome.ratio) == [1.05, 0.90, 1.40])
        #expect(entries.allSatisfy { SIMDBenchParity.evaluateOutcome($0.outcome, minRatio: 0.90) })
    }

    @Test("2. Retries below-threshold ops and passes on first retry pass")
    func retriesAndPassesOnFirstPass() {
        var entries = [
            Self.entry(.lanes2, .unary(.exp), ratio: 1.30),
            Self.entry(.lanes4, .unary(.lgamma), ratio: 0.89),
            Self.entry(.lanes8, .ternary(.mix), ratio: 0.82)
        ]

        var sleepCalls: [Int] = []
        var rerunTargets: [String] = []
        var attemptStatuses: [SIMDBenchDeferredRetryStatus] = []
        var passRecoveredCounts: [Int] = []

        let summary = SIMDBenchDeferredRetry.execute(
            entries: &entries,
            minRatio: 0.90,
            sleep: { sleepCalls.append($0) },
            rerun: { width, op in
                rerunTargets.append("\(width.swiftTypeName):\(op.rawValue)")
                return switch op {
                case .unary(.lgamma): Self.makeOutcome(op, ratio: 0.96)
                case .ternary(.mix): Self.makeOutcome(op, ratio: 1.05)
                default: Self.makeOutcome(op, ratio: 0.50)
                }
            },
            onEvent: { event in
                switch event {
                case let .attemptFinished(attempt): attemptStatuses.append(attempt.status)
                case let .passFinished(_, _, recoveredCount, _): passRecoveredCounts.append(recoveredCount)
                case .passStarted: break
                }
            }
        )

        #expect(summary.retriedCount == 2)
        #expect(summary.recoveredCount == 2)
        #expect(summary.executedPasses == 1)
        #expect(sleepCalls == [500])
        #expect(rerunTargets == ["SIMD4<Double>:lgamma", "SIMD8<Double>:mix"])
        #expect(attemptStatuses == [.passed, .passed])
        #expect(passRecoveredCounts == [2])
        #expect(entries.map(\.outcome.ratio) == [1.30, 0.96, 1.05])
        #expect(entries.allSatisfy { SIMDBenchParity.evaluateOutcome($0.outcome, minRatio: 0.90) })
    }

    @Test("3. Retries and passes within explicit retry allowance")
    func retriesAndPassesWithinAllowance() {
        var entries = [
            Self.entry(.lanes2, .unary(.sin), ratio: 0.87),
            Self.entry(.lanes8, .unary(.cos), ratio: 0.85)
        ]

        var sleepCalls: [Int] = []
        var rerunTargets: [String] = []
        var attemptStatuses: [SIMDBenchDeferredRetryStatus] = []
        var cosAttempts = 0

        let summary = SIMDBenchDeferredRetry.execute(
            entries: &entries,
            minRatio: 0.90,
            maxPasses: 3,
            cooldownMilliseconds: 250,
            sleep: { sleepCalls.append($0) },
            rerun: { width, op in
                rerunTargets.append("\(width.swiftTypeName):\(op.rawValue)")
                if case .unary(.sin) = op {
                    return Self.makeOutcome(op, ratio: 0.95)
                }
                cosAttempts += 1
                let ratio =
                    switch cosAttempts {
                    case 1: 0.81
                    case 2: 0.88
                    default: 0.94
                    }
                return Self.makeOutcome(op, ratio: ratio)
            },
            onEvent: { event in
                if case let .attemptFinished(attempt) = event {
                    attemptStatuses.append(attempt.status)
                }
            }
        )

        #expect(summary.retriedCount == 2)
        #expect(summary.recoveredCount == 2)
        #expect(summary.executedPasses == 3)
        #expect(sleepCalls == [250, 250, 250])
        #expect(rerunTargets == ["SIMD2<Double>:sin", "SIMD8<Double>:cos", "SIMD8<Double>:cos", "SIMD8<Double>:cos"])
        #expect(attemptStatuses == [.passed, .retryQueued, .retryQueued, .passed])
        #expect(entries.map(\.outcome.ratio) == [0.95, 0.94])
        #expect(entries.allSatisfy { SIMDBenchParity.evaluateOutcome($0.outcome, minRatio: 0.90) })

        var zeroAllowanceEntries = [Self.entry(.lanes4, .unary(.tan), ratio: 0.86)]
        var zeroSleeps = 0
        var zeroReruns = 0
        let zeroSummary = SIMDBenchDeferredRetry.execute(
            entries: &zeroAllowanceEntries,
            minRatio: 0.90,
            maxPasses: 0,
            sleep: { _ in zeroSleeps += 1 },
            rerun: { _, op in
                zeroReruns += 1
                return Self.makeOutcome(op, ratio: 1.10)
            }
        )
        #expect(zeroSummary.retriedCount == 0 && zeroSummary.recoveredCount == 0 && zeroSummary.executedPasses == 0)
        #expect(zeroSleeps == 0 && zeroReruns == 0)
        #expect(!SIMDBenchParity.evaluateOutcome(zeroAllowanceEntries[0].outcome, minRatio: 0.90))
    }

    @Test("4. Retries and fails after exhausting allowance while keeping best ratio and parity failures")
    func retriesAndFailsAfterExhaustingAllowance() {
        var entries = [
            Self.entry(.lanes8, .unary(.lgamma), ratio: 0.85),
            Self.entry(.lanes4, .unary(.erf), ratio: 0.84),
            Self.entry(.lanes2, .unary(.exp), ratio: 0.50, parityPassed: false)
        ]

        var sleepCalls: [Int] = []
        var rerunTargets: [String] = []
        var attemptStatuses: [SIMDBenchDeferredRetryStatus] = []
        var lgammaAttempts = 0

        let summary = SIMDBenchDeferredRetry.execute(
            entries: &entries,
            minRatio: 0.90,
            maxPasses: 2,
            sleep: { sleepCalls.append($0) },
            rerun: { width, op in
                rerunTargets.append("\(width.swiftTypeName):\(op.rawValue)")
                if case .unary(.lgamma) = op {
                    lgammaAttempts += 1
                    return Self.makeOutcome(op, ratio: lgammaAttempts == 1 ? 0.88 : 0.83)
                }
                return Self.makeOutcome(op, ratio: 1.20, parityPassed: false)
            },
            onEvent: { event in
                if case let .attemptFinished(attempt) = event {
                    attemptStatuses.append(attempt.status)
                }
            }
        )

        #expect(summary.retriedCount == 2)
        #expect(summary.recoveredCount == 0)
        #expect(summary.executedPasses == 2)
        #expect(sleepCalls == [500, 500])
        #expect(rerunTargets == ["SIMD8<Double>:lgamma", "SIMD4<Double>:erf", "SIMD8<Double>:lgamma"])
        #expect(attemptStatuses == [.retryQueued, .parityFailed, .failed])
        #expect(entries[0].outcome.ratio == 0.88)
        #expect(!SIMDBenchParity.evaluateOutcome(entries[0].outcome, minRatio: 0.90))
        #expect(!entries[1].outcome.parityPassed)
        #expect(entries[2].outcome.ratio == 0.50 && !entries[2].outcome.parityPassed)
    }
}

extension SIMDBenchDeferredRetryTests {
    private static func entry(
        _ width: SIMDVectorWidth,
        _ op: SIMDOperation,
        ratio: Double,
        parityPassed: Bool = true
    ) -> SIMDBenchSweepEntry {
        SIMDBenchSweepEntry(
            width: width,
            operation: op,
            outcome: Self.makeOutcome(op, ratio: ratio, parityPassed: parityPassed)
        )
    }

    private static func makeOutcome(
        _ op: SIMDOperation,
        ratio: Double,
        parityPassed: Bool = true
    ) -> SIMDBenchmarkOutcome {
        SIMDBenchmarkOutcome(
            label: op.rawValue,
            baseline: .appleSIMD,
            iters: 100_000,
            swiftMOps: 100.0 * ratio,
            baselineMOps: 100.0,
            ratio: ratio,
            parityPassed: parityPassed
        )
    }
}
