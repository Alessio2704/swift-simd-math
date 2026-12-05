import Foundation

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
