import Foundation
public import SwiftSIMDMathTestSupport
import _SIMDTesting

public enum SIMDBenchMode: String, Sendable, CaseIterable {
    case coherent
    case divergent
}

public enum SIMDBenchComparisonKind: String, Sendable, Equatable, CaseIterable {
    case externalBaseline
    case scalarScaling
}

package enum SIMDBenchEntryStatus: String, Sendable, Equatable, CaseIterable {
    case passed = "PASS"
    case warned = "WARN"
    case retryQueued = "RETRY"
    case failed = "FAIL"
    case parityFailed = "PARITY FAIL"
}

package struct SIMDBenchCLIOptions: Sendable, Equatable {
    package let mode: SIMDBenchMode
    package let minRatio: Double
    package let trivialMinRatio: Double
    package let scalingMinRatio: Double
    package let warnRatio: Double

    package var effectiveTrivialMinRatio: Double {
        Swift.min(minRatio, trivialMinRatio)
    }

    package init(
        mode: SIMDBenchMode = .coherent,
        minRatio: Double = SIMDBenchRunner.defaultMinRatio,
        trivialMinRatio: Double = SIMDBenchRunner.defaultTrivialMinRatio,
        scalingMinRatio: Double = SIMDBenchRunner.defaultScalingMinRatio,
        warnRatio: Double = SIMDBenchRunner.defaultWarnRatio
    ) {
        self.mode = mode
        self.minRatio = minRatio
        self.trivialMinRatio = trivialMinRatio
        self.scalingMinRatio = scalingMinRatio
        self.warnRatio = warnRatio
    }

    package static func parse(arguments: [String]) -> Self {
        let parsedMode: SIMDBenchMode = arguments.contains("--divergent") ? .divergent : .coherent
        var parsedMin = SIMDBenchRunner.defaultMinRatio
        if let idx = arguments.firstIndex(of: "--min-ratio"), idx + 1 < arguments.count,
            let val = Double(arguments[idx + 1])
        {
            parsedMin = val
        }
        var parsedTrivial = SIMDBenchRunner.defaultTrivialMinRatio
        if let idx = arguments.firstIndex(of: "--trivial-min-ratio"), idx + 1 < arguments.count,
            let val = Double(arguments[idx + 1])
        {
            parsedTrivial = val
        }
        var parsedScaling = SIMDBenchRunner.defaultScalingMinRatio
        if let idx = arguments.firstIndex(of: "--scaling-min-ratio"), idx + 1 < arguments.count,
            let val = Double(arguments[idx + 1])
        {
            parsedScaling = val
        }
        var parsedWarn = SIMDBenchRunner.defaultWarnRatio
        if let idx = arguments.firstIndex(of: "--warn-ratio"), idx + 1 < arguments.count,
            let val = Double(arguments[idx + 1])
        {
            parsedWarn = val
        }
        return Self(
            mode: parsedMode,
            minRatio: parsedMin,
            trivialMinRatio: parsedTrivial,
            scalingMinRatio: parsedScaling,
            warnRatio: parsedWarn
        )
    }

    package func makeRetryPolicy(
        maxPasses: Int = SIMDBenchDeferredRetry.defaultMaxPasses,
        cooldownMilliseconds: Int = SIMDBenchDeferredRetry.defaultCooldownMilliseconds
    ) -> SIMDBenchDeferredRetryPolicy {
        SIMDBenchDeferredRetryPolicy(
            minRatio: minRatio,
            trivialMinRatio: trivialMinRatio,
            scalingMinRatio: scalingMinRatio,
            warnRatio: warnRatio,
            maxPasses: maxPasses,
            cooldownMilliseconds: cooldownMilliseconds
        )
    }
}

package struct SIMDBenchRatioStats: Sendable, Equatable {
    package let count: Int
    package let minRatio: Double
    package let maxRatio: Double
    package let geomeanRatio: Double

    package static func compute(from outcomes: [SIMDBenchmarkOutcome]) -> Self? {
        guard !outcomes.isEmpty else { return nil }
        var minObserved = Double.infinity
        var maxObserved = 0.0
        var logSum = 0.0
        for outcome in outcomes {
            minObserved = Swift.min(minObserved, outcome.ratio)
            maxObserved = Swift.max(maxObserved, outcome.ratio)
            logSum += Foundation.log(Swift.max(outcome.ratio, 1.0e-9))
        }
        return Self(
            count: outcomes.count,
            minRatio: minObserved,
            maxRatio: maxObserved,
            geomeanRatio: Foundation.exp(logSum / Double(outcomes.count))
        )
    }
}

package struct SIMDBenchSweepEvaluation: Sendable {
    package let statuses: [SIMDBenchEntryStatus]
    package let passedCount: Int
    package let failed: Bool
    package let externalStats: SIMDBenchRatioStats?
    package let scalingStats: SIMDBenchRatioStats?

    package static func evaluate(
        entries: [SIMDBenchSweepEntry],
        policy: SIMDBenchDeferredRetryPolicy
    ) -> Self {
        var resultStatuses: [SIMDBenchEntryStatus] = []
        resultStatuses.reserveCapacity(entries.count)
        var passCount = 0
        var didFail = false
        var externalOutcomes: [SIMDBenchmarkOutcome] = []
        var scalingOutcomes: [SIMDBenchmarkOutcome] = []

        for entry in entries {
            let status = SIMDBenchParity.finalStatus(for: entry.outcome, operation: entry.operation, policy: policy)
            resultStatuses.append(status)
            switch status {
            case .passed, .warned:
                passCount += 1

            case .failed, .parityFailed, .retryQueued:
                didFail = true
            }
            switch entry.outcome.comparisonKind {
            case .externalBaseline:
                externalOutcomes.append(entry.outcome)

            case .scalarScaling:
                scalingOutcomes.append(entry.outcome)
            }
        }

        return Self(
            statuses: resultStatuses,
            passedCount: passCount,
            failed: didFail,
            externalStats: SIMDBenchRatioStats.compute(from: externalOutcomes),
            scalingStats: SIMDBenchRatioStats.compute(from: scalingOutcomes)
        )
    }
}

public struct SIMDBenchmarkOutcome: Sendable {
    public let label: String
    public let baseline: SIMDPerformanceBaseline
    public let comparisonKind: SIMDBenchComparisonKind
    public let iters: Int
    public let swiftMOps: Double
    public let baselineMOps: Double
    public let ratio: Double
    public let parityPassed: Bool
    public let maxInitULP: UInt64
    public let maxAccRelDiff: Double

    public var hasValidTimings: Bool {
        swiftMOps.isFinite && swiftMOps > 0.0
            && baselineMOps.isFinite && baselineMOps > 0.0
            && ratio.isFinite
    }

    public init(
        label: String,
        baseline: SIMDPerformanceBaseline,
        comparisonKind: SIMDBenchComparisonKind = .externalBaseline,
        iters: Int,
        swiftMOps: Double,
        baselineMOps: Double,
        ratio: Double,
        parityPassed: Bool = true,
        maxInitULP: UInt64 = 0,
        maxAccRelDiff: Double = 0.0
    ) {
        self.label = label
        self.baseline = baseline
        self.comparisonKind = comparisonKind
        self.iters = iters
        self.swiftMOps = swiftMOps
        self.baselineMOps = baselineMOps
        self.ratio = ratio
        self.parityPassed = parityPassed
        self.maxInitULP = maxInitULP
        self.maxAccRelDiff = maxAccRelDiff
    }
}

public enum SIMDBenchParity: Sendable {
    @inline(never)
    public static func verifyVectorParity(
        swift: SIMD8<Double>,
        ref: SIMD8<Double>,
        maxULP: UInt64 = 16,
        laneCount: Int = 8
    ) -> (passed: Bool, maxObservedULP: UInt64) {
        var passed = true
        var maxObservedULP: UInt64 = 0
        for lane in 0..<laneCount {
            let s = swift[lane]
            let r = ref[lane]
            if s.isInfinite, r.isInfinite, s.sign == r.sign {
                continue
            }
            guard s.isFinite, r.isFinite else {
                return (false, UInt64.max)
            }
            let ulp = SIMDIEEE754.ulpDistance(s, r)
            maxObservedULP = Swift.max(maxObservedULP, ulp)
            if ulp > maxULP {
                passed = false
            }
        }
        return (passed, maxObservedULP)
    }

    @inline(never)
    public static func verifyAccumulatorParity(
        swiftAcc: SIMD8<Double>,
        refAcc: SIMD8<Double>,
        maxRelTol: Double = 1.0e-10,
        laneCount: Int = 8
    ) -> (passed: Bool, maxRelDiff: Double) {
        var passed = true
        var maxRelDiff = 0.0
        for lane in 0..<laneCount {
            let sa = swiftAcc[lane]
            let ra = refAcc[lane]
            if sa == ra { continue }
            guard sa.isFinite, ra.isFinite else {
                return (false, Double.infinity)
            }
            let relDiff = Swift.abs(sa - ra) / Swift.max(Swift.abs(ra), 1.0)
            maxRelDiff = Swift.max(maxRelDiff, relDiff)
            if relDiff > maxRelTol {
                passed = false
            }
        }
        return (passed, maxRelDiff)
    }

    public static func effectiveMinRatio(
        for operation: SIMDOperation,
        comparisonKind: SIMDBenchComparisonKind = .externalBaseline,
        minRatio: Double,
        trivialMinRatio: Double = SIMDBenchRunner.defaultTrivialMinRatio,
        scalingMinRatio: Double = SIMDBenchRunner.defaultScalingMinRatio
    ) -> Double {
        if comparisonKind == .scalarScaling {
            return scalingMinRatio
        }
        if operation.isHardwareTrivial {
            return Swift.min(minRatio, trivialMinRatio)
        }
        return minRatio
    }

    public static func evaluateOutcome(_ outcome: SIMDBenchmarkOutcome, minRatio: Double) -> Bool {
        outcome.parityPassed && outcome.hasValidTimings && outcome.ratio >= minRatio
    }

    public static func evaluateOutcome(
        _ outcome: SIMDBenchmarkOutcome,
        operation: SIMDOperation,
        minRatio: Double,
        trivialMinRatio: Double = SIMDBenchRunner.defaultTrivialMinRatio,
        scalingMinRatio: Double = SIMDBenchRunner.defaultScalingMinRatio
    ) -> Bool {
        Self.evaluateOutcome(
            outcome,
            minRatio: Self.effectiveMinRatio(
                for: operation,
                comparisonKind: outcome.comparisonKind,
                minRatio: minRatio,
                trivialMinRatio: trivialMinRatio,
                scalingMinRatio: scalingMinRatio
            )
        )
    }

    public static func isLowHeadroom(
        _ outcome: SIMDBenchmarkOutcome,
        operation: SIMDOperation,
        minRatio: Double,
        warnRatio: Double
    ) -> Bool {
        !operation.isHardwareTrivial
            && Self.evaluateOutcome(outcome, minRatio: minRatio)
            && outcome.ratio < warnRatio
    }

    package static func initialStatus(
        for outcome: SIMDBenchmarkOutcome,
        operation: SIMDOperation,
        policy: SIMDBenchDeferredRetryPolicy
    ) -> SIMDBenchEntryStatus {
        guard outcome.parityPassed else { return .parityFailed }
        let trivialMin = policy.trivialMinRatio ?? policy.minRatio
        let opMin = Self.effectiveMinRatio(
            for: operation,
            comparisonKind: outcome.comparisonKind,
            minRatio: policy.minRatio,
            trivialMinRatio: trivialMin,
            scalingMinRatio: policy.scalingMinRatio
        )
        if !Self.evaluateOutcome(outcome, minRatio: opMin) {
            return policy.maxPasses > 0
                && SIMDBenchDeferredRetry.shouldRetry(outcome, operation: operation, policy: policy)
                ? .retryQueued : .failed
        }
        let isWarn =
            policy.warnRatio.map { warnRatio in
                Self.isLowHeadroom(outcome, operation: operation, minRatio: opMin, warnRatio: warnRatio)
            } == true
        return isWarn ? .warned : .passed
    }

    package static func finalStatus(
        for outcome: SIMDBenchmarkOutcome,
        operation: SIMDOperation,
        policy: SIMDBenchDeferredRetryPolicy
    ) -> SIMDBenchEntryStatus {
        guard outcome.parityPassed else { return .parityFailed }
        let trivialMin = policy.trivialMinRatio ?? policy.minRatio
        let opMin = Self.effectiveMinRatio(
            for: operation,
            comparisonKind: outcome.comparisonKind,
            minRatio: policy.minRatio,
            trivialMinRatio: trivialMin,
            scalingMinRatio: policy.scalingMinRatio
        )
        guard Self.evaluateOutcome(outcome, minRatio: opMin) else { return .failed }
        let isWarn =
            policy.warnRatio.map { warnRatio in
                Self.isLowHeadroom(outcome, operation: operation, minRatio: opMin, warnRatio: warnRatio)
            } == true
        return isWarn ? .warned : .passed
    }

    package struct ParityResult {
        package let passed: Bool
        package let maxInitULP: UInt64
        package let maxAccRelDiff: Double
    }

    @inline(never)
    static func buildOutcome(
        label: String,
        baseline: SIMDPerformanceBaseline,
        comparisonKind: SIMDBenchComparisonKind = .externalBaseline,
        iterations: Int,
        parity: ParityResult,
        timings: (swiftSeconds: Double, baselineSeconds: Double),
        laneCount: Int
    ) -> SIMDBenchmarkOutcome {
        let totalEvals = Double(iterations * laneCount)
        let swiftMOps = (totalEvals / timings.swiftSeconds) / 1.0e6
        let baseMOps = (totalEvals / timings.baselineSeconds) / 1.0e6
        return SIMDBenchmarkOutcome(
            label: label,
            baseline: baseline,
            comparisonKind: comparisonKind,
            iters: iterations,
            swiftMOps: swiftMOps,
            baselineMOps: baseMOps,
            ratio: swiftMOps / baseMOps,
            parityPassed: parity.passed,
            maxInitULP: parity.maxInitULP,
            maxAccRelDiff: parity.maxAccRelDiff
        )
    }
}
