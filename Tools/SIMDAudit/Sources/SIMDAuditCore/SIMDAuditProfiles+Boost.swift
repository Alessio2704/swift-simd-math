import CBoostMPFRBridge
package import SwiftSIMDMathTestSupport

// MARK: - Boost.Math + MPFR Oracle Bindings (Isolated CBoostMPFRBridge Import, Zero default: Branches)

extension SIMDUnaryOperation {
    package var boostOracle: (@Sendable (Double) -> Double)? {
        switch self {
        case .erfinv: { boost_mpfr_erfinv($0) }

        case .exp, .exp2, .exp10, .expm1,
            .log, .log2, .log10, .log1p,
            .sin, .cos, .tan, .asin, .acos, .atan,
            .sinpi, .cospi, .tanpi,
            .abs, .cbrt, .rsqrt, .sign, .fract,
            .sinh, .cosh, .tanh, .asinh, .acosh, .atanh,
            .erf, .erfc, .tgamma, .lgamma:
            nil
        }
    }
}

extension SIMDBinaryOperation {
    package var boostOracle: (@Sendable ((Double, Double)) -> Double)? {
        switch self {
        case .pow, .atan2, .hypot, .min, .max, .step: nil
        }
    }
}

extension SIMDTernaryOperation {
    package var boostOracle: (@Sendable ((Double, Double, Double)) -> Double)? {
        switch self {
        case .clamp, .mix, .smoothstep: nil
        }
    }
}

extension SIMDDualUnaryOperation {
    package var boostOracle: (@Sendable (Double) -> (first: Double, second: Double))? {
        switch self {
        case .sincos, .sincospi: nil
        }
    }
}
