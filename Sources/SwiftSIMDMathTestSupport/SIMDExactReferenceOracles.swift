// MARK: - Exact IEEE-754-2019 Min / Max Reference Oracles

/// Pure-Swift IEEE-754-2019 `min`/`max` reference specifications (NaN-ignoring `minNum`/`maxNum`
/// and NaN-propagating `minimum`/`maximum` with signed-zero rules) not defined by GNU MPFR.
public enum SIMDExactReferenceOracles: Sendable {
    /// Strict IEEE-754-2019 `minimumNumber(a, b)` matching ARM64 `fminnm` with signaling NaN propagation.
    public static func ieeeMinimumNumber(_ a: Double, _ b: Double) -> Double {
        if a.isSignalingNaN || b.isSignalingNaN { return .nan }
        if a == 0.0, b == 0.0 { return (a.sign == .minus || b.sign == .minus) ? -0.0 : 0.0 }
        return Double.minimum(a, b)
    }

    /// Strict IEEE-754-2019 `maximumNumber(a, b)` matching ARM64 `fmaxnm` with signaling NaN propagation.
    public static func ieeeMaximumNumber(_ a: Double, _ b: Double) -> Double {
        if a.isSignalingNaN || b.isSignalingNaN { return .nan }
        if a == 0.0, b == 0.0 { return (a.sign == .plus || b.sign == .plus) ? 0.0 : -0.0 }
        return Double.maximum(a, b)
    }

    /// Strict IEEE-754-2019 `minimum(a, b)` matching ARM64 `fmin` (NaN-propagating).
    public static func ieeeMinimum(_ a: Double, _ b: Double) -> Double {
        if a.isNaN || b.isNaN { return .nan }
        if a == 0.0, b == 0.0 { return (a.sign == .minus || b.sign == .minus) ? -0.0 : 0.0 }
        return a < b ? a : b
    }

    /// Strict IEEE-754-2019 `maximum(a, b)` matching ARM64 `fmax` (NaN-propagating).
    public static func ieeeMaximum(_ a: Double, _ b: Double) -> Double {
        if a.isNaN || b.isNaN { return .nan }
        if a == 0.0, b == 0.0 { return (a.sign == .plus || b.sign == .plus) ? 0.0 : -0.0 }
        return a > b ? a : b
    }

    /// Exact IEEE-754-2019 §5.5.1 `abs(x)` clearing the sign bit without quieting signaling NaNs.
    public static func abs(_ x: Double) -> Double {
        Double(bitPattern: x.bitPattern & 0x7FFF_FFFF_FFFF_FFFF)
    }

    /// Branchless `sign(x)`: `-1.0` for `x < 0`, `+1.0` for `x > 0`, and `+0.0` for `±0.0` or `NaN`.
    public static func sign(_ x: Double) -> Double {
        if x < 0.0 { return -1.0 }
        if x > 0.0 { return 1.0 }
        return 0.0
    }

    /// Fractional part clamped strictly to `[0, 1)` matching `SIMDMath.fract`.
    public static func fract(_ x: Double) -> Double {
        Self.ieeeMinimumNumber(x - x.rounded(.down), 0x1.FFFF_FFFF_FFFF_Fp-1)
    }

    /// Heaviside step function returning `0.0` if `x < edge`, else `1.0`.
    public static func step(_ x: Double, edge: Double) -> Double {
        x < edge ? 0.0 : 1.0
    }

    /// NaN-ignoring `clamp(x, min: lower, max: upper)`.
    public static func clamp(_ x: Double, min lower: Double, max upper: Double) -> Double {
        Self.ieeeMinimumNumber(Self.ieeeMaximumNumber(x, lower), upper)
    }

    /// NaN-propagating `clampPropagating(x, min: lower, max: upper)`.
    public static func clampPropagating(_ x: Double, min lower: Double, max upper: Double) -> Double {
        Self.ieeeMinimum(Self.ieeeMaximum(x, lower), upper)
    }

    /// Fused linear interpolation `a + t * (b - a)`.
    public static func mix(_ a: Double, _ b: Double, t: Double) -> Double {
        a.addingProduct(t, b - a)
    }

    /// Cubic Hermite `smoothstep` matching `SIMDMath.smoothstep`.
    public static func smoothstep(_ x: Double, edge0: Double, edge1: Double) -> Double {
        let u = Self.clamp((x - edge0) / (edge1 - edge0), min: 0.0, max: 1.0)
        return u * u * 3.0.addingProduct(-2.0, u)
    }
}
