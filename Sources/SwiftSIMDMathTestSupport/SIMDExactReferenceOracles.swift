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
}
