package import SwiftSIMDMathTestSupport
package import _SIMDTesting

package struct SIMDBenchSweepEntry: Sendable {
    package let width: SIMDEvaluationWidth
    package let operation: SIMDOperation
    package var outcome: SIMDBenchmarkOutcome

    package init(width: SIMDEvaluationWidth, operation: SIMDOperation, outcome: SIMDBenchmarkOutcome) {
        self.width = width
        self.operation = operation
        self.outcome = outcome
    }
}

package struct SIMDBenchDeferredRetryPolicy: Sendable {
    package let minRatio: Double
    package let trivialMinRatio: Double?
    package let scalingMinRatio: Double
    package let warnRatio: Double?
    package let maxPasses: Int
    package let cooldownMilliseconds: Int

    package init(
        minRatio: Double,
        trivialMinRatio: Double? = nil,
        scalingMinRatio: Double = SIMDBenchRunner.defaultScalingMinRatio,
        warnRatio: Double? = nil,
        maxPasses: Int = SIMDBenchDeferredRetry.defaultMaxPasses,
        cooldownMilliseconds: Int = SIMDBenchDeferredRetry.defaultCooldownMilliseconds
    ) {
        self.minRatio = minRatio
        self.trivialMinRatio = trivialMinRatio
        self.scalingMinRatio = scalingMinRatio
        self.warnRatio = warnRatio
        self.maxPasses = maxPasses
        self.cooldownMilliseconds = cooldownMilliseconds
    }
}

package struct SIMDBenchDeferredRetryAttempt: Sendable {
    package let width: SIMDEvaluationWidth
    package let operation: SIMDOperation
    package let previous: SIMDBenchmarkOutcome
    package let candidate: SIMDBenchmarkOutcome
    package let updated: SIMDBenchmarkOutcome
    package let status: SIMDBenchEntryStatus
}

package enum SIMDBenchDeferredRetryEvent: Sendable {
    case passStarted(pass: Int, maxPasses: Int, pendingCount: Int, cooldownMilliseconds: Int)
    case attemptFinished(SIMDBenchDeferredRetryAttempt)
    case passFinished(pass: Int, maxPasses: Int, recoveredCount: Int, attemptedCount: Int)
}

package struct SIMDBenchDeferredRetrySummary: Sendable {
    package let retriedCount: Int
    package let recoveredCount: Int
    package let warnRetriedCount: Int
    package let warnClearedCount: Int
    package let executedPasses: Int
}

package enum SIMDBenchDeferredRetry {
    package static let defaultMaxPasses = 2
    package static let defaultCooldownMilliseconds = 500

    package static func shouldRetry(
        _ outcome: SIMDBenchmarkOutcome,
        operation: SIMDOperation,
        policy: SIMDBenchDeferredRetryPolicy
    ) -> Bool {
        Self.queueKind(for: outcome, operation: operation, policy: policy) != nil
    }

    package static func requiredPassingRetries(maxPasses: Int) -> Int {
        guard maxPasses > 0 else { return 0 }
        return Swift.min(maxPasses, (maxPasses + 2) / 2)
    }

    package static func execute(
        entries: inout [SIMDBenchSweepEntry],
        policy: SIMDBenchDeferredRetryPolicy,
        sleep: (_ milliseconds: Int) -> Void = SIMDBenchClock.sleepMilliseconds,
        rerun: (_ width: SIMDEvaluationWidth, _ operation: SIMDOperation) -> SIMDBenchmarkOutcome,
        onEvent: ((SIMDBenchDeferredRetryEvent) -> Void)? = nil
    ) -> SIMDBenchDeferredRetrySummary {
        var sweepState = Self.collectPending(entries: entries, policy: policy)

        guard policy.maxPasses > 0, !sweepState.pendingIndices.isEmpty else {
            return SIMDBenchDeferredRetrySummary(
                retriedCount: 0,
                recoveredCount: 0,
                warnRetriedCount: 0,
                warnClearedCount: 0,
                executedPasses: 0
            )
        }

        let requiredPasses = Self.requiredPassingRetries(maxPasses: policy.maxPasses)
        var belowThresholdRecovered = 0
        var warnCleared = 0
        var executedPasses = 0

        for pass in 1...policy.maxPasses where !sweepState.pendingIndices.isEmpty {
            executedPasses = pass
            sleep(policy.cooldownMilliseconds)
            onEvent?(
                .passStarted(
                    pass: pass,
                    maxPasses: policy.maxPasses,
                    pendingCount: sweepState.pendingIndices.count,
                    cooldownMilliseconds: policy.cooldownMilliseconds
                )
            )

            let remainingPasses = policy.maxPasses - pass
            var nextPending: [Int] = []
            var passRecovered = 0

            for index in sweepState.pendingIndices {
                guard var state = sweepState.statesByIndex[index] else { continue }
                let entry = entries[index]
                let previous = entry.outcome
                let candidate = rerun(entry.width, entry.operation)
                let resolution = Self.resolveAttempt(
                    operation: entry.operation,
                    candidate: candidate,
                    state: &state,
                    remainingPasses: remainingPasses,
                    requiredPasses: requiredPasses,
                    policy: policy
                )
                sweepState.statesByIndex[index] = state
                entries[index].outcome = resolution.updated

                if resolution.resolved {
                    passRecovered += 1
                    switch state.kind {
                    case .belowThreshold:
                        belowThresholdRecovered += 1

                    case .lowHeadroom:
                        warnCleared += 1
                    }
                }
                if resolution.keepPending {
                    nextPending.append(index)
                }

                onEvent?(
                    .attemptFinished(
                        SIMDBenchDeferredRetryAttempt(
                            width: entry.width,
                            operation: entry.operation,
                            previous: previous,
                            candidate: candidate,
                            updated: entries[index].outcome,
                            status: resolution.status
                        )
                    )
                )
            }

            onEvent?(
                .passFinished(
                    pass: pass,
                    maxPasses: policy.maxPasses,
                    recoveredCount: passRecovered,
                    attemptedCount: sweepState.pendingIndices.count
                )
            )
            sweepState.pendingIndices = nextPending
        }

        return SIMDBenchDeferredRetrySummary(
            retriedCount: sweepState.belowThresholdRetried,
            recoveredCount: belowThresholdRecovered,
            warnRetriedCount: sweepState.warnRetried,
            warnClearedCount: warnCleared,
            executedPasses: executedPasses
        )
    }
}

extension SIMDBenchDeferredRetry {
    private enum QueueKind {
        case belowThreshold
        case lowHeadroom
    }

    private struct PendingEntryState {
        let kind: QueueKind
        var samples: [SIMDBenchmarkOutcome]
        var passCount: Int
    }

    private struct PendingSweepState {
        var pendingIndices: [Int]
        var statesByIndex: [Int: PendingEntryState]
        let belowThresholdRetried: Int
        let warnRetried: Int
    }

    private struct AttemptResolution {
        let updated: SIMDBenchmarkOutcome
        let status: SIMDBenchEntryStatus
        let resolved: Bool
        let keepPending: Bool
    }

    private static func collectPending(
        entries: [SIMDBenchSweepEntry],
        policy: SIMDBenchDeferredRetryPolicy
    ) -> PendingSweepState {
        var pendingIndices: [Int] = []
        var statesByIndex: [Int: PendingEntryState] = [:]
        var belowThresholdRetried = 0
        var warnRetried = 0

        for index in entries.indices {
            let entry = entries[index]
            guard
                let kind = Self.queueKind(
                    for: entry.outcome, operation: entry.operation, policy: policy
                )
            else {
                continue
            }
            pendingIndices.append(index)
            statesByIndex[index] = PendingEntryState(kind: kind, samples: [entry.outcome], passCount: 0)
            switch kind {
            case .belowThreshold:
                belowThresholdRetried += 1

            case .lowHeadroom:
                warnRetried += 1
            }
        }
        return PendingSweepState(
            pendingIndices: pendingIndices,
            statesByIndex: statesByIndex,
            belowThresholdRetried: belowThresholdRetried,
            warnRetried: warnRetried
        )
    }

    private static func medianOutcome(_ samples: [SIMDBenchmarkOutcome]) -> SIMDBenchmarkOutcome {
        let ordered = samples.sorted { $0.ratio < $1.ratio }
        return ordered[ordered.count / 2]
    }

    private static func minThreshold(
        for operation: SIMDOperation,
        comparisonKind: SIMDBenchComparisonKind,
        policy: SIMDBenchDeferredRetryPolicy
    ) -> Double {
        let trivialMinRatio = policy.trivialMinRatio ?? policy.minRatio
        return SIMDBenchParity.effectiveMinRatio(
            for: operation,
            comparisonKind: comparisonKind,
            minRatio: policy.minRatio,
            trivialMinRatio: trivialMinRatio,
            scalingMinRatio: policy.scalingMinRatio
        )
    }

    private static func queueKind(
        for outcome: SIMDBenchmarkOutcome,
        operation: SIMDOperation,
        policy: SIMDBenchDeferredRetryPolicy
    ) -> QueueKind? {
        guard outcome.parityPassed, outcome.hasValidTimings else { return nil }
        let opMinRatio = Self.minThreshold(for: operation, comparisonKind: outcome.comparisonKind, policy: policy)
        if outcome.ratio < opMinRatio {
            return .belowThreshold
        }
        guard let warnRatio = policy.warnRatio else { return nil }
        return SIMDBenchParity.isLowHeadroom(
            outcome, operation: operation, minRatio: opMinRatio, warnRatio: warnRatio
        ) ? .lowHeadroom : nil
    }

    private static func resolveAttempt(
        operation: SIMDOperation,
        candidate: SIMDBenchmarkOutcome,
        state: inout PendingEntryState,
        remainingPasses: Int,
        requiredPasses: Int,
        policy: SIMDBenchDeferredRetryPolicy
    ) -> AttemptResolution {
        if !candidate.parityPassed || !candidate.hasValidTimings {
            return AttemptResolution(
                updated: candidate,
                status: !candidate.parityPassed ? .parityFailed : .failed,
                resolved: false,
                keepPending: false
            )
        }

        state.samples.append(candidate)
        let updated = Self.medianOutcome(state.samples)
        let opMinRatio = Self.minThreshold(for: operation, comparisonKind: candidate.comparisonKind, policy: policy)
        let targetRatio = state.kind == .belowThreshold ? opMinRatio : (policy.warnRatio ?? opMinRatio)
        if SIMDBenchParity.evaluateOutcome(candidate, minRatio: targetRatio) {
            state.passCount += 1
        }

        if state.passCount >= requiredPasses {
            let isLowHeadroom =
                state.kind == .belowThreshold
                && policy.warnRatio.map { warnRatio in
                    SIMDBenchParity.isLowHeadroom(
                        updated, operation: operation, minRatio: opMinRatio, warnRatio: warnRatio
                    )
                } == true
            let status: SIMDBenchEntryStatus = isLowHeadroom ? .warned : .passed
            return AttemptResolution(updated: updated, status: status, resolved: true, keepPending: false)
        }

        if state.passCount + remainingPasses >= requiredPasses {
            return AttemptResolution(updated: updated, status: .retryQueued, resolved: false, keepPending: true)
        }

        let status: SIMDBenchEntryStatus =
            state.kind == .lowHeadroom && SIMDBenchParity.evaluateOutcome(updated, minRatio: opMinRatio)
            ? .warned
            : .failed
        return AttemptResolution(updated: updated, status: status, resolved: false, keepPending: false)
    }
}
