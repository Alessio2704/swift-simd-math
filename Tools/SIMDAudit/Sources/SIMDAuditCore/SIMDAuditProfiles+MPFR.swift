import CMPFRBridge
package import SwiftSIMDMathTestSupport

// MARK: - GNU MPFR Oracle Bindings (Isolated CMPFRBridge Import, Zero default: Branches)

extension SIMDUnaryOperation {
    package var mpfrOracle: (@Sendable (Double) -> Double)? {
        switch self {
        case .exp: { mpfr_ieee754_exp($0) }
        case .exp2: { mpfr_ieee754_exp2($0) }
        case .exp10: { mpfr_ieee754_exp10($0) }
        case .expm1: { mpfr_ieee754_expm1($0) }
        case .log: { mpfr_ieee754_log($0) }
        case .log2: { mpfr_ieee754_log2($0) }
        case .log10: { mpfr_ieee754_log10($0) }
        case .log1p: { mpfr_ieee754_log1p($0) }
        case .sin: { mpfr_ieee754_sin($0) }
        case .cos: { mpfr_ieee754_cos($0) }
        case .tan: { mpfr_ieee754_tan($0) }
        case .asin: { mpfr_ieee754_asin($0) }
        case .acos: { mpfr_ieee754_acos($0) }
        case .atan: { mpfr_ieee754_atan($0) }
        case .sinpi: { mpfr_ieee754_sinpi($0) }
        case .cospi: { mpfr_ieee754_cospi($0) }
        case .tanpi: { mpfr_ieee754_tanpi($0) }
        case .cbrt: { mpfr_ieee754_cbrt($0) }
        case .rsqrt: { mpfr_ieee754_rsqrt($0) }
        case .sinh: { mpfr_ieee754_sinh($0) }
        case .cosh: { mpfr_ieee754_cosh($0) }
        case .tanh: { mpfr_ieee754_tanh($0) }
        case .asinh: { mpfr_ieee754_asinh($0) }
        case .acosh: { mpfr_ieee754_acosh($0) }
        case .atanh: { mpfr_ieee754_atanh($0) }
        case .erf: { mpfr_ieee754_erf($0) }
        case .erfc: { mpfr_ieee754_erfc($0) }
        case .tgamma: { mpfr_ieee754_tgamma($0) }
        case .lgamma: { mpfr_ieee754_lgamma($0) }
        case .abs, .sign, .fract, .erfinv, .erfcinv: nil
        }
    }
}

extension SIMDBinaryOperation {
    package var mpfrOracle: (@Sendable ((Double, Double)) -> Double)? {
        switch self {
        case .pow:
            { pair in
                if pair.0.isSignalingNaN || pair.1.isSignalingNaN { return .nan }
                return mpfr_ieee754_pow(pair.0, pair.1)
            }

        case .atan2: { mpfr_ieee754_atan2($0.0, $0.1) }

        case .hypot:
            { pair in
                if pair.0.isSignalingNaN || pair.1.isSignalingNaN { return .nan }
                return mpfr_ieee754_hypot(pair.0, pair.1)
            }

        case .min, .max, .step,
            .lbeta, .regularizedLowerGamma, .regularizedUpperGamma,
            .regularizedLowerGammaInv, .regularizedUpperGammaInv:
            nil
        }
    }
}

extension SIMDTernaryOperation {
    package var mpfrOracle: (@Sendable ((Double, Double, Double)) -> Double)? {
        switch self {
        case .clamp, .mix, .smoothstep,
            .regularizedIncompleteBeta, .regularizedIncompleteBetaInv:
            nil
        }
    }
}

extension SIMDDualUnaryOperation {
    package var mpfrOracle: (@Sendable (Double) -> (first: Double, second: Double))? {
        switch self {
        case .sincos:
            { x in
                var sinOut = 0.0
                var cosOut = 0.0
                mpfr_ieee754_sincos(x, &sinOut, &cosOut)
                return (first: sinOut, second: cosOut)
            }

        case .sincospi:
            { x in
                var sinOut = 0.0
                var cosOut = 0.0
                mpfr_ieee754_sincospi(x, &sinOut, &cosOut)
                return (first: sinOut, second: cosOut)
            }
        }
    }
}
