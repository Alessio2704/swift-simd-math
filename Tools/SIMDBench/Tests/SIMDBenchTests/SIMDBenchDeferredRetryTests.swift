import SIMDBenchCore
import SwiftSIMDMathTestSupport
import Testing
import _SIMDTesting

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
            policy: SIMDBenchDeferredRetryPolicy(minRatio: 0.90),
            sleep: { sleepCalls.append($0) },
            rerun: { width, op in
                rerunTargets.append("\(width.swiftTypeName):\(op.rawValue)")
                return Self.makeOutcome(op, ratio: 1.00)
            },
            onEvent: { events.append($0) }
        )

        #expect(summary.retriedCount == 0)
        #expect(summary.recoveredCount == 0)
        #expect(summary.warnRetriedCount == 0)
        #expect(summary.warnClearedCount == 0)
        #expect(summary.executedPasses == 0)
        #expect(sleepCalls.isEmpty)
        #expect(rerunTargets.isEmpty)
        #expect(events.isEmpty)
        #expect(entries.map(\.outcome.ratio) == [1.05, 0.90, 1.40])
        #expect(entries.allSatisfy { SIMDBenchParity.evaluateOutcome($0.outcome, minRatio: 0.90) })
    }

    @Test("2. Retries below-threshold ops and requires 2 passing confirmation passes")
    func retriesAndConfirmsRecoveryAcrossTwoPasses() {
        var entries = [
            Self.entry(.lanes2, .unary(.exp), ratio: 1.30),
            Self.entry(.lanes4, .unary(.lgamma), ratio: 0.89),
            Self.entry(.lanes8, .ternary(.mix), ratio: 0.82)
        ]

        var sleepCalls: [Int] = []
        var rerunTargets: [String] = []
        var attemptStatuses: [SIMDBenchDeferredRetryStatus] = []
        var passRecoveredCounts: [Int] = []
        var lgammaAttempt = 0
        var mixAttempt = 0

        let summary = SIMDBenchDeferredRetry.execute(
            entries: &entries,
            policy: SIMDBenchDeferredRetryPolicy(minRatio: 0.90),
            sleep: { sleepCalls.append($0) },
            rerun: { width, op in
                rerunTargets.append("\(width.swiftTypeName):\(op.rawValue)")
                switch op {
                case .unary(.lgamma):
                    lgammaAttempt += 1
                    return Self.makeOutcome(op, ratio: lgammaAttempt == 1 ? 0.96 : 0.98)

                case .ternary(.mix):
                    mixAttempt += 1
                    return Self.makeOutcome(op, ratio: mixAttempt == 1 ? 1.05 : 1.02)

                default:
                    return Self.makeOutcome(op, ratio: 0.50)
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
        #expect(summary.executedPasses == 2)
        #expect(sleepCalls == [500, 500])
        #expect(
            rerunTargets == [
                "SIMD4<Double>:lgamma", "SIMD8<Double>:mix",
                "SIMD4<Double>:lgamma", "SIMD8<Double>:mix"
            ]
        )
        #expect(attemptStatuses == [.retryQueued, .retryQueued, .passed, .passed])
        #expect(passRecoveredCounts == [0, 2])
        #expect(entries.map(\.outcome.ratio) == [1.30, 0.96, 1.02])
        #expect(entries.allSatisfy { SIMDBenchParity.evaluateOutcome($0.outcome, minRatio: 0.90) })
    }

    @Test("3. Rejects single lucky retry dip and keeps paired median")
    func rejectsSingleLuckyRetryDip() {
        var entries = [Self.entry(.lanes2, .binary(.pow), ratio: 0.83)]

        var sleepCalls: [Int] = []
        var attemptStatuses: [SIMDBenchDeferredRetryStatus] = []
        var powAttempt = 0

        let summary = SIMDBenchDeferredRetry.execute(
            entries: &entries,
            policy: SIMDBenchDeferredRetryPolicy(minRatio: 0.90),
            sleep: { sleepCalls.append($0) },
            rerun: { _, op in
                powAttempt += 1
                return Self.makeOutcome(op, ratio: powAttempt == 1 ? 0.95 : 0.83)
            },
            onEvent: { event in
                if case let .attemptFinished(attempt) = event {
                    attemptStatuses.append(attempt.status)
                }
            }
        )

        #expect(summary.retriedCount == 1)
        #expect(summary.recoveredCount == 0)
        #expect(summary.executedPasses == 2)
        #expect(sleepCalls == [500, 500])
        #expect(attemptStatuses == [.retryQueued, .failed])
        #expect(entries[0].outcome.ratio == 0.83)
        #expect(!SIMDBenchParity.evaluateOutcome(entries[0].outcome, minRatio: 0.90))
    }
}

extension SIMDBenchDeferredRetryTests {
    @Test("4. Retries and passes within explicit retry allowance")
    func retriesAndPassesWithinAllowance() {
        var entries = [
            Self.entry(.lanes2, .unary(.sin), ratio: 0.87),
            Self.entry(.lanes8, .unary(.cos), ratio: 0.85)
        ]

        var sleepCalls: [Int] = []
        var rerunTargets: [String] = []
        var attemptStatuses: [SIMDBenchDeferredRetryStatus] = []
        var sinAttempts = 0
        var cosAttempts = 0

        let summary = SIMDBenchDeferredRetry.execute(
            entries: &entries,
            policy: SIMDBenchDeferredRetryPolicy(minRatio: 0.90, maxPasses: 3, cooldownMilliseconds: 250),
            sleep: { sleepCalls.append($0) },
            rerun: { width, op in
                rerunTargets.append("\(width.swiftTypeName):\(op.rawValue)")
                if case .unary(.sin) = op {
                    sinAttempts += 1
                    return Self.makeOutcome(op, ratio: sinAttempts == 1 ? 0.95 : 0.97)
                }
                cosAttempts += 1
                let ratio =
                    switch cosAttempts {
                    case 1: 0.81
                    case 2: 0.94
                    default: 0.96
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
        #expect(
            rerunTargets == [
                "SIMD2<Double>:sin", "SIMD8<Double>:cos",
                "SIMD2<Double>:sin", "SIMD8<Double>:cos",
                "SIMD8<Double>:cos"
            ]
        )
        #expect(attemptStatuses == [.retryQueued, .retryQueued, .passed, .retryQueued, .passed])
        #expect(entries.map(\.outcome.ratio) == [0.95, 0.94])
        #expect(entries.allSatisfy { SIMDBenchParity.evaluateOutcome($0.outcome, minRatio: 0.90) })

        var zeroAllowanceEntries = [Self.entry(.lanes4, .unary(.tan), ratio: 0.86)]
        var zeroSleeps = 0
        var zeroReruns = 0
        let zeroSummary = SIMDBenchDeferredRetry.execute(
            entries: &zeroAllowanceEntries,
            policy: SIMDBenchDeferredRetryPolicy(minRatio: 0.90, maxPasses: 0),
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

    @Test("5. Fails fast when confirmation becomes impossible and preserves parity failures")
    func failsFastAndPreservesParityFailures() {
        var entries = [
            Self.entry(.lanes8, .unary(.lgamma), ratio: 0.85),
            Self.entry(.lanes4, .unary(.erf), ratio: 0.84),
            Self.entry(.lanes2, .unary(.exp), ratio: 0.50, parityPassed: false)
        ]

        var sleepCalls: [Int] = []
        var rerunTargets: [String] = []
        var attemptStatuses: [SIMDBenchDeferredRetryStatus] = []

        let summary = SIMDBenchDeferredRetry.execute(
            entries: &entries,
            policy: SIMDBenchDeferredRetryPolicy(minRatio: 0.90, maxPasses: 2),
            sleep: { sleepCalls.append($0) },
            rerun: { width, op in
                rerunTargets.append("\(width.swiftTypeName):\(op.rawValue)")
                if case .unary(.lgamma) = op {
                    return Self.makeOutcome(op, ratio: 0.88)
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
        #expect(summary.executedPasses == 1)
        #expect(sleepCalls == [500])
        #expect(rerunTargets == ["SIMD8<Double>:lgamma", "SIMD4<Double>:erf"])
        #expect(attemptStatuses == [.failed, .parityFailed])
        #expect(entries[0].outcome.ratio == 0.88)
        #expect(!SIMDBenchParity.evaluateOutcome(entries[0].outcome, minRatio: 0.90))
        #expect(!entries[1].outcome.parityPassed)
        #expect(entries[2].outcome.ratio == 0.50 && !entries[2].outcome.parityPassed)
    }

    @Test("6. Deferred retry respects trivialMinRatio for hardware-trivial ops")
    func retryRespectsTrivialMinRatio() {
        var entries = [
            Self.entry(.lanes8, .ternary(.smoothstep), ratio: 0.82),
            Self.entry(.lanes4, .ternary(.clamp), ratio: 0.70),
            Self.entry(.lanes4, .unary(.lgamma), ratio: 0.82)
        ]

        var rerunTargets: [String] = []
        var sleepCalls: [Int] = []
        let summary = SIMDBenchDeferredRetry.execute(
            entries: &entries,
            policy: SIMDBenchDeferredRetryPolicy(minRatio: 0.90, trivialMinRatio: 0.75),
            sleep: { sleepCalls.append($0) },
            rerun: { width, op in
                rerunTargets.append("\(width.swiftTypeName):\(op.rawValue)")
                return switch op {
                case .ternary(.clamp): Self.makeOutcome(op, ratio: 0.78)
                case .unary(.lgamma): Self.makeOutcome(op, ratio: 0.95)
                default: Self.makeOutcome(op, ratio: 0.50)
                }
            }
        )

        #expect(summary.retriedCount == 2)
        #expect(summary.recoveredCount == 2)
        #expect(sleepCalls == [500, 500])
        #expect(
            rerunTargets == [
                "SIMD4<Double>:clamp", "SIMD4<Double>:lgamma",
                "SIMD4<Double>:clamp", "SIMD4<Double>:lgamma"
            ]
        )
        #expect(
            entries.allSatisfy { entry in
                SIMDBenchParity.evaluateOutcome(
                    entry.outcome, operation: entry.operation, minRatio: 0.90, trivialMinRatio: 0.75
                )
            }
        )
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

extension SIMDBenchDeferredRetryTests {
    @Test("7. Warn retry clears one-off jitter and skips hardware-trivial ops")
    func warnRetryClearsJitterAndSkipsTrivialOps() {
        var entries = [
            Self.entry(.lanes4, .unary(.sinh), ratio: 1.02),
            Self.entry(.lanes8, .ternary(.smoothstep), ratio: 0.85),
            Self.entry(.lanes2, .unary(.exp), ratio: 1.25)
        ]
        var sleepCalls: [Int] = []
        var rerunTargets: [String] = []
        var attemptStatuses: [SIMDBenchDeferredRetryStatus] = []
        var sinhAttempts = 0

        let summary = SIMDBenchDeferredRetry.execute(
            entries: &entries,
            policy: SIMDBenchDeferredRetryPolicy(minRatio: 0.90, trivialMinRatio: 0.75, warnRatio: 1.10),
            sleep: { sleepCalls.append($0) },
            rerun: { width, op in
                rerunTargets.append("\(width.swiftTypeName):\(op.rawValue)")
                sinhAttempts += 1
                return Self.makeOutcome(op, ratio: sinhAttempts == 1 ? 1.18 : 1.22)
            },
            onEvent: { event in
                if case let .attemptFinished(attempt) = event {
                    attemptStatuses.append(attempt.status)
                }
            }
        )

        #expect(summary.retriedCount == 0 && summary.recoveredCount == 0)
        #expect(summary.warnRetriedCount == 1 && summary.warnClearedCount == 1 && summary.executedPasses == 2)
        #expect(sleepCalls == [500, 500])
        #expect(rerunTargets == ["SIMD4<Double>:sinh", "SIMD4<Double>:sinh"])
        #expect(attemptStatuses == [.retryQueued, .passed])
        #expect(entries[0].outcome.ratio == 1.18)
        #expect(
            !SIMDBenchParity.isLowHeadroom(
                entries[0].outcome, operation: .unary(.sinh), minRatio: 0.90, warnRatio: 1.10
            )
        )
        #expect(entries[1].outcome.ratio == 0.85 && entries[2].outcome.ratio == 1.25)
    }

    @Test("8. Warn retry confirms genuine low headroom and rejects single lucky spike")
    func warnRetryConfirmsLowHeadroomAndRejectsSingleLuckySpike() {
        var entries = [
            Self.entry(.lanes4, .unary(.lgamma), ratio: 1.05),
            Self.entry(.lanes8, .binary(.pow), ratio: 1.03)
        ]
        var rerunTargets: [String] = []
        var attemptStatuses: [SIMDBenchDeferredRetryStatus] = []
        var powAttempts = 0

        let summary = SIMDBenchDeferredRetry.execute(
            entries: &entries,
            policy: SIMDBenchDeferredRetryPolicy(minRatio: 0.90, trivialMinRatio: 0.75, warnRatio: 1.10),
            sleep: { _ in () },
            rerun: { width, op in
                rerunTargets.append("\(width.swiftTypeName):\(op.rawValue)")
                if case .unary(.lgamma) = op {
                    return Self.makeOutcome(op, ratio: 1.04)
                }
                powAttempts += 1
                return Self.makeOutcome(op, ratio: powAttempts == 1 ? 1.16 : 1.04)
            },
            onEvent: { event in
                if case let .attemptFinished(attempt) = event {
                    attemptStatuses.append(attempt.status)
                }
            }
        )

        #expect(summary.warnRetriedCount == 2 && summary.warnClearedCount == 0 && summary.executedPasses == 2)
        #expect(rerunTargets == ["SIMD4<Double>:lgamma", "SIMD8<Double>:pow", "SIMD8<Double>:pow"])
        #expect(attemptStatuses == [.warned, .retryQueued, .warned])
        #expect(entries.map(\.outcome.ratio) == [1.05, 1.04])
        #expect(entries.allSatisfy { SIMDBenchParity.evaluateOutcome($0.outcome, minRatio: 0.90) })
        #expect(
            entries.allSatisfy { entry in
                SIMDBenchParity.isLowHeadroom(
                    entry.outcome, operation: entry.operation, minRatio: 0.90, warnRatio: 1.10
                )
            }
        )
    }

    @Test("9. Mixed fail and warn sweep shares cooldown and catches parity failure")
    func mixedBelowThresholdAndWarnSweepSharesCooldownAndCatchesParityFailure() {
        var entries = [
            Self.entry(.lanes2, .unary(.tan), ratio: 0.84),
            Self.entry(.lanes4, .unary(.asinh), ratio: 1.01),
            Self.entry(.lanes8, .unary(.erf), ratio: 1.04)
        ]
        var sleepCalls: [Int] = []
        var attemptStatusesByOp: [String: [SIMDBenchDeferredRetryStatus]] = [:]
        var tanAttempts = 0
        var asinhAttempts = 0

        let summary = SIMDBenchDeferredRetry.execute(
            entries: &entries,
            policy: SIMDBenchDeferredRetryPolicy(minRatio: 0.90, trivialMinRatio: 0.75, warnRatio: 1.10),
            sleep: { sleepCalls.append($0) },
            rerun: { _, op in
                switch op {
                case .unary(.tan):
                    tanAttempts += 1
                    return Self.makeOutcome(op, ratio: tanAttempts == 1 ? 0.98 : 1.02)

                case .unary(.asinh):
                    asinhAttempts += 1
                    return Self.makeOutcome(op, ratio: asinhAttempts == 1 ? 1.20 : 1.25)

                default:
                    return Self.makeOutcome(op, ratio: 1.20, parityPassed: false)
                }
            },
            onEvent: { event in
                if case let .attemptFinished(attempt) = event {
                    attemptStatusesByOp[attempt.operation.rawValue, default: []].append(attempt.status)
                }
            }
        )

        #expect(summary.retriedCount == 1 && summary.recoveredCount == 1)
        #expect(summary.warnRetriedCount == 2 && summary.warnClearedCount == 1 && summary.executedPasses == 2)
        #expect(sleepCalls == [500, 500])
        #expect(attemptStatusesByOp["tan"] == [.retryQueued, .warned])
        #expect(attemptStatusesByOp["asinh"] == [.retryQueued, .passed])
        #expect(attemptStatusesByOp["erf"] == [.parityFailed])
        #expect(entries[0].outcome.ratio == 0.98 && SIMDBenchParity.evaluateOutcome(entries[0].outcome, minRatio: 0.90))
        #expect(
            SIMDBenchParity.isLowHeadroom(
                entries[0].outcome, operation: .unary(.tan), minRatio: 0.90, warnRatio: 1.10
            )
        )
        #expect(entries[1].outcome.ratio == 1.20)
        #expect(
            !SIMDBenchParity.isLowHeadroom(
                entries[1].outcome, operation: .unary(.asinh), minRatio: 0.90, warnRatio: 1.10
            )
        )
        #expect(!entries[2].outcome.parityPassed)
    }
}
