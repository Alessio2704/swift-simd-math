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

enum SIMDUnaryCoreOp: String, Sendable {
    case exp, exp2, exp10, expm1, log, log2, log10, log1p
    case sin, cos, tan, asin, acos, atan, sinpi, cospi, tanpi
}

enum SIMDUnaryExtendedOp: String, Sendable {
    case abs, cbrt, sign, fract, sinh, cosh, tanh
    case asinh, acosh, atanh, erf, erfc, tgamma, lgamma
}

enum SIMDUnaryBenchPartition: Sendable {
    case core(SIMDUnaryCoreOp)
    case extended(SIMDUnaryExtendedOp)

    init(_ op: SIMDUnaryOperation) {
        switch op {
        case .exp: self = .core(.exp)
        case .exp2: self = .core(.exp2)
        case .exp10: self = .core(.exp10)
        case .expm1: self = .core(.expm1)
        case .log: self = .core(.log)
        case .log2: self = .core(.log2)
        case .log10: self = .core(.log10)
        case .log1p: self = .core(.log1p)
        case .sin: self = .core(.sin)
        case .cos: self = .core(.cos)
        case .tan: self = .core(.tan)
        case .asin: self = .core(.asin)
        case .acos: self = .core(.acos)
        case .atan: self = .core(.atan)
        case .sinpi: self = .core(.sinpi)
        case .cospi: self = .core(.cospi)
        case .tanpi: self = .core(.tanpi)
        case .abs: self = .extended(.abs)
        case .cbrt: self = .extended(.cbrt)
        case .sign: self = .extended(.sign)
        case .fract: self = .extended(.fract)
        case .sinh: self = .extended(.sinh)
        case .cosh: self = .extended(.cosh)
        case .tanh: self = .extended(.tanh)
        case .asinh: self = .extended(.asinh)
        case .acosh: self = .extended(.acosh)
        case .atanh: self = .extended(.atanh)
        case .erf: self = .extended(.erf)
        case .erfc: self = .extended(.erfc)
        case .tgamma: self = .extended(.tgamma)
        case .lgamma: self = .extended(.lgamma)
        }
    }
}
