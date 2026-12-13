// MARK: - IEEE-754 Binary64 Constants, Equivalence & ULP Comparison

/// Namespace for canonical IEEE-754 Binary64 bit patterns, ULP distance, and special-value matchers
/// shared across contracts, specs, tests, and audit tools.
public enum SIMDIEEE754: Sendable {
    public static let canonicalQuietNaNBits: UInt64 = 0x7FF8_0000_0000_0000
    public static let canonicalSignalingNaNBits: UInt64 = 0x7FF0_0000_0000_0001
    public static let canonicalSignalingNaN = Double(bitPattern: Self.canonicalSignalingNaNBits)

    /// Exact IEEE-754 Binary64 ULP distance between two finite `Double` values.
    public static func ulpDistance(_ lhs: Double, _ rhs: Double) -> UInt64 {
        if lhs == rhs {
            return 0
        }
        let lhsBits = lhs.bitPattern
        let rhsBits = rhs.bitPattern
        if (lhsBits >> 63) != (rhsBits >> 63) {
            return (lhsBits & 0x7FFF_FFFF_FFFF_FFFF) &+ (rhsBits & 0x7FFF_FFFF_FFFF_FFFF)
        }
        return lhsBits > rhsBits ? lhsBits - rhsBits : rhsBits - lhsBits
    }

    /// Evaluates IEEE-754 special-value equivalence (`NaN`, signed `±Inf`, signed `±0.0`) and finite ULP distance.
    public static func matchesSpecialOrFinite(
        actual: Double,
        expected: Double
    ) -> (isSpecialMismatch: Bool, ulp: UInt64) {
        if expected.isNaN {
            return (!actual.isNaN, 0)
        }
        if expected.isInfinite {
            return (!(actual.isInfinite && actual.sign == expected.sign), 0)
        }
        if !actual.isFinite {
            return (true, 0)
        }
        if expected == 0.0, actual == 0.0 {
            return (actual.sign != expected.sign, 0)
        }
        return (false, Self.ulpDistance(actual, expected))
    }

    /// Verifies an actual `Double` against an exact MPFR-certified IEEE-754 Binary64 reference bit pattern.
    public static func matchesReference(_ actual: Double, expectedBits: UInt64, maxULP: UInt64) -> Bool {
        let check = Self.matchesSpecialOrFinite(actual: actual, expected: Double(bitPattern: expectedBits))
        return !check.isSpecialMismatch && check.ulp <= maxULP
    }

    /// Returns `true` when both values are `NaN` or have identical IEEE-754 Binary64 bit patterns.
    public static func bitIdenticalOrBothNaN(_ lhs: Double, _ rhs: Double) -> Bool {
        (lhs.isNaN && rhs.isNaN) || lhs.bitPattern == rhs.bitPattern
    }
}
