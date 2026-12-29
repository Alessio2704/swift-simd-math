// MARK: - Scalar Double Overloads (Cataloged Operations)

extension SIMDMath {
    // MARK: Unary

    /// Evaluates IEEE-754 `exp(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func exp(_ x: Double) -> Double {
        exp(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `exp2(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func exp2(_ x: Double) -> Double {
        exp2(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `exp10(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func exp10(_ x: Double) -> Double {
        exp10(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `expm1(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func expm1(_ x: Double) -> Double {
        expm1(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `log(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func log(_ x: Double) -> Double {
        log(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `log2(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func log2(_ x: Double) -> Double {
        log2(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `log10(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func log10(_ x: Double) -> Double {
        log10(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `log1p(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func log1p(_ x: Double) -> Double {
        log1p(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `sin(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func sin(_ x: Double) -> Double {
        sin(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `cos(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func cos(_ x: Double) -> Double {
        cos(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `tan(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func tan(_ x: Double) -> Double {
        tan(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `asin(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func asin(_ x: Double) -> Double {
        asin(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `acos(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func acos(_ x: Double) -> Double {
        acos(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `atan(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func atan(_ x: Double) -> Double {
        atan(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `sinpi(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func sinpi(_ x: Double) -> Double {
        sinpi(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `cospi(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func cospi(_ x: Double) -> Double {
        cospi(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `tanpi(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func tanpi(_ x: Double) -> Double {
        tanpi(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `abs(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func abs(_ x: Double) -> Double {
        abs(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `cbrt(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func cbrt(_ x: Double) -> Double {
        cbrt(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `rsqrt(x) = 1 / sqrt(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func rsqrt(_ x: Double) -> Double {
        1.0 / x.squareRoot()
    }

    /// Evaluates `sign(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func sign(_ x: Double) -> Double {
        sign(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates `fract(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func fract(_ x: Double) -> Double {
        fract(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `sinh(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func sinh(_ x: Double) -> Double {
        sinh(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `cosh(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func cosh(_ x: Double) -> Double {
        cosh(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `tanh(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func tanh(_ x: Double) -> Double {
        tanh(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `asinh(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func asinh(_ x: Double) -> Double {
        asinh(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `acosh(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func acosh(_ x: Double) -> Double {
        acosh(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `atanh(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func atanh(_ x: Double) -> Double {
        atanh(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `erf(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func erf(_ x: Double) -> Double {
        erf(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `erfc(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func erfc(_ x: Double) -> Double {
        erfc(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `erfinv(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func erfinv(_ x: Double) -> Double {
        erfinv(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `erfcinv(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func erfcinv(_ x: Double) -> Double {
        erfcinv(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `tgamma(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func tgamma(_ x: Double) -> Double {
        tgamma(SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `lgamma(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func lgamma(_ x: Double) -> Double {
        lgamma(SIMD2<Double>(repeating: x))[0]
    }

    // MARK: Binary

    /// Evaluates IEEE-754 `pow(x, y)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func pow(_ x: Double, _ y: Double) -> Double {
        pow(SIMD2<Double>(repeating: x), SIMD2<Double>(repeating: y))[0]
    }

    /// Evaluates IEEE-754 `atan2(y, x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func atan2(_ y: Double, _ x: Double) -> Double {
        atan2(SIMD2<Double>(repeating: y), SIMD2<Double>(repeating: x))[0]
    }

    /// Evaluates IEEE-754 `hypot(x, y)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func hypot(_ x: Double, _ y: Double) -> Double {
        hypot(SIMD2<Double>(repeating: x), SIMD2<Double>(repeating: y))[0]
    }

    /// Evaluates IEEE-754-2019 NaN-propagating `minimum(a, b)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func min(_ a: Double, _ b: Double) -> Double {
        min(SIMD2<Double>(repeating: a), SIMD2<Double>(repeating: b))[0]
    }

    /// Evaluates IEEE-754-2019 NaN-propagating `maximum(a, b)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func max(_ a: Double, _ b: Double) -> Double {
        max(SIMD2<Double>(repeating: a), SIMD2<Double>(repeating: b))[0]
    }

    /// Evaluates `step(x, edge)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func step(_ x: Double, edge: Double) -> Double {
        step(SIMD2<Double>(repeating: x), edge: SIMD2<Double>(repeating: edge))[0]
    }

    /// Evaluates `lbeta(a, b) = log(B(a, b))` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func lbeta(_ a: Double, _ b: Double) -> Double {
        lbeta(SIMD2<Double>(repeating: a), SIMD2<Double>(repeating: b))[0]
    }

    /// Evaluates regularized lower incomplete gamma `P(shape, x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func regularizedLowerGamma(_ x: Double, shape: Double) -> Double {
        regularizedLowerGamma(SIMD2<Double>(repeating: x), shape: SIMD2<Double>(repeating: shape))[0]
    }

    /// Evaluates regularized upper incomplete gamma `Q(shape, x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func regularizedUpperGamma(_ x: Double, shape: Double) -> Double {
        regularizedUpperGamma(SIMD2<Double>(repeating: x), shape: SIMD2<Double>(repeating: shape))[0]
    }

    /// Evaluates inverse regularized lower incomplete gamma `P^-1(shape, p)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func regularizedLowerGammaInv(_ p: Double, shape: Double) -> Double {
        regularizedLowerGammaInv(SIMD2<Double>(repeating: p), shape: SIMD2<Double>(repeating: shape))[0]
    }

    /// Evaluates inverse regularized upper incomplete gamma `Q^-1(shape, q)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func regularizedUpperGammaInv(_ q: Double, shape: Double) -> Double {
        regularizedUpperGammaInv(SIMD2<Double>(repeating: q), shape: SIMD2<Double>(repeating: shape))[0]
    }

    // MARK: Ternary

    /// Evaluates IEEE-754-2019 NaN-propagating `clamp(x, min, max)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func clamp(_ x: Double, min: Double, max: Double) -> Double {
        clamp(SIMD2<Double>(repeating: x), min: SIMD2<Double>(repeating: min), max: SIMD2<Double>(repeating: max))[0]
    }

    /// Evaluates `mix(a, b, t)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func mix(_ a: Double, _ b: Double, t: Double) -> Double {
        mix(SIMD2<Double>(repeating: a), SIMD2<Double>(repeating: b), t: SIMD2<Double>(repeating: t))[0]
    }

    /// Evaluates `smoothstep(x, edge0, edge1)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func smoothstep(_ x: Double, edge0: Double, edge1: Double) -> Double {
        smoothstep(
            SIMD2<Double>(repeating: x), edge0: SIMD2<Double>(repeating: edge0), edge1: SIMD2<Double>(repeating: edge1)
        )[0]
    }

    /// Evaluates regularized incomplete beta `I_x(a, b)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func regularizedIncompleteBeta(_ x: Double, a: Double, b: Double) -> Double {
        regularizedIncompleteBeta(
            SIMD2<Double>(repeating: x), a: SIMD2<Double>(repeating: a), b: SIMD2<Double>(repeating: b))[0]
    }

    /// Evaluates inverse regularized incomplete beta `I_p^-1(a, b)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func regularizedIncompleteBetaInv(_ p: Double, a: Double, b: Double) -> Double {
        regularizedIncompleteBetaInv(
            SIMD2<Double>(repeating: p), a: SIMD2<Double>(repeating: a), b: SIMD2<Double>(repeating: b))[0]
    }

    // MARK: Dual-Unary

    /// Evaluates IEEE-754 `sincos(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func sincos(_ x: Double) -> (sin: Double, cos: Double) {
        let pair = sincos(SIMD2<Double>(repeating: x))
        return (sin: pair.sin[0], cos: pair.cos[0])
    }

    /// Evaluates IEEE-754 `sincospi(x)` on scalar `Double`.
    @inlinable
    @inline(__always)
    public static func sincospi(_ x: Double) -> (sin: Double, cos: Double) {
        let pair = sincospi(SIMD2<Double>(repeating: x))
        return (sin: pair.sin[0], cos: pair.cos[0])
    }
}
