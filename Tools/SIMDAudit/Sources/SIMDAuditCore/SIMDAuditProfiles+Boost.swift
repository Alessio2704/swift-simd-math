import CBoostMPFRBridge
package import SwiftSIMDMathTestSupport

// MARK: - Boost.Math + MPFR Oracle Bindings (Isolated CBoostMPFRBridge Import, Zero default: Branches)

extension SIMDUnaryOperation {
    package var boostOracle: (@Sendable (Double) -> Double)? {
        switch self {
        case .erfinv: { boost_mpfr_erfinv($0) }
        case .erfcinv: { boost_mpfr_erfcinv($0) }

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
        case .lbeta: { boost_mpfr_lbeta($0.0, $0.1) }
        case .regularizedLowerGamma: { boost_mpfr_gamma_p($0.0, $0.1) }
        case .regularizedUpperGamma: { boost_mpfr_gamma_q($0.0, $0.1) }
        case .regularizedLowerGammaInv: { boost_mpfr_gamma_p_inv($0.0, $0.1) }
        case .regularizedUpperGammaInv: { boost_mpfr_gamma_q_inv($0.0, $0.1) }
        case .pow, .atan2, .hypot, .min, .max, .step: nil
        }
    }
}

extension SIMDTernaryOperation {
    package var boostOracle: (@Sendable ((Double, Double, Double)) -> Double)? {
        switch self {
        case .regularizedIncompleteBeta: { boost_mpfr_ibeta($0.0, $0.1, $0.2) }
        case .regularizedIncompleteBetaInv: { boost_mpfr_ibeta_inv($0.0, $0.1, $0.2) }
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
