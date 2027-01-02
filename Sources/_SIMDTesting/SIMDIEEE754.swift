// MARK: - IEEE-754 Binary64 Constants, Equivalence, 10-Class Partition & Matchers

/// Namespace for canonical IEEE-754 Binary64 bit patterns, ULP distance, and special-value matchers
/// shared across contracts, specs, tests, and audit tools.
public enum SIMDIEEE754: Sendable {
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

    /// Verifies an actual `Double` against an exact certified IEEE-754 Binary64 reference bit pattern.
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

/// Mutually exclusive, collectively exhaustive 10-class partition of all 2^64 IEEE-754 `Double` bit patterns.
public enum IEEE754Class: String, CaseIterable, Sendable {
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

/// Output value supporting IEEE-754 bit-exact equality where any two `NaN` payloads compare equal.
public protocol IEEE754BitIdentical: Sendable {
    func isBitIdenticalOrBothNaN(to other: Self) -> Bool
}

extension Double: IEEE754BitIdentical {
    public func isBitIdenticalOrBothNaN(to other: Double) -> Bool {
        SIMDIEEE754.bitIdenticalOrBothNaN(self, other)
    }
}

/// Pair of IEEE-754 Binary64 outputs returned by dual-output operations (such as `sincos` and `sincospi`).
public struct DualOutput: IEEE754BitIdentical {
    public let first: Double
    public let second: Double

    public init(first: Double, second: Double) {
        self.first = first
        self.second = second
    }

    public func isBitIdenticalOrBothNaN(to other: Self) -> Bool {
        first.isBitIdenticalOrBothNaN(to: other.first) && second.isBitIdenticalOrBothNaN(to: other.second)
    }
}

/// Semantic IEEE-754 expectation that validates an evaluation output value.
public protocol IEEE754Expectation: Sendable {
    associatedtype Output: IEEE754BitIdentical
    func matches(_ actual: Output) -> Bool
}

/// Semantic IEEE-754 result category avoiding brittle raw bit comparisons on NaN payloads or infinities.
public enum ExpectedIEEE754Result: IEEE754Expectation {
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

/// Paired semantic IEEE-754 expectation matching a `DualOutput`.
public struct DualExpectedIEEE754Result: IEEE754Expectation {
    public let first: ExpectedIEEE754Result
    public let second: ExpectedIEEE754Result

    public init(first: ExpectedIEEE754Result, second: ExpectedIEEE754Result) {
        self.first = first
        self.second = second
    }

    public func matches(_ actual: DualOutput) -> Bool {
        first.matches(actual.first) && second.matches(actual.second)
    }
}

// MARK: - IEEE-754 Binary64 ULP Neighborhood Probes

extension SIMDIEEE754 {
    /// Steps a finite `Double` by `steps` IEEE-754 binary64 ULPs (positive toward `+∞`, negative toward `-∞`).
    /// Non-finite inputs are returned unchanged; stepping past `±greatestFiniteMagnitude` saturates at `±∞`.
    public static func stepULP(_ x: Double, by steps: Int) -> Double {
        guard x.isFinite else { return x }
        var value = x
        if steps > 0 {
            for _ in 0..<steps {
                if !value.isFinite { return value }
                value = value.nextUp
            }
        } else if steps < 0 {
            for _ in 0..<steps.magnitude {
                if !value.isFinite { return value }
                value = value.nextDown
            }
        }
        return value
    }

    /// Returns consecutive finite `Double` values within `±radius` ULPs of `center`.
    public static func denseULPWindow(around center: Double, radius: Int) -> [Double] {
        guard center.isFinite else { return [center] }
        var values: [Double] = [center]
        values.reserveCapacity(radius * 2 + 1)
        var up = center
        var down = center
        for _ in 0..<radius {
            up = up.nextUp
            down = down.nextDown
            if up.isFinite { values.append(up) }
            if down.isFinite { values.append(down) }
        }
        return values
    }

    /// Returns a dense `±denseRadius`-ULP window around `center`, optionally extended with prime-stride probes.
    public static func anchorULPNeighborhood(
        around center: Double,
        denseRadius: Int,
        includePrimeStrides: Bool
    ) -> [Double] {
        var values = Self.denseULPWindow(around: center, radius: denseRadius)
        guard includePrimeStrides, center.isFinite else { return values }

        let maxOrdered = Int64(Double.greatestFiniteMagnitude.bitPattern)
        let centerOrdered: Int64 =
            center < 0.0
            ? -Int64(center.bitPattern & 0x7FFF_FFFF_FFFF_FFFF)
            : Int64(center.bitPattern & 0x7FFF_FFFF_FFFF_FFFF)

        func doubleFromOrdered(_ ord: Int64) -> Double {
            let clamped = Swift.min(Swift.max(ord, -maxOrdered), maxOrdered)
            if clamped < 0 {
                return Double(bitPattern: UInt64(-clamped) | 0x8000_0000_0000_0000)
            }
            return Double(bitPattern: UInt64(clamped))
        }

        for step in stride(from: Int64(93), through: Int64(24_576), by: 61) {
            values.append(doubleFromOrdered(centerOrdered + step))
            values.append(doubleFromOrdered(centerOrdered - step))
        }
        return values
    }
}
