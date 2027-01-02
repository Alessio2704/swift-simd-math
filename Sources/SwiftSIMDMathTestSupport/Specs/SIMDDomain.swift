public import _SIMDTesting

// MARK: - Domain Contracts & Arity-Typed Value Types

/// Unified contract for scalar, binary, and ternary parameter domains.
public protocol SIMDDomainContract: Sendable {
    associatedtype Input: Sendable
    func contains(_ input: Input) -> Bool
    /// Deduplicated IEEE-754 class representatives combined with domain boundary/pole probes.
    var ieee754ProbeInputs: [Input] { get }
}

/// Pair of scalar parameter domains matching `BinaryInput`.
public struct BinaryDomain: SIMDDomainContract, Equatable {
    public let a: SIMDScalarDomain
    public let b: SIMDScalarDomain

    public init(_ a: SIMDScalarDomain, _ b: SIMDScalarDomain) {
        self.a = a
        self.b = b
    }

    public var axes: [SIMDScalarDomain] { [a, b] }

    public func contains(_ input: BinaryInput) -> Bool {
        a.contains(input.a) && b.contains(input.b)
    }

    public var ieee754ProbeInputs: [BinaryInput] {
        let aValues = a.ieee754ProbeInputs
        let bValues = b.ieee754ProbeInputs
        var out: [BinaryInput] = []
        out.reserveCapacity(aValues.count * bValues.count)
        for x in aValues {
            for y in bValues {
                out.append(BinaryInput(a: x, b: y))
            }
        }
        return out
    }
}

/// Triple of scalar parameter domains matching `TernaryInput`.
public struct TernaryDomain: SIMDDomainContract, Equatable {
    public let a: SIMDScalarDomain
    public let b: SIMDScalarDomain
    public let c: SIMDScalarDomain

    public init(_ a: SIMDScalarDomain, _ b: SIMDScalarDomain, _ c: SIMDScalarDomain) {
        self.a = a
        self.b = b
        self.c = c
    }

    public var axes: [SIMDScalarDomain] { [a, b, c] }

    public func contains(_ input: TernaryInput) -> Bool {
        a.contains(input.a) && b.contains(input.b) && c.contains(input.c)
    }

    public var ieee754ProbeInputs: [TernaryInput] {
        let base = IEEE754Class.allCases.map(\.representative)
        var seen = Set<String>()
        var out: [TernaryInput] = []
        func append(_ x: Double, _ lo: Double, _ hi: Double) {
            if seen.insert("\(x.bitPattern):\(lo.bitPattern):\(hi.bitPattern)").inserted {
                out.append(TernaryInput(a: x, b: lo, c: hi))
            }
        }
        for x in base {
            for lo in base {
                for hi in base { append(x, lo, hi) }
            }
        }
        for x in a.ieee754BoundaryAndPoleProbes {
            for lo in base {
                for hi in base { append(x, lo, hi) }
            }
        }
        for lo in b.ieee754BoundaryAndPoleProbes {
            for x in base {
                for hi in base { append(x, lo, hi) }
            }
        }
        for hi in c.ieee754BoundaryAndPoleProbes {
            for x in base {
                for lo in base { append(x, lo, hi) }
            }
        }
        return out
    }
}

// MARK: - Codomain Contracts & Arity-Typed Value Types

/// Unified contract for scalar and dual-output mathematical codomains.
public protocol SIMDCodomainContract: Sendable {
    associatedtype Output: Sendable
    func contains(_ output: Output) -> Bool
}

/// Paired codomain contract matching `DualOutput`.
public struct DualCodomain: SIMDCodomainContract {
    public let first: SIMDCodomain
    public let second: SIMDCodomain

    public init(first: SIMDCodomain, second: SIMDCodomain) {
        self.first = first
        self.second = second
    }

    public func contains(_ output: DualOutput) -> Bool {
        first.contains(output.first) && second.contains(output.second)
    }
}

/// Mathematical codomain contract of an operation (accepts `NaN` for out-of-domain inputs).
public enum SIMDCodomain: SIMDCodomainContract {
    case unbounded
    case nonNegative
    case atLeast(Double)
    case closed(ClosedRange<Double>)
    case halfOpenUpper(low: Double, high: Double)
    case discreteSet([Double])

    public func contains(_ y: Double) -> Bool {
        if y.isNaN { return true }
        return switch self {
        case .unbounded: true
        case .nonNegative: y >= 0.0
        case .atLeast(let low): y >= low
        case .closed(let range): y >= range.lowerBound && y <= range.upperBound
        case let .halfOpenUpper(low, high): y >= low && y < high
        case .discreteSet(let values): values.contains(y)
        }
    }
}

// MARK: - Typed Scalar Parameter Domains

/// Mathematical domain of a scalar `Double` parameter across all operation arities.
///
/// Drives automatic IEEE-754 boundary/pole probes (`ieee754BoundaryAndPoleProbes`),
/// strictly in-domain points of interest (`inDomainPointsOfInterest`), multi-decade audit sampling,
/// and `SIMDBench` coherent/divergent tables.
public enum SIMDScalarDomain: String, Sendable, CaseIterable, SIMDDomainContract {
    public var axes: [Self] { [self] }

    public var ieee754ProbeInputs: [Double] {
        var seen = Set<UInt64>()
        var out: [Double] = []
        let combined = IEEE754Class.allCases.map(\.representative) + ieee754BoundaryAndPoleProbes
        out.reserveCapacity(combined.count)
        for value in combined where seen.insert(value.bitPattern).inserted {
            out.append(value)
        }
        return out
    }

    /// All finite `Double` values `(-∞, +∞)`.
    case allFinite
    /// All finite `Double` values, plus extra IEEE-754 probes at integer/half-integer parity and extreme
    /// magnitudes (`±0.5, ±1, ±2, ±3, ±1e200`) for `pow` base/exponent edge cases.
    case powerOperand
    /// Strictly positive finite reals `(0, +∞)`.
    case positive
    /// Non-negative finite reals `[0, +∞)`.
    case nonNegative
    /// Finite reals strictly greater than `-1`, `(-1, +∞)` (e.g., `log1p`).
    case greaterThanMinusOne
    /// Closed signed unit interval `[-1, 1]` (e.g., `asin`, `acos`).
    case unitClosed
    /// Open signed unit interval `(-1, 1)` (e.g., `atanh`, `erfinv`).
    case unitOpen
    /// Closed probability interval `[0, 1]` (e.g., `lerp`, `regularizedIncompleteBeta`).
    case probabilityClosed
    /// Open probability interval `(0, 1)` (e.g., inverse incomplete gamma/beta).
    case probabilityOpen
    /// Open interval `(0, 2)` matching the codomain of `erfc` (used by `erfcinv`).
    case zeroToTwoOpen
    /// Finite reals `>= 1`, `[1, +∞)` (e.g., `acosh`).
    case atLeastOne
    /// All finite reals except non-positive integers `0, -1, -2, ...` (poles of `tgamma` / `lgamma`).
    case nonPoleReal
    /// All finite reals except half-integers `k + 0.5` for integer `k` (poles of `tanPi`).
    case nonHalfIntegerReal

    public func contains(_ x: Double) -> Bool {
        guard x.isFinite else { return false }
        return switch self {
        case .allFinite, .powerOperand: true
        case .positive: x > 0.0
        case .nonNegative: x >= 0.0
        case .greaterThanMinusOne: x > -1.0
        case .unitClosed: x >= -1.0 && x <= 1.0
        case .unitOpen: x > -1.0 && x < 1.0
        case .probabilityClosed: x >= 0.0 && x <= 1.0
        case .probabilityOpen: x > 0.0 && x < 1.0
        case .zeroToTwoOpen: x > 0.0 && x < 2.0
        case .atLeastOne: x >= 1.0
        case .nonPoleReal: x > 0.0 || x != x.rounded(.down)

        case .nonHalfIntegerReal:
            !x.isInfinite && Swift.abs(x - (x - 0.5).rounded(.toNearestOrAwayFromZero) - 0.5) != 0.0
        }
    }

    /// Domain-specific boundary, out-of-domain, and pole probes appended to `IEEE754Class.allCases`
    /// whenever `±2.5` does not exercise interior/boundary transitions.
    public var ieee754BoundaryAndPoleProbes: [Double] {
        switch self {
        case .allFinite, .positive, .nonNegative:
            []

        case .powerOperand:
            [-1e200, -3.0, -2.0, -1.0, -0.5, 0.5, 1.0, 2.0, 3.0, 1e200]

        case .greaterThanMinusOne:
            [(-1.0).nextDown, -1.0, (-1.0).nextUp, -0.5]

        case .unitClosed, .unitOpen:
            [(-1.0).nextDown, -1.0, (-1.0).nextUp, -0.5, 0.5, Double(1.0).nextDown, 1.0, Double(1.0).nextUp]

        case .probabilityClosed, .probabilityOpen:
            [
                -Double.leastNonzeroMagnitude, 0.0, Double.leastNonzeroMagnitude, 0.5, Double(1.0).nextDown, 1.0,
                Double(1.0).nextUp
            ]

        case .zeroToTwoOpen:
            [
                -Double.leastNonzeroMagnitude, 0.0, Double.leastNonzeroMagnitude,
                0.5, 1.0, 1.5, Double(2.0).nextDown, 2.0, Double(2.0).nextUp
            ]

        case .atLeastOne:
            [0.5, Double(1.0).nextDown, 1.0, Double(1.0).nextUp]

        case .nonPoleReal:
            [-10.0, -3.0, -2.0, -1.0, -0.5, 0.5]

        case .nonHalfIntegerReal:
            [-1.5, -1.0, -0.5, 0.25, 0.5, 1.0, 1.5]
        }
    }

    /// Strictly interior finite value guaranteed to satisfy `contains(safeInteriorPoint)`.
    public var safeInteriorPoint: Double {
        switch self {
        case .allFinite, .powerOperand, .positive, .nonNegative, .greaterThanMinusOne,
            .unitClosed, .unitOpen, .probabilityClosed, .probabilityOpen,
            .zeroToTwoOpen, .nonPoleReal:
            0.5

        case .atLeastOne:
            1.5

        case .nonHalfIntegerReal:
            0.25
        }
    }

    /// Strictly in-domain finite points of interest where floating-point or mathematical transitions occur
    /// (subnormals, boundaries, cancellation/rounding edges).
    public var inDomainPointsOfInterest: [Double] {
        switch self {
        case .allFinite, .powerOperand:
            [
                -Double.greatestFiniteMagnitude, -Double.leastNormalMagnitude,
                -Double.leastNonzeroMagnitude, -0.0, 0.0,
                Double.leastNonzeroMagnitude, Double.leastNormalMagnitude,
                0.5, 1.0, Double.greatestFiniteMagnitude
            ]

        case .positive:
            [
                Double.leastNonzeroMagnitude, Double.leastNormalMagnitude,
                0.5, Double(1.0).nextDown, 1.0, Double(1.0).nextUp, 2.0, Double.greatestFiniteMagnitude
            ]

        case .nonNegative:
            [
                0.0, Double.leastNonzeroMagnitude, Double.leastNormalMagnitude,
                0.5, 1.0, Double.greatestFiniteMagnitude
            ]

        case .greaterThanMinusOne:
            [
                (-1.0).nextUp, -0.5, -Double.leastNonzeroMagnitude, -0.0, 0.0,
                Double.leastNonzeroMagnitude, 0.5, 1.0, Double.greatestFiniteMagnitude
            ]

        case .unitClosed:
            [-1.0, (-1.0).nextUp, -0.5, -0.0, 0.0, 0.5, Double(1.0).nextDown, 1.0]

        case .unitOpen:
            [(-1.0).nextUp, -0.5, -Double.leastNonzeroMagnitude, -0.0, 0.0, 0.5, Double(1.0).nextDown]

        case .probabilityClosed:
            [0.0, Double.leastNonzeroMagnitude, Double.leastNormalMagnitude, 0.5, Double(1.0).nextDown, 1.0]

        case .probabilityOpen:
            [
                Double.leastNonzeroMagnitude, Double.leastNormalMagnitude, 1.0e-100, 1.0e-15, 1.0e-6,
                0.25, 0.5, 0.75, 1.0 - 1.0e-6, 1.0 - 1.0e-15, Double(1.0).nextDown
            ]

        case .zeroToTwoOpen:
            [
                Double.leastNonzeroMagnitude, Double.leastNormalMagnitude,
                Double(0.5).nextDown, 0.5, Double(0.5).nextUp,
                Double(1.0).nextDown, 1.0, Double(1.0).nextUp,
                Double(1.5).nextDown, 1.5, Double(1.5).nextUp, Double(2.0).nextDown
            ]

        case .atLeastOne:
            [1.0, Double(1.0).nextUp, 1.5, 2.0, Double.greatestFiniteMagnitude]

        case .nonPoleReal:
            [
                -10.5, -2.5, -1.5, -0.5, -Double.leastNonzeroMagnitude,
                Double.leastNonzeroMagnitude, Double.leastNormalMagnitude,
                0.5, 1.0, 1.5, 2.0, 10.0
            ]

        case .nonHalfIntegerReal:
            [
                -0x1.0p53, -0x1.0p52 - 1.0, -0x1.0p52,
                -2.25, -1.25, -1.0, -0.25, -Double.leastNonzeroMagnitude, -0.0, 0.0,
                Double.leastNonzeroMagnitude, 0.25, 1.0, 1.25, 2.25,
                0x1.0p52, 0x1.0p52 + 1.0, 0x1.0p53
            ]
        }
    }
}

// MARK: - Benchmark Lane Sampling

/// Named input region for divergent `SIMDBench` lane scheduling on domains without explicit cold regimes.
public struct SIMDBenchmarkStratum: Sendable {
    public let name: String
    public let sample: @Sendable (inout DeterministicSplitMix64) -> Double

    init(_ name: String, sample: @escaping @Sendable (inout DeterministicSplitMix64) -> Double) {
        self.name = name
        self.sample = sample
    }
}

extension SIMDScalarDomain {
    /// Draws a single fast-path lane value for `SIMDBench` coherent benchmarks.
    ///
    /// Spreads lanes `0..<8` smoothly across `coherentBenchmarkRange` with slight jitter so all
    /// lanes in a SIMD vector stay on the same fast branch.
    public func sampleCoherentBenchmarkLane(
        lane: Int,
        rng: inout DeterministicSplitMix64
    ) -> Double {
        let t = (Double(lane & 7) + 0.5) / 8.0
        let jitter = (rng.nextUnitDouble() - 0.5) * 0.05
        let u = Swift.min(Swift.max(t + jitter, 0.02), 0.98)
        let range = self.coherentBenchmarkRange
        let raw = range.lowerBound + (range.upperBound - range.lowerBound) * u
        return self.avoidPoleIfNeeded(raw)
    }

    /// Per-domain named input regions for `SIMDBench` divergent lane scheduling on operations
    /// without explicit finite cold regimes. Every emitted sample is guaranteed pole-safe.
    public var divergentBenchmarkStrata: [SIMDBenchmarkStratum] {
        switch self {
        case .nonPoleReal, .nonHalfIntegerReal:
            self.rawDivergentBenchmarkStrata.map { stratum in
                SIMDBenchmarkStratum(stratum.name) { rng in
                    self.avoidPoleIfNeeded(stratum.sample(&rng))
                }
            }

        default:
            self.rawDivergentBenchmarkStrata
        }
    }

    private var coherentBenchmarkRange: ClosedRange<Double> {
        switch self {
        case .allFinite, .powerOperand: -6.0...6.0
        case .positive: 0.1...12.1
        case .nonNegative: 0.05...12.05
        case .greaterThanMinusOne: -0.75...5.25
        case .unitClosed, .unitOpen: -0.92...0.92
        case .probabilityClosed, .probabilityOpen: 0.04...0.96
        case .zeroToTwoOpen: 0.1...1.9
        case .atLeastOne: 1.05...11.05
        case .nonPoleReal: 0.35...10.35
        case .nonHalfIntegerReal: -3.1...3.1
        }
    }

    private static func randomSign(_ rng: inout DeterministicSplitMix64) -> Double {
        (rng.nextUInt64() & 1) == 0 ? 1.0 : -1.0
    }

    private var rawDivergentBenchmarkStrata: [SIMDBenchmarkStratum] {
        switch self {
        case .allFinite, .powerOperand:
            [
                SIMDBenchmarkStratum("nearZero(|x|<=0.25)") { rng in
                    Self.randomSign(&rng) * rng.nextUnitDouble() * 0.25
                },
                SIMDBenchmarkStratum("small(|x|<=4)") { rng in
                    Self.randomSign(&rng) * rng.nextUnitDouble() * 4.0
                },
                SIMDBenchmarkStratum("medium(|x|<=25)") { rng in
                    Self.randomSign(&rng) * rng.nextUnitDouble() * 25.0
                },
                SIMDBenchmarkStratum("large(|x|<=100)") { rng in
                    Self.randomSign(&rng) * rng.nextUnitDouble() * 100.0
                }
            ]

        case .positive, .nonNegative:
            [
                SIMDBenchmarkStratum("subnormal") { rng in
                    rng.nextFiniteDouble(exponent: -1023 - Int(rng.nextUInt64() % 50))
                },
                SIMDBenchmarkStratum("tiny(2^-40..0.5)") { rng in
                    rng.nextExponentDouble(minExp: -40, maxExp: -1, signed: false)
                },
                SIMDBenchmarkStratum("ordinary(0.25..12.25)") { rng in
                    0.25 + rng.nextUnitDouble() * 12.0
                },
                SIMDBenchmarkStratum("large(2^4..2^120)") { rng in
                    rng.nextExponentDouble(minExp: 4, maxExp: 120, signed: false)
                }
            ]

        case .greaterThanMinusOne:
            [
                SIMDBenchmarkStratum("nearMinusOne") { rng in -0.999 + rng.nextUnitDouble() * 0.5 },
                SIMDBenchmarkStratum("nearZero") { rng in -0.25 + rng.nextUnitDouble() * 0.5 },
                SIMDBenchmarkStratum("moderate(0.5..10.5)") { rng in 0.5 + rng.nextUnitDouble() * 10.0 },
                SIMDBenchmarkStratum("large(2^4..2^60)") { rng in
                    rng.nextExponentDouble(minExp: 4, maxExp: 60, signed: false)
                }
            ]

        case .unitClosed, .unitOpen, .probabilityClosed, .probabilityOpen, .zeroToTwoOpen:
            self.boundedDivergentBenchmarkStrata

        case .atLeastOne:
            [
                SIMDBenchmarkStratum("nearOne") { rng in
                    1.0 + rng.nextExponentDouble(minExp: -30, maxExp: -2, signed: false)
                },
                SIMDBenchmarkStratum("small(1.25..5.25)") { rng in 1.25 + rng.nextUnitDouble() * 4.0 },
                SIMDBenchmarkStratum("medium(5..105)") { rng in 5.0 + rng.nextUnitDouble() * 100.0 },
                SIMDBenchmarkStratum("large(2^7..2^26)") { rng in
                    rng.nextExponentDouble(minExp: 7, maxExp: 26, signed: false)
                }
            ]

        case .nonPoleReal:
            [
                SIMDBenchmarkStratum("negative(-50..-0.5)") { rng in -50.0 + rng.nextUnitDouble() * 49.5 },
                SIMDBenchmarkStratum("smallPositive(0.1..7.6)") { rng in 0.1 + rng.nextUnitDouble() * 7.5 },
                SIMDBenchmarkStratum("mediumPositive(8..88)") { rng in 8.0 + rng.nextUnitDouble() * 80.0 },
                SIMDBenchmarkStratum("largePositive(88..168)") { rng in 88.0 + rng.nextUnitDouble() * 80.0 }
            ]

        case .nonHalfIntegerReal:
            [
                SIMDBenchmarkStratum("nearZero(|x|<=0.5)") { rng in
                    Self.randomSign(&rng) * rng.nextUnitDouble() * 0.5
                },
                SIMDBenchmarkStratum("small(0.6..6.6)") { rng in
                    Self.randomSign(&rng) * (0.6 + rng.nextUnitDouble() * 6.0)
                },
                SIMDBenchmarkStratum("medium(10..510)") { rng in
                    Self.randomSign(&rng) * (10.0 + rng.nextUnitDouble() * 500.0)
                },
                SIMDBenchmarkStratum("large(1e3..1e6)") { rng in
                    Self.randomSign(&rng) * (1000.0 + rng.nextUnitDouble() * 1.0e6)
                }
            ]
        }
    }

    private var boundedDivergentBenchmarkStrata: [SIMDBenchmarkStratum] {
        switch self {
        case .unitClosed, .unitOpen:
            [
                SIMDBenchmarkStratum("nearZero") { rng in
                    Self.randomSign(&rng) * rng.nextExponentDouble(minExp: -40, maxExp: -2, signed: false)
                },
                SIMDBenchmarkStratum("inner(|x|<=0.5)") { rng in
                    Self.randomSign(&rng) * rng.nextUnitDouble() * 0.5
                },
                SIMDBenchmarkStratum("outer(0.5..0.95)") { rng in
                    Self.randomSign(&rng) * (0.5 + rng.nextUnitDouble() * 0.45)
                },
                SIMDBenchmarkStratum("nearUnitEdge") { rng in
                    let delta = rng.nextExponentDouble(minExp: -40, maxExp: -2, signed: false)
                    return Self.randomSign(&rng) * (1.0 - Swift.max(delta, 1.0e-12))
                }
            ]

        case .probabilityClosed, .probabilityOpen:
            [
                SIMDBenchmarkStratum("nearZero") { rng in
                    Swift.max(rng.nextExponentDouble(minExp: -20, maxExp: -3, signed: false), 1.0e-9)
                },
                SIMDBenchmarkStratum("lowerHalf") { rng in 0.05 + rng.nextUnitDouble() * 0.4 },
                SIMDBenchmarkStratum("upperHalf") { rng in 0.55 + rng.nextUnitDouble() * 0.4 },
                SIMDBenchmarkStratum("nearOne") { rng in
                    let delta = rng.nextExponentDouble(minExp: -20, maxExp: -3, signed: false)
                    return 1.0 - Swift.max(delta, 1.0e-9)
                }
            ]

        case .zeroToTwoOpen:
            [
                SIMDBenchmarkStratum("nearZero") { rng in
                    Swift.max(rng.nextExponentDouble(minExp: -20, maxExp: -3, signed: false), 1.0e-9)
                },
                SIMDBenchmarkStratum("lowerHalf(0.1..0.95)") { rng in 0.1 + rng.nextUnitDouble() * 0.85 },
                SIMDBenchmarkStratum("upperHalf(1.05..1.9)") { rng in 1.05 + rng.nextUnitDouble() * 0.85 },
                SIMDBenchmarkStratum("nearTwo") { rng in
                    let delta = rng.nextExponentDouble(minExp: -20, maxExp: -3, signed: false)
                    return 2.0 - Swift.max(delta, 1.0e-9)
                }
            ]

        default:
            []
        }
    }
}

// MARK: - Accuracy & Property Sampling

/// Weighted sampling bucket inside a domain's full-domain random mixture distribution.
private struct SIMDDomainSampleBucket: Sendable {
    let name: String
    let weight: UInt64
    let sample: @Sendable (inout DeterministicSplitMix64) -> Double

    init(
        _ name: String,
        weight: UInt64 = 1,
        sample: @escaping @Sendable (inout DeterministicSplitMix64) -> Double
    ) {
        self.name = name
        self.weight = weight
        self.sample = sample
    }
}

private struct FullDomainDistribution: Sendable {
    let totalWeight: UInt64
    let buckets: [SIMDDomainSampleBucket]

    init(_ buckets: [SIMDDomainSampleBucket]) {
        precondition(!buckets.isEmpty, "FullDomainDistribution must declare at least one bucket")
        precondition(
            Set(buckets.map(\.name)).count == buckets.count
                && buckets.allSatisfy { !$0.name.isEmpty && $0.weight > 0 },
            "FullDomainDistribution buckets must have unique non-empty names and positive weights"
        )
        self.buckets = buckets
        self.totalWeight = buckets.reduce(0) { sum, bucket in sum + bucket.weight }
    }
}

extension SIMDScalarDomain {
    private static let allFiniteDistribution = FullDomainDistribution([
        SIMDDomainSampleBucket("logUniform(±2^-1074..2^1023)") { rng in
            rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true)
        }
    ])

    private static let positiveDistribution = FullDomainDistribution([
        SIMDDomainSampleBucket("logUniform(2^-1074..2^1023)") { rng in
            rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: false)
        }
    ])

    private static let greaterThanMinusOneDistribution = FullDomainDistribution([
        SIMDDomainSampleBucket("logNearMinusOne(-1+2^-52..-1)", weight: 1) { rng in
            -1.0 + rng.nextExponentDouble(minExp: -52, maxExp: -1, signed: false)
        },
        SIMDDomainSampleBucket("uniform(-1, 0]", weight: 1) { rng in -rng.nextUnitDouble() },
        SIMDDomainSampleBucket("logUniform(2^-1074..2^1023)", weight: 2) { rng in
            rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: false)
        }
    ])

    private static let unitDistribution = FullDomainDistribution([
        SIMDDomainSampleBucket("uniform(-1, 1)", weight: 2) { rng in rng.nextSignedUnitDouble() },
        SIMDDomainSampleBucket("logNearZero(±2^-52..-1)", weight: 1) { rng in
            Self.randomSign(&rng) * rng.nextExponentDouble(minExp: -52, maxExp: -1, signed: false)
        },
        SIMDDomainSampleBucket("logNearUnitEdge(±(1-2^-52..-1))", weight: 1) { rng in
            let delta = rng.nextExponentDouble(minExp: -52, maxExp: -1, signed: false)
            return Self.randomSign(&rng) * (1.0 - delta)
        }
    ])

    private static let probabilityDistribution = FullDomainDistribution([
        SIMDDomainSampleBucket("uniform(0, 1)", weight: 2) { rng in rng.nextUnitDouble() },
        SIMDDomainSampleBucket("logNearZero(2^-1074..-1)", weight: 1) { rng in
            rng.nextExponentDouble(minExp: -1074, maxExp: -1, signed: false)
        },
        SIMDDomainSampleBucket("logNearOne(1-2^-53..-1)", weight: 1) { rng in
            let delta = rng.nextExponentDouble(minExp: -53, maxExp: -1, signed: false)
            return Swift.min(1.0 - delta, Double(1.0).nextDown)
        }
    ])

    private static let zeroToTwoOpenDistribution = FullDomainDistribution([
        SIMDDomainSampleBucket("uniform(0, 2)", weight: 2) { rng in rng.nextUnitDouble() * 2.0 },
        SIMDDomainSampleBucket("logNearZero(2^-52..-1)", weight: 1) { rng in
            rng.nextExponentDouble(minExp: -52, maxExp: -1, signed: false)
        },
        SIMDDomainSampleBucket("logNearTwo(2-2^-52..-1)", weight: 1) { rng in
            2.0 - rng.nextExponentDouble(minExp: -52, maxExp: -1, signed: false)
        }
    ])

    private static let atLeastOneDistribution = FullDomainDistribution([
        SIMDDomainSampleBucket("logNearOne(1+2^-52..2^4)", weight: 1) { rng in
            1.0 + rng.nextExponentDouble(minExp: -52, maxExp: 4, signed: false)
        },
        SIMDDomainSampleBucket("logUniform(2^0..2^1023)", weight: 3) { rng in
            rng.nextExponentDouble(minExp: 0, maxExp: 1023, signed: false)
        }
    ])

    private static let nonPoleDistribution = FullDomainDistribution([
        SIMDDomainSampleBucket("moderate(±2^-40..2^8)", weight: 1) { rng in
            rng.nextExponentDouble(minExp: -40, maxExp: 8, signed: true)
        },
        SIMDDomainSampleBucket("logUniform(±2^-1074..2^1023)", weight: 3) { rng in
            rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true)
        }
    ])

    private var fullDomainDistribution: FullDomainDistribution {
        switch self {
        case .allFinite, .powerOperand: Self.allFiniteDistribution
        case .positive, .nonNegative: Self.positiveDistribution
        case .greaterThanMinusOne: Self.greaterThanMinusOneDistribution
        case .unitClosed, .unitOpen: Self.unitDistribution
        case .probabilityClosed, .probabilityOpen: Self.probabilityDistribution
        case .zeroToTwoOpen: Self.zeroToTwoOpenDistribution
        case .atLeastOne: Self.atLeastOneDistribution
        case .nonPoleReal, .nonHalfIntegerReal: Self.nonPoleDistribution
        }
    }

    /// Draws a single wide, pole-safe in-domain sample across the full dynamic range
    /// (used by `SIMDMathGuardTests` to measure cancellation-regime rarity).
    package func sampleFullDomain(rng: inout DeterministicSplitMix64) -> Double {
        let candidate = self.avoidPoleIfNeeded(self.drawFullDomainCandidate(rng: &rng))
        return self.contains(candidate) ? candidate : self.safeInteriorPoint
    }

    /// Builds a deterministic test corpus for `SIMDAudit` and `SIMDMathPropertyTests` in 3 layers:
    /// 1. ±32 ULP neighborhoods (plus prime strides when `count >= 1000`) around `pointsOfInterest`.
    /// 2. Stratified `focusRange` buckets plus a full valid IEEE-754 exponent sweep.
    /// 3. Wide random fill (mixing `focusRange` and full-domain draws) up to `count`.
    public func sampleStratifiedCorpus(
        count: Int,
        seed: UInt64,
        focusRange: ClosedRange<Double>?,
        pointsOfInterest: [Double]
    ) -> [Double] {
        var samples: [Double] = []
        samples.reserveCapacity(count + pointsOfInterest.count * 65)
        let wideAnchors = count >= 1000
        for point in pointsOfInterest where self.contains(point) {
            let window = SIMDIEEE754.anchorULPNeighborhood(
                around: point, denseRadius: 32, includePrimeStrides: wideAnchors
            )
            samples.append(contentsOf: window.filter { self.contains($0) })
        }
        var rng = DeterministicSplitMix64(seed: seed)
        self.appendStratifiedBaseline(to: &samples, count: count, focusRange: focusRange, rng: &rng)
        while samples.count < count {
            let useFocus = focusRange != nil && (rng.nextUInt64() & 1) == 0
            if useFocus, let focus = focusRange {
                let candidate = focus.lowerBound + rng.nextUnitDouble() * (focus.upperBound - focus.lowerBound)
                if self.contains(candidate) { samples.append(candidate) }
            } else {
                let candidate = self.drawFullDomainCandidate(rng: &rng)
                if self.contains(candidate) { samples.append(candidate) }
            }
        }
        return samples
    }

    /// Nudges exact pole hits off non-positive integers (`.nonPoleReal`) and half-integers
    /// (`.nonHalfIntegerReal`) so sampled inputs remain finite.
    private func avoidPoleIfNeeded(_ x: Double) -> Double {
        switch self {
        case .nonPoleReal:
            if x <= 0.0, x == x.rounded(.down) {
                let nudged = x + 0.125
                return self.contains(nudged) ? nudged : Double(bitPattern: x.bitPattern ^ 1)
            }
            return x

        case .nonHalfIntegerReal:
            let frac = x - (x - 0.5).rounded(.toNearestOrAwayFromZero) - 0.5
            if Swift.abs(frac) == 0.0 {
                let nudged = x + 0.0625
                return self.contains(nudged) ? nudged : Double(bitPattern: x.bitPattern ^ 1)
            }
            return x

        default:
            return x
        }
    }

    private func appendStratifiedBaseline(
        to samples: inout [Double],
        count: Int,
        focusRange: ClosedRange<Double>?,
        rng: inout DeterministicSplitMix64
    ) {
        if let focus = focusRange, count >= 256 {
            let span = focus.upperBound - focus.lowerBound
            let bucketCount = Swift.min(count / 4, 2048)
            for idx in 0..<bucketCount {
                let u = (Double(idx) + rng.nextUnitDouble()) / Double(bucketCount)
                let candidate = focus.lowerBound + u * span
                if self.contains(candidate) { samples.append(candidate) }
            }
        }
        self.appendExponentSweep(to: &samples, rng: &rng)
    }

    private func appendExponentSweep(
        to samples: inout [Double],
        rng: inout DeterministicSplitMix64
    ) {
        switch self {
        case .allFinite, .powerOperand:
            for exp in -1074...1023 {
                let mag = rng.nextFiniteDouble(exponent: exp)
                samples.append(mag)
                samples.append(-mag)
            }

        case .positive, .nonNegative:
            for exp in -1074...1023 { samples.append(rng.nextFiniteDouble(exponent: exp)) }

        case .greaterThanMinusOne:
            for exp in -1074...1023 { samples.append(rng.nextFiniteDouble(exponent: exp)) }
            for exp in -1074...(-1) { samples.append(-rng.nextFiniteDouble(exponent: exp)) }

        case .unitClosed, .unitOpen:
            for exp in -1074...(-1) {
                let mag = rng.nextFiniteDouble(exponent: exp)
                samples.append(mag)
                samples.append(-mag)
            }

        case .probabilityClosed:
            for exp in -1074...(-1) { samples.append(rng.nextFiniteDouble(exponent: exp)) }

        case .probabilityOpen:
            for exp in -1074...(-1) { samples.append(rng.nextFiniteDouble(exponent: exp)) }
            for exp in -53...(-2) { samples.append(1.0 - rng.nextFiniteDouble(exponent: exp)) }

        case .zeroToTwoOpen:
            for exp in -1074...0 { samples.append(rng.nextFiniteDouble(exponent: exp)) }

        case .atLeastOne:
            for exp in 0...1023 { samples.append(rng.nextFiniteDouble(exponent: exp)) }

        case .nonPoleReal, .nonHalfIntegerReal:
            for exp in -1074...1023 {
                let raw = rng.nextFiniteDouble(exponent: exp)
                let pos = self.contains(raw) ? raw : Double(bitPattern: raw.bitPattern ^ 1)
                if self.contains(pos) { samples.append(pos) }
            }
            for exp in -1074...51 {
                let raw = -rng.nextFiniteDouble(exponent: exp)
                let neg = self.contains(raw) ? raw : Double(bitPattern: raw.bitPattern ^ 1)
                if self.contains(neg) { samples.append(neg) }
            }
        }
    }

    private func drawFullDomainCandidate(rng: inout DeterministicSplitMix64) -> Double {
        let dist = self.fullDomainDistribution
        if dist.buckets.count == 1 {
            return dist.buckets[0].sample(&rng)
        }
        var roll = rng.nextUInt64() % dist.totalWeight
        for bucket in dist.buckets {
            if roll < bucket.weight {
                return bucket.sample(&rng)
            }
            roll -= bucket.weight
        }
        return dist.buckets[dist.buckets.count - 1].sample(&rng)
    }
}
