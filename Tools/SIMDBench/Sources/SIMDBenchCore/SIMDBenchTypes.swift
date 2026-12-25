import Foundation
public import SwiftSIMDMathTestSupport
import _SIMDIEEE754Testing

public enum SIMDBenchMode: String, Sendable {
    case coherent
    case divergent
}

public enum SIMDBaselineKind: String, Sendable {
    case appleSIMD = "Apple"
    case sleef = "SLEEF"
    case neon = "NEON"
    case avx2 = "AVX2"
}

public struct SIMDBenchmarkOutcome: Sendable {
    public let label: String
    public let baseline: SIMDBaselineKind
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
        baseline: SIMDBaselineKind,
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
        minRatio: Double,
        trivialMinRatio: Double = SIMDBenchRunner.defaultTrivialMinRatio
    ) -> Double {
        operation.isHardwareTrivial ? Swift.min(minRatio, trivialMinRatio) : minRatio
    }

    public static func evaluateOutcome(_ outcome: SIMDBenchmarkOutcome, minRatio: Double) -> Bool {
        outcome.parityPassed && outcome.hasValidTimings && outcome.ratio >= minRatio
    }

    public static func evaluateOutcome(
        _ outcome: SIMDBenchmarkOutcome,
        operation: SIMDOperation,
        minRatio: Double,
        trivialMinRatio: Double = SIMDBenchRunner.defaultTrivialMinRatio
    ) -> Bool {
        Self.evaluateOutcome(
            outcome,
            minRatio: Self.effectiveMinRatio(for: operation, minRatio: minRatio, trivialMinRatio: trivialMinRatio)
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

    struct ParityResult {
        let passed: Bool
        let maxInitULP: UInt64
        let maxAccRelDiff: Double
    }

    @inline(never)
    static func buildOutcome(
        label: String,
        baseline: SIMDBaselineKind,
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
