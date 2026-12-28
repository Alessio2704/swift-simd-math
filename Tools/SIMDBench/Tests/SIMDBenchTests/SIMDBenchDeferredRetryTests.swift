import SIMDBenchCore
import SwiftSIMDMathTestSupport
import Testing
import _SIMDTesting

@Suite("SIMDBench Exhaustive CLI, Threshold & Retry Matrix")
struct SIMDBenchDeferredRetryTests {
    @Test("Exhaustive matrix over mode, comparisonKind, complexity, width, CLI thresholds, band, and retry trajectory")
    func verifyExhaustiveCLIRetryAndVerdictMatrix() {
        var testedCells = 0
        for mode in SIMDBenchMode.allCases {
            for profile in ThresholdProfile.allCases {
                let options = SIMDBenchCLIOptions.parse(arguments: profile.arguments(for: mode))
                #expect(options == profile.expectedOptions(for: mode))
                for kind in SIMDBenchComparisonKind.allCases {
                    for complexity in SIMDHardwareComplexity.allCases {
                        for width in SIMDEvaluationWidth.allCases {
                            if width == .scalar, kind == .scalarScaling { continue }
                            testedCells += Self.verifyOperationMatrix(
                                options: options,
                                kind: kind,
                                complexity: complexity,
                                width: width
                            )
                        }
                    }
                }
            }
        }
        #expect(testedCells > 500)
    }

    @Test("Mixed fail, warn, and clean entries share cooldown and preserve untouched outcomes")
    func verifyMixedBatchSharesCooldownAndPreservesUntouchedEntries() {
        var entries = [
            Self.entry(.vector(.lanes2), .unary(.tan), kind: .externalBaseline, ratio: 0.84),
            Self.entry(.vector(.lanes4), .unary(.asinh), kind: .externalBaseline, ratio: 1.01),
            Self.entry(.vector(.lanes8), .unary(.erf), kind: .externalBaseline, ratio: 1.04),
            Self.entry(.vector(.lanes8), .unary(.exp), kind: .externalBaseline, ratio: 1.40)
        ]
        let policy = SIMDBenchCLIOptions.parse(arguments: ["SIMDBench"]).makeRetryPolicy()
        var sleepCalls: [Int] = []
        var statusesByOp: [String: [SIMDBenchEntryStatus]] = [:]
        var tanAttempt = 0
        var asinhAttempt = 0

        let summary = SIMDBenchDeferredRetry.execute(
            entries: &entries,
            policy: policy,
            sleep: { ms in sleepCalls.append(ms) },
            rerun: { _, op in
                switch op {
                case .unary(.tan):
                    tanAttempt += 1
                    return Self.makeOutcome(op, kind: .externalBaseline, ratio: tanAttempt == 1 ? 0.98 : 1.02)

                case .unary(.asinh):
                    asinhAttempt += 1
                    return Self.makeOutcome(op, kind: .externalBaseline, ratio: asinhAttempt == 1 ? 1.20 : 1.25)

                default:
                    return Self.makeOutcome(op, kind: .externalBaseline, ratio: 1.20, parityPassed: false)
                }
            },
            onEvent: { event in
                if case let .attemptFinished(attempt) = event {
                    statusesByOp[attempt.operation.rawValue, default: []].append(attempt.status)
                }
            }
        )

        #expect(summary.retriedCount == 1 && summary.recoveredCount == 1)
        #expect(summary.warnRetriedCount == 2 && summary.warnClearedCount == 1 && summary.executedPasses == 2)
        #expect(sleepCalls == [500, 500])
        #expect(statusesByOp["tan"] == [.retryQueued, .warned])
        #expect(statusesByOp["asinh"] == [.retryQueued, .passed])
        #expect(statusesByOp["erf"] == [.parityFailed])
        #expect(statusesByOp["exp"] == nil && entries[3].outcome.ratio == 1.40)

        let eval = SIMDBenchSweepEvaluation.evaluate(entries: entries, policy: policy)
        #expect(eval.statuses == [.warned, .passed, .parityFailed, .passed])
        #expect(eval.passedCount == 3 && eval.failed)
    }

    @Test("Multi-entry sweep resolves early winner while continuing slower entry across 3 passes")
    func verifyMultiEntryEarlyResolutionAcrossThreePasses() {
        var entries = [
            Self.entry(.vector(.lanes2), .unary(.sin), kind: .scalarScaling, ratio: 0.92),
            Self.entry(.vector(.lanes8), .unary(.cos), kind: .scalarScaling, ratio: 0.90)
        ]
        let policy = SIMDBenchCLIOptions.parse(arguments: ["SIMDBench"]).makeRetryPolicy(
            maxPasses: 3, cooldownMilliseconds: 250
        )
        var sleepCalls: [Int] = []
        var rerunTargets: [String] = []
        var sinAttempts = 0
        var cosAttempts = 0

        let summary = SIMDBenchDeferredRetry.execute(
            entries: &entries,
            policy: policy,
            sleep: { ms in sleepCalls.append(ms) },
            rerun: { width, op in
                rerunTargets.append("\(width.swiftTypeName):\(op.rawValue)")
                if case .unary(.sin) = op {
                    sinAttempts += 1
                    return Self.makeOutcome(op, kind: .scalarScaling, ratio: sinAttempts == 1 ? 1.15 : 1.20)
                }
                cosAttempts += 1
                let ratio = cosAttempts == 1 ? 0.85 : (cosAttempts == 2 ? 1.14 : 1.18)
                return Self.makeOutcome(op, kind: .scalarScaling, ratio: ratio)
            }
        )

        #expect(summary.retriedCount == 2 && summary.recoveredCount == 2 && summary.executedPasses == 3)
        #expect(sleepCalls == [250, 250, 250])
        #expect(
            rerunTargets == [
                "SIMD2<Double>:sin", "SIMD8<Double>:cos",
                "SIMD2<Double>:sin", "SIMD8<Double>:cos",
                "SIMD8<Double>:cos"
            ]
        )
        let eval = SIMDBenchSweepEvaluation.evaluate(entries: entries, policy: policy)
        #expect(eval.statuses == [.passed, .passed] && eval.passedCount == 2 && !eval.failed)
    }
}

// MARK: - Matrix Axes & Types

extension SIMDBenchDeferredRetryTests {
    private enum ThresholdProfile: CaseIterable {
        case defaults
        case belowDefaults
        case aboveDefaults
        case minBelowTrivial
        case collapsedWarnBand

        func arguments(for mode: SIMDBenchMode) -> [String] {
            var args = ["SIMDBench"]
            if mode == .divergent { args.append("--divergent") }
            switch self {
            case .defaults:
                break

            case .belowDefaults:
                args += [
                    "--min-ratio", "0.70", "--trivial-min-ratio", "0.60",
                    "--scaling-min-ratio", "0.85", "--warn-ratio", "0.95"
                ]

            case .aboveDefaults:
                args += [
                    "--min-ratio", "1.05", "--trivial-min-ratio", "0.95",
                    "--scaling-min-ratio", "1.15", "--warn-ratio", "1.30"
                ]

            case .minBelowTrivial:
                args += [
                    "--min-ratio", "0.60", "--trivial-min-ratio", "0.75",
                    "--scaling-min-ratio", "0.95", "--warn-ratio", "1.05"
                ]

            case .collapsedWarnBand:
                args += [
                    "--min-ratio", "1.15", "--trivial-min-ratio", "1.12",
                    "--scaling-min-ratio", "1.20", "--warn-ratio", "1.10"
                ]
            }
            return args
        }

        func expectedOptions(for mode: SIMDBenchMode) -> SIMDBenchCLIOptions {
            switch self {
            case .defaults:
                SIMDBenchCLIOptions(
                    mode: mode, minRatio: 0.90, trivialMinRatio: 0.75, scalingMinRatio: 1.00, warnRatio: 1.10)

            case .belowDefaults:
                SIMDBenchCLIOptions(
                    mode: mode, minRatio: 0.70, trivialMinRatio: 0.60, scalingMinRatio: 0.85, warnRatio: 0.95)

            case .aboveDefaults:
                SIMDBenchCLIOptions(
                    mode: mode, minRatio: 1.05, trivialMinRatio: 0.95, scalingMinRatio: 1.15, warnRatio: 1.30)

            case .minBelowTrivial:
                SIMDBenchCLIOptions(
                    mode: mode, minRatio: 0.60, trivialMinRatio: 0.75, scalingMinRatio: 0.95, warnRatio: 1.05)

            case .collapsedWarnBand:
                SIMDBenchCLIOptions(
                    mode: mode, minRatio: 1.15, trivialMinRatio: 1.12, scalingMinRatio: 1.20, warnRatio: 1.10)
            }
        }
    }

    private enum InitialBand: CaseIterable {
        case cleanPass
        case warnBand
        case belowMin
        case parityFailure
        case invalidTiming
    }

    private enum RetryTrajectory: CaseIterable, Equatable {
        case firstTry
        case laterPass(maxPasses: Int)
        case recoverIntoWarn
        case singleLuckySpikeThenFail
        case persisted(maxPasses: Int)
        case degradeWarnToFail
        case parityRegressionOnRetry
        case invalidTimingOnRetry
        case zeroRetryBudget

        static var allCases: [Self] {
            [
                .firstTry, .laterPass(maxPasses: 2), .laterPass(maxPasses: 3),
                .recoverIntoWarn, .singleLuckySpikeThenFail,
                .persisted(maxPasses: 2), .persisted(maxPasses: 3),
                .degradeWarnToFail, .parityRegressionOnRetry, .invalidTimingOnRetry, .zeroRetryBudget
            ]
        }

        var maxPasses: Int {
            switch self {
            case .firstTry, .recoverIntoWarn, .singleLuckySpikeThenFail,
                .parityRegressionOnRetry, .invalidTimingOnRetry:
                2

            case .degradeWarnToFail:
                3

            case let .laterPass(passes), let .persisted(passes):
                passes

            case .zeroRetryBudget:
                0
            }
        }
    }

    private struct ExpectedVerdict {
        let initialStatus: SIMDBenchEntryStatus
        let shouldRetry: Bool
        let retriedCount: Int
        let recoveredCount: Int
        let warnRetriedCount: Int
        let warnClearedCount: Int
        let executedPasses: Int
        let attemptStatuses: [SIMDBenchEntryStatus]
        let finalStatus: SIMDBenchEntryStatus
        let sweepFailed: Bool
    }
}

// MARK: - Matrix Runner & Oracle Helpers

extension SIMDBenchDeferredRetryTests {
    private static func verifyOperationMatrix(
        options: SIMDBenchCLIOptions,
        kind: SIMDBenchComparisonKind,
        complexity: SIMDHardwareComplexity,
        width: SIMDEvaluationWidth
    ) -> Int {
        let operation: SIMDOperation = complexity == .hardwareTrivial ? .ternary(.clamp) : .unary(.lgamma)
        let opMin = SIMDBenchParity.effectiveMinRatio(
            for: operation,
            comparisonKind: kind,
            minRatio: options.minRatio,
            trivialMinRatio: options.trivialMinRatio,
            scalingMinRatio: options.scalingMinRatio
        )
        let hasWarnBand = complexity == .algorithmic && opMin < options.warnRatio
        var cells = 0

        for band in InitialBand.allCases {
            if band == .warnBand, !hasWarnBand { continue }
            for trajectory in RetryTrajectory.allCases {
                guard let expected = Self.oracle(band: band, trajectory: trajectory, hasWarnBand: hasWarnBand) else {
                    continue
                }
                Self.verifyCell(
                    options: options,
                    operation: operation,
                    kind: kind,
                    width: width,
                    opMin: opMin,
                    band: band,
                    trajectory: trajectory,
                    expected: expected
                )
                cells += 1
            }
        }
        return cells
    }

    private struct PassStartRecord: Equatable {
        let pass: Int
        let maxPasses: Int
        let pending: Int
        let cooldown: Int
    }

    private struct PassFinishRecord: Equatable {
        let pass: Int
        let maxPasses: Int
        let recovered: Int
        let attempted: Int
    }

    private static func verifyCell(
        options: SIMDBenchCLIOptions,
        operation: SIMDOperation,
        kind: SIMDBenchComparisonKind,
        width: SIMDEvaluationWidth,
        opMin: Double,
        band: InitialBand,
        trajectory: RetryTrajectory,
        expected: ExpectedVerdict
    ) {
        let policy = options.makeRetryPolicy(maxPasses: trajectory.maxPasses, cooldownMilliseconds: 100)
        let initialRatio = Self.ratio(for: band, opMin: opMin, warnRatio: options.warnRatio)
        let initialOutcome = Self.makeOutcome(
            operation,
            kind: kind,
            ratio: initialRatio,
            parityPassed: band != .parityFailure,
            validTiming: band != .invalidTiming
        )

        #expect(
            SIMDBenchParity.initialStatus(for: initialOutcome, operation: operation, policy: policy)
                == expected.initialStatus)
        #expect(
            SIMDBenchDeferredRetry.shouldRetry(initialOutcome, operation: operation, policy: policy)
                == expected.shouldRetry)

        var entries = [SIMDBenchSweepEntry(width: width, operation: operation, outcome: initialOutcome)]
        var sleepCalls: [Int] = []
        var attemptCount = 0
        var attemptStatuses: [SIMDBenchEntryStatus] = []
        var passStarts: [PassStartRecord] = []
        var passFinishes: [PassFinishRecord] = []
        var sampleRatios: [Double] = [initialOutcome.ratio]

        let summary = SIMDBenchDeferredRetry.execute(
            entries: &entries,
            policy: policy,
            sleep: { ms in sleepCalls.append(ms) },
            rerun: { _, op in
                attemptCount += 1
                let cand = Self.candidateOutcome(
                    op: op, kind: kind, band: band, trajectory: trajectory,
                    attempt: attemptCount, opMin: opMin, warnRatio: options.warnRatio
                )
                sampleRatios.append(cand.ratio)
                return cand
            },
            onEvent: { event in
                switch event {
                case let .passStarted(pass, maxPasses, pendingCount, cooldownMilliseconds):
                    passStarts.append(
                        PassStartRecord(
                            pass: pass, maxPasses: maxPasses, pending: pendingCount, cooldown: cooldownMilliseconds
                        )
                    )

                case let .attemptFinished(attempt):
                    attemptStatuses.append(attempt.status)

                case let .passFinished(pass, maxPasses, recoveredCount, attemptedCount):
                    passFinishes.append(
                        PassFinishRecord(
                            pass: pass, maxPasses: maxPasses, recovered: recoveredCount, attempted: attemptedCount
                        )
                    )
                }
            }
        )

        #expect(summary.retriedCount == expected.retriedCount)
        #expect(summary.recoveredCount == expected.recoveredCount)
        #expect(summary.warnRetriedCount == expected.warnRetriedCount)
        #expect(summary.warnClearedCount == expected.warnClearedCount)
        #expect(summary.executedPasses == expected.executedPasses)
        #expect(sleepCalls == Array(repeating: 100, count: expected.executedPasses))
        #expect(attemptCount == expected.executedPasses)
        #expect(attemptStatuses == expected.attemptStatuses)
        #expect(passStarts.count == expected.executedPasses)
        #expect(passFinishes.count == expected.executedPasses)
        for idx in 0..<expected.executedPasses {
            let expectedPass = idx + 1
            #expect(
                passStarts[idx]
                    == PassStartRecord(pass: expectedPass, maxPasses: policy.maxPasses, pending: 1, cooldown: 100)
            )
            let resolvedHere =
                expectedPass == expected.executedPasses
                && (expected.recoveredCount == 1 || expected.warnClearedCount == 1)
            #expect(
                passFinishes[idx]
                    == PassFinishRecord(
                        pass: expectedPass, maxPasses: policy.maxPasses, recovered: resolvedHere ? 1 : 0, attempted: 1
                    )
            )
        }
        if expected.finalStatus != .parityFailed, trajectory != .invalidTimingOnRetry, band != .invalidTiming {
            let sorted = sampleRatios.sorted()
            #expect(entries[0].outcome.ratio == sorted[sorted.count / 2])
        }

        let eval = SIMDBenchSweepEvaluation.evaluate(entries: entries, policy: policy)
        #expect(eval.statuses == [expected.finalStatus])
        #expect(eval.failed == expected.sweepFailed)
        #expect(eval.passedCount == (expected.sweepFailed ? 0 : 1))
    }

    private static func ratio(for band: InitialBand, opMin: Double, warnRatio: Double) -> Double {
        switch band {
        case .cleanPass: Swift.max(opMin, warnRatio) + 0.10
        case .warnBand: (opMin + warnRatio) * 0.5
        case .belowMin: opMin - 0.08
        case .parityFailure: opMin - 0.08
        case .invalidTiming: 0.0
        }
    }

    private static func candidateOutcome(
        op: SIMDOperation,
        kind: SIMDBenchComparisonKind,
        band: InitialBand,
        trajectory: RetryTrajectory,
        attempt: Int,
        opMin: Double,
        warnRatio: Double
    ) -> SIMDBenchmarkOutcome {
        let cleanRatio = Swift.max(opMin, warnRatio) + 0.10
        let warnMid = (opMin + warnRatio) * 0.5
        let failRatio = opMin - 0.08

        switch trajectory {
        case .firstTry, .zeroRetryBudget:
            return Self.makeOutcome(op, kind: kind, ratio: cleanRatio)

        case .laterPass(let maxPasses):
            let ratio = (maxPasses == 3 && attempt == 1) ? failRatio : cleanRatio
            return Self.makeOutcome(op, kind: kind, ratio: ratio)

        case .recoverIntoWarn:
            return Self.makeOutcome(op, kind: kind, ratio: warnMid)

        case .singleLuckySpikeThenFail:
            let fallback = band == .warnBand ? warnMid : failRatio
            return Self.makeOutcome(op, kind: kind, ratio: attempt == 1 ? cleanRatio : fallback)

        case .persisted:
            let stayRatio = band == .warnBand ? warnMid : failRatio
            return Self.makeOutcome(op, kind: kind, ratio: stayRatio)

        case .degradeWarnToFail:
            return Self.makeOutcome(op, kind: kind, ratio: failRatio)

        case .parityRegressionOnRetry:
            return Self.makeOutcome(op, kind: kind, ratio: cleanRatio, parityPassed: false)

        case .invalidTimingOnRetry:
            return Self.makeOutcome(op, kind: kind, ratio: 0.0, validTiming: false)
        }
    }

    private static func oracle(
        band: InitialBand,
        trajectory: RetryTrajectory,
        hasWarnBand: Bool
    ) -> ExpectedVerdict? {
        switch band {
        case .cleanPass:
            guard case .firstTry = trajectory else { return nil }
            return ExpectedVerdict(
                initialStatus: .passed, shouldRetry: false, retriedCount: 0, recoveredCount: 0,
                warnRetriedCount: 0, warnClearedCount: 0, executedPasses: 0, attemptStatuses: [],
                finalStatus: .passed, sweepFailed: false
            )

        case .parityFailure:
            guard case .firstTry = trajectory else { return nil }
            return ExpectedVerdict(
                initialStatus: .parityFailed, shouldRetry: false, retriedCount: 0, recoveredCount: 0,
                warnRetriedCount: 0, warnClearedCount: 0, executedPasses: 0, attemptStatuses: [],
                finalStatus: .parityFailed, sweepFailed: true
            )

        case .invalidTiming:
            guard case .firstTry = trajectory else { return nil }
            return ExpectedVerdict(
                initialStatus: .failed, shouldRetry: false, retriedCount: 0, recoveredCount: 0,
                warnRetriedCount: 0, warnClearedCount: 0, executedPasses: 0, attemptStatuses: [],
                finalStatus: .failed, sweepFailed: true
            )

        case .belowMin:
            return Self.belowMinOracle(trajectory: trajectory, hasWarnBand: hasWarnBand)

        case .warnBand:
            return Self.warnBandOracle(trajectory: trajectory)
        }
    }

    private static func belowMinOracle(trajectory: RetryTrajectory, hasWarnBand: Bool) -> ExpectedVerdict? {
        switch trajectory {
        case .firstTry, .degradeWarnToFail:
            return nil

        case .zeroRetryBudget:
            return ExpectedVerdict(
                initialStatus: .failed, shouldRetry: true, retriedCount: 0, recoveredCount: 0,
                warnRetriedCount: 0, warnClearedCount: 0, executedPasses: 0, attemptStatuses: [],
                finalStatus: .failed, sweepFailed: true
            )

        case .laterPass(let maxPasses):
            let statuses: [SIMDBenchEntryStatus] =
                maxPasses == 3 ? [.retryQueued, .retryQueued, .passed] : [.retryQueued, .passed]
            return ExpectedVerdict(
                initialStatus: .retryQueued, shouldRetry: true, retriedCount: 1, recoveredCount: 1,
                warnRetriedCount: 0, warnClearedCount: 0, executedPasses: maxPasses, attemptStatuses: statuses,
                finalStatus: .passed, sweepFailed: false
            )

        case .recoverIntoWarn:
            guard hasWarnBand else { return nil }
            return ExpectedVerdict(
                initialStatus: .retryQueued, shouldRetry: true, retriedCount: 1, recoveredCount: 1,
                warnRetriedCount: 0, warnClearedCount: 0, executedPasses: 2,
                attemptStatuses: [.retryQueued, .warned], finalStatus: .warned, sweepFailed: false
            )

        case .singleLuckySpikeThenFail:
            return ExpectedVerdict(
                initialStatus: .retryQueued, shouldRetry: true, retriedCount: 1, recoveredCount: 0,
                warnRetriedCount: 0, warnClearedCount: 0, executedPasses: 2,
                attemptStatuses: [.retryQueued, .failed], finalStatus: .failed, sweepFailed: true
            )

        case .persisted(let maxPasses):
            let statuses: [SIMDBenchEntryStatus] = maxPasses == 3 ? [.retryQueued, .failed] : [.failed]
            return ExpectedVerdict(
                initialStatus: .retryQueued, shouldRetry: true, retriedCount: 1, recoveredCount: 0,
                warnRetriedCount: 0, warnClearedCount: 0, executedPasses: maxPasses - 1, attemptStatuses: statuses,
                finalStatus: .failed, sweepFailed: true
            )

        case .parityRegressionOnRetry:
            return ExpectedVerdict(
                initialStatus: .retryQueued, shouldRetry: true, retriedCount: 1, recoveredCount: 0,
                warnRetriedCount: 0, warnClearedCount: 0, executedPasses: 1,
                attemptStatuses: [.parityFailed], finalStatus: .parityFailed, sweepFailed: true
            )

        case .invalidTimingOnRetry:
            return ExpectedVerdict(
                initialStatus: .retryQueued, shouldRetry: true, retriedCount: 1, recoveredCount: 0,
                warnRetriedCount: 0, warnClearedCount: 0, executedPasses: 1,
                attemptStatuses: [.failed], finalStatus: .failed, sweepFailed: true
            )
        }
    }

    private static func warnBandOracle(trajectory: RetryTrajectory) -> ExpectedVerdict? {
        switch trajectory {
        case .firstTry, .recoverIntoWarn:
            return nil

        case .zeroRetryBudget:
            return ExpectedVerdict(
                initialStatus: .warned, shouldRetry: true, retriedCount: 0, recoveredCount: 0,
                warnRetriedCount: 0, warnClearedCount: 0, executedPasses: 0, attemptStatuses: [],
                finalStatus: .warned, sweepFailed: false
            )

        case .laterPass(let maxPasses):
            let statuses: [SIMDBenchEntryStatus] =
                maxPasses == 3 ? [.retryQueued, .retryQueued, .passed] : [.retryQueued, .passed]
            return ExpectedVerdict(
                initialStatus: .warned, shouldRetry: true, retriedCount: 0, recoveredCount: 0,
                warnRetriedCount: 1, warnClearedCount: 1, executedPasses: maxPasses, attemptStatuses: statuses,
                finalStatus: .passed, sweepFailed: false
            )

        case .singleLuckySpikeThenFail:
            return ExpectedVerdict(
                initialStatus: .warned, shouldRetry: true, retriedCount: 0, recoveredCount: 0,
                warnRetriedCount: 1, warnClearedCount: 0, executedPasses: 2,
                attemptStatuses: [.retryQueued, .warned], finalStatus: .warned, sweepFailed: false
            )

        case .persisted(let maxPasses):
            let statuses: [SIMDBenchEntryStatus] = maxPasses == 3 ? [.retryQueued, .warned] : [.warned]
            return ExpectedVerdict(
                initialStatus: .warned, shouldRetry: true, retriedCount: 0, recoveredCount: 0,
                warnRetriedCount: 1, warnClearedCount: 0, executedPasses: maxPasses - 1, attemptStatuses: statuses,
                finalStatus: .warned, sweepFailed: false
            )

        case .degradeWarnToFail:
            return ExpectedVerdict(
                initialStatus: .warned, shouldRetry: true, retriedCount: 0, recoveredCount: 0,
                warnRetriedCount: 1, warnClearedCount: 0, executedPasses: 2,
                attemptStatuses: [.retryQueued, .failed], finalStatus: .failed, sweepFailed: true
            )

        case .parityRegressionOnRetry:
            return ExpectedVerdict(
                initialStatus: .warned, shouldRetry: true, retriedCount: 0, recoveredCount: 0,
                warnRetriedCount: 1, warnClearedCount: 0, executedPasses: 1,
                attemptStatuses: [.parityFailed], finalStatus: .parityFailed, sweepFailed: true
            )

        case .invalidTimingOnRetry:
            return ExpectedVerdict(
                initialStatus: .warned, shouldRetry: true, retriedCount: 0, recoveredCount: 0,
                warnRetriedCount: 1, warnClearedCount: 0, executedPasses: 1,
                attemptStatuses: [.failed], finalStatus: .failed, sweepFailed: true
            )
        }
    }

    private static func entry(
        _ width: SIMDEvaluationWidth,
        _ op: SIMDOperation,
        kind: SIMDBenchComparisonKind,
        ratio: Double,
        parityPassed: Bool = true
    ) -> SIMDBenchSweepEntry {
        SIMDBenchSweepEntry(
            width: width,
            operation: op,
            outcome: Self.makeOutcome(op, kind: kind, ratio: ratio, parityPassed: parityPassed)
        )
    }

    private static func makeOutcome(
        _ op: SIMDOperation,
        kind: SIMDBenchComparisonKind,
        ratio: Double,
        parityPassed: Bool = true,
        validTiming: Bool = true
    ) -> SIMDBenchmarkOutcome {
        SIMDBenchmarkOutcome(
            label: op.rawValue,
            baseline: kind == .scalarScaling ? .boostMath : .appleSIMD,
            comparisonKind: kind,
            iters: 100_000,
            swiftMOps: validTiming ? Swift.max(ratio, 0.0) * 100.0 : 0.0,
            baselineMOps: validTiming ? 100.0 : 0.0,
            ratio: validTiming ? ratio : 0.0,
            parityPassed: parityPassed
        )
    }
}

// MARK: - Algorithm Boundary, Budget & CLI Parser Edge-Case Tests

extension SIMDBenchDeferredRetryTests {
    private struct BoundaryCase {
        let ratio: Double
        let evalOK: Bool
        let lowHeadroom: Bool
        let initStatus: SIMDBenchEntryStatus
        let finStatus: SIMDBenchEntryStatus
        let shouldRetry: Bool
    }

    @Test("Exact IEEE-754 boundaries around opMin and warnRatio hold across kinds, complexities, and collapsed bands")
    func verifyExactThresholdBoundaries() {
        for kind in SIMDBenchComparisonKind.allCases {
            for complexity in SIMDHardwareComplexity.allCases {
                let op: SIMDOperation = complexity == .hardwareTrivial ? .ternary(.clamp) : .unary(.lgamma)
                for profile in [ThresholdProfile.defaults, .collapsedWarnBand] {
                    let options = SIMDBenchCLIOptions.parse(arguments: profile.arguments(for: .coherent))
                    let policy = options.makeRetryPolicy()
                    let opMin = SIMDBenchParity.effectiveMinRatio(
                        for: op, comparisonKind: kind,
                        minRatio: options.minRatio, trivialMinRatio: options.trivialMinRatio,
                        scalingMinRatio: options.scalingMinRatio
                    )
                    let warn = options.warnRatio
                    let canWarn = complexity == .algorithmic && opMin < warn

                    let warnPasses = warn >= opMin
                    var cases: [BoundaryCase] = [
                        BoundaryCase(
                            ratio: opMin.nextDown, evalOK: false, lowHeadroom: false,
                            initStatus: .retryQueued, finStatus: .failed, shouldRetry: true
                        ),
                        BoundaryCase(
                            ratio: opMin, evalOK: true, lowHeadroom: canWarn,
                            initStatus: canWarn ? .warned : .passed,
                            finStatus: canWarn ? .warned : .passed, shouldRetry: canWarn
                        ),
                        BoundaryCase(
                            ratio: warn, evalOK: warnPasses, lowHeadroom: false,
                            initStatus: warnPasses ? .passed : .retryQueued,
                            finStatus: warnPasses ? .passed : .failed, shouldRetry: !warnPasses
                        )
                    ]
                    if canWarn {
                        cases.append(
                            BoundaryCase(
                                ratio: warn.nextDown, evalOK: true, lowHeadroom: true,
                                initStatus: .warned, finStatus: .warned, shouldRetry: true
                            )
                        )
                    } else if warn.nextDown < opMin {
                        cases.append(
                            BoundaryCase(
                                ratio: warn.nextDown, evalOK: false, lowHeadroom: false,
                                initStatus: .retryQueued, finStatus: .failed, shouldRetry: true
                            )
                        )
                    }

                    for item in cases {
                        let out = Self.makeOutcome(op, kind: kind, ratio: item.ratio)
                        #expect(SIMDBenchParity.evaluateOutcome(out, minRatio: opMin) == item.evalOK)
                        #expect(
                            SIMDBenchParity.isLowHeadroom(out, operation: op, minRatio: opMin, warnRatio: warn)
                                == item.lowHeadroom
                        )
                        #expect(
                            SIMDBenchParity.initialStatus(for: out, operation: op, policy: policy) == item.initStatus
                        )
                        #expect(SIMDBenchParity.finalStatus(for: out, operation: op, policy: policy) == item.finStatus)
                        #expect(
                            SIMDBenchDeferredRetry.shouldRetry(out, operation: op, policy: policy) == item.shouldRetry
                        )
                    }
                }
            }
        }
    }

    @Test("requiredPassingRetries scales correctly and warnRatio == nil disables warn retries cleanly")
    func verifyRequiredPassingRetriesAndNilWarnPolicy() {
        let expectedRequired: [(Int, Int)] = [(-1, 0), (0, 0), (1, 1), (2, 2), (3, 2), (4, 3), (5, 3), (6, 4)]
        for (maxPasses, expected) in expectedRequired {
            #expect(SIMDBenchDeferredRetry.requiredPassingRetries(maxPasses: maxPasses) == expected)
        }

        // maxPasses = 1 recovers in a single pass
        var singleEntries = [Self.entry(.vector(.lanes8), .unary(.lgamma), kind: .externalBaseline, ratio: 0.85)]
        let singlePolicy = SIMDBenchDeferredRetryPolicy(minRatio: 0.90, maxPasses: 1, cooldownMilliseconds: 0)
        var singleStatuses: [SIMDBenchEntryStatus] = []
        let singleSummary = SIMDBenchDeferredRetry.execute(
            entries: &singleEntries,
            policy: singlePolicy,
            sleep: { _ in () },
            rerun: { _, op in Self.makeOutcome(op, kind: .externalBaseline, ratio: 0.95) },
            onEvent: { event in
                if case let .attemptFinished(attempt) = event { singleStatuses.append(attempt.status) }
            }
        )
        #expect(singleSummary.executedPasses == 1 && singleSummary.recoveredCount == 1)
        #expect(singleStatuses == [.passed])

        // maxPasses = 4 requires 3 passing retries; 1 fail + 1 pass + 1 fail stops fast on pass 3
        var fourEntries = [Self.entry(.vector(.lanes4), .binary(.pow), kind: .externalBaseline, ratio: 0.80)]
        let fourPolicy = SIMDBenchDeferredRetryPolicy(minRatio: 0.90, maxPasses: 4, cooldownMilliseconds: 0)
        var fourStatuses: [SIMDBenchEntryStatus] = []
        var fourAttempt = 0
        let fourSummary = SIMDBenchDeferredRetry.execute(
            entries: &fourEntries,
            policy: fourPolicy,
            sleep: { _ in () },
            rerun: { _, op in
                fourAttempt += 1
                let r = fourAttempt == 2 ? 0.95 : 0.82
                return Self.makeOutcome(op, kind: .externalBaseline, ratio: r)
            },
            onEvent: { event in
                if case let .attemptFinished(attempt) = event { fourStatuses.append(attempt.status) }
            }
        )
        #expect(fourSummary.executedPasses == 3 && fourSummary.recoveredCount == 0)
        #expect(fourStatuses == [.retryQueued, .retryQueued, .failed])

        // warnRatio == nil disables warn retries and marks [min, ...) recovery as .passed
        let nilWarnPolicy = SIMDBenchDeferredRetryPolicy(
            minRatio: 0.90, trivialMinRatio: 0.75, scalingMinRatio: 1.00, warnRatio: nil
        )
        let warnBandOut = Self.makeOutcome(.unary(.lgamma), kind: .externalBaseline, ratio: 1.00)
        #expect(
            SIMDBenchParity.initialStatus(for: warnBandOut, operation: .unary(.lgamma), policy: nilWarnPolicy)
                == .passed)
        #expect(!SIMDBenchDeferredRetry.shouldRetry(warnBandOut, operation: .unary(.lgamma), policy: nilWarnPolicy))

        var recEntries = [Self.entry(.vector(.lanes8), .unary(.lgamma), kind: .externalBaseline, ratio: 0.85)]
        var recStatuses: [SIMDBenchEntryStatus] = []
        let recSummary = SIMDBenchDeferredRetry.execute(
            entries: &recEntries,
            policy: nilWarnPolicy,
            sleep: { _ in () },
            rerun: { _, op in Self.makeOutcome(op, kind: .externalBaseline, ratio: 0.96) },
            onEvent: { event in
                if case let .attemptFinished(attempt) = event { recStatuses.append(attempt.status) }
            }
        )
        #expect(recSummary.recoveredCount == 1 && recSummary.warnRetriedCount == 0)
        #expect(recStatuses == [.retryQueued, .passed])
        #expect(SIMDBenchSweepEvaluation.evaluate(entries: recEntries, policy: nilWarnPolicy).statuses == [.passed])
    }

    @Test("SIMDBenchCLIOptions.parse handles empty, partial, reordered, missing, and non-numeric flags")
    func verifyCLIOptionsPartialAndMalformedArguments() {
        let defaults = SIMDBenchCLIOptions()
        #expect(SIMDBenchCLIOptions.parse(arguments: []) == defaults)
        #expect(SIMDBenchCLIOptions.parse(arguments: ["SIMDBench"]) == defaults)

        #expect(SIMDBenchCLIOptions.parse(arguments: ["SIMDBench", "--divergent"]).mode == .divergent)
        #expect(SIMDBenchCLIOptions.parse(arguments: ["SIMDBench", "--min-ratio", "0.80"]).minRatio == 0.80)
        #expect(
            SIMDBenchCLIOptions.parse(arguments: ["SIMDBench", "--min-ratio", "0.80"]).scalingMinRatio
                == defaults.scalingMinRatio
        )
        #expect(
            SIMDBenchCLIOptions.parse(arguments: ["SIMDBench", "--trivial-min-ratio", "0.65"]).trivialMinRatio == 0.65
        )
        #expect(
            SIMDBenchCLIOptions.parse(arguments: ["SIMDBench", "--scaling-min-ratio", "1.12"]).scalingMinRatio == 1.12
        )
        #expect(SIMDBenchCLIOptions.parse(arguments: ["SIMDBench", "--warn-ratio", "1.25"]).warnRatio == 1.25)

        // Missing values and non-numeric values fall back cleanly to defaults
        #expect(SIMDBenchCLIOptions.parse(arguments: ["SIMDBench", "--min-ratio"]) == defaults)
        #expect(SIMDBenchCLIOptions.parse(arguments: ["SIMDBench", "--warn-ratio"]) == defaults)
        #expect(
            SIMDBenchCLIOptions.parse(
                arguments: ["SIMDBench", "--min-ratio", "abc", "--scaling-min-ratio", "nope"]
            ) == defaults
        )

        // Reordered flags parse identically
        let ordered = SIMDBenchCLIOptions.parse(
            arguments: [
                "SIMDBench", "--divergent", "--min-ratio", "0.85",
                "--trivial-min-ratio", "0.70", "--scaling-min-ratio", "1.05", "--warn-ratio", "1.20"
            ]
        )
        let reordered = SIMDBenchCLIOptions.parse(
            arguments: [
                "SIMDBench", "--warn-ratio", "1.20", "--scaling-min-ratio", "1.05",
                "--divergent", "--trivial-min-ratio", "0.70", "--min-ratio", "0.85"
            ]
        )
        #expect(ordered == reordered)
    }

    @Test("SIMDBenchSweepEvaluation separates externalBaseline and scalarScaling summary stats")
    func verifySeparatedSummaryStatsByComparisonKind() {
        let entries = [
            Self.entry(.vector(.lanes8), .unary(.exp), kind: .externalBaseline, ratio: 1.00),
            Self.entry(.vector(.lanes8), .unary(.log), kind: .externalBaseline, ratio: 4.00),
            Self.entry(.vector(.lanes4), .unary(.erf), kind: .scalarScaling, ratio: 2.00),
            Self.entry(.vector(.lanes8), .unary(.erfc), kind: .scalarScaling, ratio: 8.00)
        ]
        let policy = SIMDBenchCLIOptions().makeRetryPolicy()
        let eval = SIMDBenchSweepEvaluation.evaluate(entries: entries, policy: policy)

        #expect(eval.passedCount == 4 && !eval.failed)
        #expect(eval.externalStats?.count == 2)
        #expect(eval.externalStats?.minRatio == 1.00)
        #expect(eval.externalStats?.maxRatio == 4.00)
        #expect(abs((eval.externalStats?.geomeanRatio ?? 0.0) - 2.00) < 1.0e-12)

        #expect(eval.scalingStats?.count == 2)
        #expect(eval.scalingStats?.minRatio == 2.00)
        #expect(eval.scalingStats?.maxRatio == 8.00)
        #expect(abs((eval.scalingStats?.geomeanRatio ?? 0.0) - 4.00) < 1.0e-12)
    }
}
