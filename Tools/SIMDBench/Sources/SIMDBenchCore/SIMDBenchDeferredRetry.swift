package import SwiftSIMDMathTestSupport

package struct SIMDBenchSweepEntry: Sendable {
    package let width: SIMDVectorWidth
    package let operation: SIMDOperation
    package var outcome: SIMDBenchmarkOutcome

    package init(width: SIMDVectorWidth, operation: SIMDOperation, outcome: SIMDBenchmarkOutcome) {
        self.width = width
        self.operation = operation
        self.outcome = outcome
    }
}

package enum SIMDBenchDeferredRetryStatus: String, Sendable {
    case passed = "PASS"
    case retryQueued = "RETRY"
    case failed = "FAIL"
    case parityFailed = "PARITY FAIL"
}

package struct SIMDBenchDeferredRetryAttempt: Sendable {
    package let width: SIMDVectorWidth
    package let operation: SIMDOperation
    package let previous: SIMDBenchmarkOutcome
    package let candidate: SIMDBenchmarkOutcome
    package let updated: SIMDBenchmarkOutcome
    package let status: SIMDBenchDeferredRetryStatus
}

package enum SIMDBenchDeferredRetryEvent: Sendable {
    case passStarted(pass: Int, maxPasses: Int, pendingCount: Int, cooldownMilliseconds: Int)
    case attemptFinished(SIMDBenchDeferredRetryAttempt)
    case passFinished(pass: Int, maxPasses: Int, recoveredCount: Int, attemptedCount: Int)
}

package struct SIMDBenchDeferredRetrySummary: Sendable {
    package let retriedCount: Int
    package let recoveredCount: Int
    package let executedPasses: Int
}

package enum SIMDBenchDeferredRetry {
    package static let defaultMaxPasses = 2
    package static let defaultCooldownMilliseconds = 500

    package static func shouldRetry(_ outcome: SIMDBenchmarkOutcome, minRatio: Double) -> Bool {
        outcome.parityPassed && outcome.hasValidTimings && outcome.ratio < minRatio
    }

    package static func requiredPassingRetries(maxPasses: Int) -> Int {
        guard maxPasses > 0 else { return 0 }
        return Swift.min(maxPasses, (maxPasses + 2) / 2)
    }

    private static func medianOutcome(_ samples: [SIMDBenchmarkOutcome]) -> SIMDBenchmarkOutcome {
        let ordered = samples.sorted { $0.ratio < $1.ratio }
        return ordered[ordered.count / 2]
    }

    private static func threshold(
        for operation: SIMDOperation,
        minRatio: Double,
        trivialMinRatio: Double?
    ) -> Double {
        guard let trivialMinRatio else { return minRatio }
        return SIMDBenchParity.effectiveMinRatio(
            for: operation, minRatio: minRatio, trivialMinRatio: trivialMinRatio
        )
    }

    package static func execute(
        entries: inout [SIMDBenchSweepEntry],
        minRatio: Double,
        trivialMinRatio: Double? = nil,
        maxPasses: Int = Self.defaultMaxPasses,
        cooldownMilliseconds: Int = Self.defaultCooldownMilliseconds,
        sleep: (_ milliseconds: Int) -> Void = SIMDBenchClock.sleepMilliseconds,
        rerun: (_ width: SIMDVectorWidth, _ operation: SIMDOperation) -> SIMDBenchmarkOutcome,
        onEvent: ((SIMDBenchDeferredRetryEvent) -> Void)? = nil
    ) -> SIMDBenchDeferredRetrySummary {
        var pendingIndices = entries.indices.filter { index in
            let entry = entries[index]
            let opMinRatio = Self.threshold(
                for: entry.operation, minRatio: minRatio, trivialMinRatio: trivialMinRatio
            )
            return Self.shouldRetry(entry.outcome, minRatio: opMinRatio)
        }
        guard maxPasses > 0, !pendingIndices.isEmpty else {
            return SIMDBenchDeferredRetrySummary(retriedCount: 0, recoveredCount: 0, executedPasses: 0)
        }

        let requiredPasses = Self.requiredPassingRetries(maxPasses: maxPasses)
        var samplesByIndex = Dictionary(uniqueKeysWithValues: pendingIndices.map { ($0, [entries[$0].outcome]) })
        var passCountsByIndex = Dictionary(uniqueKeysWithValues: pendingIndices.map { ($0, 0) })
        let initialRetriedCount = pendingIndices.count
        var totalRecovered = 0
        var executedPasses = 0

        for pass in 1...maxPasses where !pendingIndices.isEmpty {
            executedPasses = pass
            sleep(cooldownMilliseconds)
            onEvent?(
                .passStarted(
                    pass: pass,
                    maxPasses: maxPasses,
                    pendingCount: pendingIndices.count,
                    cooldownMilliseconds: cooldownMilliseconds
                )
            )

            let remainingPassesAfterThis = maxPasses - pass
            var nextPending: [Int] = []
            var passRecovered = 0

            for index in pendingIndices {
                let entry = entries[index]
                let previous = entry.outcome
                let candidate = rerun(entry.width, entry.operation)
                let status: SIMDBenchDeferredRetryStatus

                if !candidate.parityPassed || !candidate.hasValidTimings {
                    entries[index].outcome = candidate
                    status = !candidate.parityPassed ? .parityFailed : .failed
                } else {
                    var entrySamples = samplesByIndex[index] ?? [previous]
                    entrySamples.append(candidate)
                    samplesByIndex[index] = entrySamples
                    entries[index].outcome = Self.medianOutcome(entrySamples)

                    let opMinRatio = Self.threshold(
                        for: entry.operation, minRatio: minRatio, trivialMinRatio: trivialMinRatio
                    )
                    var passCount = passCountsByIndex[index] ?? 0
                    if SIMDBenchParity.evaluateOutcome(candidate, minRatio: opMinRatio) {
                        passCount += 1
                        passCountsByIndex[index] = passCount
                    }

                    if passCount >= requiredPasses {
                        status = .passed
                        passRecovered += 1
                        totalRecovered += 1
                    } else if passCount + remainingPassesAfterThis >= requiredPasses {
                        status = .retryQueued
                        nextPending.append(index)
                    } else {
                        status = .failed
                    }
                }

                onEvent?(
                    .attemptFinished(
                        SIMDBenchDeferredRetryAttempt(
                            width: entry.width,
                            operation: entry.operation,
                            previous: previous,
                            candidate: candidate,
                            updated: entries[index].outcome,
                            status: status
                        )
                    )
                )
            }

            onEvent?(
                .passFinished(
                    pass: pass,
                    maxPasses: maxPasses,
                    recoveredCount: passRecovered,
                    attemptedCount: pendingIndices.count
                )
            )
            pendingIndices = nextPending
        }

        return SIMDBenchDeferredRetrySummary(
            retriedCount: initialRetriedCount,
            recoveredCount: totalRecovered,
            executedPasses: executedPasses
        )
    }
}
