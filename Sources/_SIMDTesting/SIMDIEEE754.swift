// MARK: - IEEE-754 Binary64 Constants, Equivalence, 10-Class Partition & Matchers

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

// MARK: - IEEE-754 Special-Value State-Space Partition & Expectations

/// Exhaustive IEEE-754 input class partition (the base 10-class `IEEE754Class` or a spec-mandated refinement).
public protocol IEEE754InputClass: CaseIterable, RawRepresentable, Sendable where RawValue == String {
    var representative: Double { get }
}

/// Mutually exclusive, collectively exhaustive 10-class partition of all 2^64 IEEE-754 `Double` bit patterns.
public enum IEEE754Class: String, IEEE754InputClass {
    case negativeInfinity
    case negativeNormal
    case negativeSubnormal
    case negativeZero
    case positiveZero
    case positiveSubnormal
    case positiveNormal
    case positiveInfinity
    case quietNaN
    case signalingNaN

    public var representative: Double {
        switch self {
        case .negativeInfinity: -.infinity
        case .negativeNormal: -2.5
        case .negativeSubnormal: -Double(bitPattern: 0x0000_0000_0000_0010)
        case .negativeZero: -0.0
        case .positiveZero: 0.0
        case .positiveSubnormal: Double(bitPattern: 0x0000_0000_0000_0010)
        case .positiveNormal: 2.5
        case .positiveInfinity: .infinity
        case .quietNaN: Double(bitPattern: 0x7FF8_0000_0000_0042)
        case .signalingNaN: SIMDIEEE754.canonicalSignalingNaN
        }
    }
}

/// Semantic IEEE-754 result category avoiding brittle raw bit comparisons on NaN payloads or infinities.
public enum ExpectedIEEE754Result: Sendable {
    case exact(Double)
    case finite(Double, maxULP: UInt64)
    case positiveZero
    case negativeZero
    case positiveInfinity
    case negativeInfinity
    case nan
    case signalingNaN
    /// Matches any NaN (quiet or signaling) for intrinsics whose lowering does not quiet `sNaN` on non-ARM64 targets.
    case anyNaN
    case subnormal(Double, maxULP: UInt64)
    case anyFinite
    case anySubnormal

    public static func fromOracle(_ reference: Double, maxULP: UInt64) -> Self {
        if reference.isNaN {
            return reference.isSignalingNaN ? .signalingNaN : .nan
        }
        if reference.isInfinite {
            return reference.sign == .minus ? .negativeInfinity : .positiveInfinity
        }
        if reference == 0.0 {
            return reference.sign == .minus ? .negativeZero : .positiveZero
        }
        if reference.isSubnormal {
            return .subnormal(reference, maxULP: maxULP)
        }
        return maxULP == 0 ? .exact(reference) : .finite(reference, maxULP: maxULP)
    }

    public func matches(_ actual: Double) -> Bool {
        switch self {
        case .exact(let expected):
            if expected == 0.0 {
                return actual == 0.0 && actual.sign == expected.sign
            }
            return actual == expected

        case let .finite(expected, maxULP):
            return actual.isFinite && SIMDIEEE754.ulpDistance(actual, expected) <= maxULP

        case .positiveZero:
            return actual == 0.0 && actual.sign == .plus

        case .negativeZero:
            return actual == 0.0 && actual.sign == .minus

        case .positiveInfinity:
            return actual.isInfinite && actual.sign == .plus

        case .negativeInfinity:
            return actual.isInfinite && actual.sign == .minus

        case .nan:
            return actual.isNaN && !actual.isSignalingNaN

        case .signalingNaN:
            return actual.isSignalingNaN

        case .anyNaN:
            return actual.isNaN

        case let .subnormal(expected, maxULP):
            return actual.isSubnormal && SIMDIEEE754.ulpDistance(actual, expected) <= maxULP

        case .anyFinite:
            return actual.isFinite

        case .anySubnormal:
            return actual.isSubnormal
        }
    }
}
