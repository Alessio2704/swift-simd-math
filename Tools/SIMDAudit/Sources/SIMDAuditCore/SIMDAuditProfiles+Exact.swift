package import SwiftSIMDMathTestSupport

// MARK: - Exact IEEE-754 Oracle Bindings (Zero C Imports, Zero default: Branches)

extension SIMDUnaryOperation {
    package var exactOracle: (@Sendable (Double) -> Double)? {
        switch self {
        case .abs: { SIMDExactReferenceOracles.abs($0) }
        case .sign: { SIMDExactReferenceOracles.sign($0) }
        case .fract: { SIMDExactReferenceOracles.fract($0) }

        case .exp, .exp2, .exp10, .expm1,
            .log, .log2, .log10, .log1p,
            .sin, .cos, .tan, .asin, .acos, .atan,
            .sinpi, .cospi, .tanpi,
            .cbrt, .rsqrt,
            .sinh, .cosh, .tanh, .asinh, .acosh, .atanh,
            .erf, .erfc, .erfinv, .erfcinv, .tgamma, .lgamma:
            nil
        }
    }
}

extension SIMDBinaryOperation {
    package var exactOracle: (@Sendable ((Double, Double)) -> Double)? {
        switch self {
        case .min: { SIMDExactReferenceOracles.ieeeMinimum($0.0, $0.1) }
        case .max: { SIMDExactReferenceOracles.ieeeMaximum($0.0, $0.1) }
        case .step: { SIMDExactReferenceOracles.step($0.0, edge: $0.1) }

        case .pow, .atan2, .hypot,
            .lbeta, .regularizedLowerGamma, .regularizedUpperGamma,
            .regularizedLowerGammaInv, .regularizedUpperGammaInv:
            nil
        }
    }
}

extension SIMDTernaryOperation {
    package var exactOracle: (@Sendable ((Double, Double, Double)) -> Double)? {
        switch self {
        case .clamp: { SIMDExactReferenceOracles.clamp($0.0, min: $0.1, max: $0.2) }
        case .mix: { SIMDExactReferenceOracles.mix($0.0, $0.1, t: $0.2) }
        case .smoothstep: { SIMDExactReferenceOracles.smoothstep($0.0, edge0: $0.1, edge1: $0.2) }
        case .regularizedIncompleteBeta, .regularizedIncompleteBetaInv: nil
        }
    }
}

extension SIMDDualUnaryOperation {
    package var exactOracle: (@Sendable (Double) -> (first: Double, second: Double))? {
        switch self {
        case .sincos, .sincospi: nil
        }
    }
}
