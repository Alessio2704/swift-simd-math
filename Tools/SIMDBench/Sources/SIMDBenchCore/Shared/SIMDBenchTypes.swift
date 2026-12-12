import Foundation
import SwiftSIMDMathTestSupport

public enum SIMDBenchMode: String, Sendable {
    case coherent
    case divergent
}

public enum SIMDBaselineKind: String, Sendable {
    case appleSIMD = "Apple"
    case sleef = "SLEEF"
    case neon = "NEON"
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
        maxAbsTol: Double = 0.0,
        laneCount: Int = 8
    ) -> (passed: Bool, maxObservedULP: UInt64, maxAbsDiff: Double) {
        var passed = true
        var maxObservedULP: UInt64 = 0
        var maxAbsDiff = 0.0
        for lane in 0..<laneCount {
            let s = swift[lane]
            let r = ref[lane]
            if s.isInfinite, r.isInfinite, s.sign == r.sign {
                continue
            }
            guard s.isFinite, r.isFinite else {
                return (false, UInt64.max, Double.infinity)
            }
            let ulp = ieee754ULPDistance(s, r)
            let absDiff = Swift.abs(s - r)
            maxObservedULP = Swift.max(maxObservedULP, ulp)
            maxAbsDiff = Swift.max(maxAbsDiff, absDiff)
            let withinULP = ulp <= maxULP
            let withinAbs = maxAbsTol > 0.0 && absDiff <= maxAbsTol
            if !withinULP, !withinAbs {
                passed = false
            }
        }
        return (passed, maxObservedULP, maxAbsDiff)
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

    public static func evaluateOutcome(_ outcome: SIMDBenchmarkOutcome, minRatio: Double) -> Bool {
        outcome.parityPassed && outcome.ratio >= minRatio && outcome.swiftMOps > 0.5
    }

    struct ParityVectors {
        let swiftInit: SIMD8<Double>
        let refInit: SIMD8<Double>
        let swiftAcc: SIMD8<Double>
        let refAcc: SIMD8<Double>
    }

    @inline(never)
    static func buildOutcome(
        label: String,
        baseline: SIMDBaselineKind,
        iters: Int,
        vectors: ParityVectors,
        timings: (swiftSec: Double, baseSec: Double),
        maxInitULP: UInt64,
        maxInitAbsTol: Double,
        laneCount: Int = 8
    ) -> SIMDBenchmarkOutcome {
        let initParity = verifyVectorParity(
            swift: vectors.swiftInit,
            ref: vectors.refInit,
            maxULP: maxInitULP,
            maxAbsTol: maxInitAbsTol,
            laneCount: laneCount
        )
        let accParity = verifyAccumulatorParity(
            swiftAcc: vectors.swiftAcc,
            refAcc: vectors.refAcc,
            laneCount: laneCount
        )
        let totalEvals = Double(iters * laneCount)
        let swiftMOps = (totalEvals / timings.swiftSec) / 1.0e6
        let baseMOps = (totalEvals / timings.baseSec) / 1.0e6
        return SIMDBenchmarkOutcome(
            label: label,
            baseline: baseline,
            iters: iters,
            swiftMOps: swiftMOps,
            baselineMOps: baseMOps,
            ratio: swiftMOps / baseMOps,
            parityPassed: initParity.passed && accParity.passed,
            maxInitULP: initParity.maxObservedULP,
            maxAccRelDiff: accParity.maxRelDiff
        )
    }
}
