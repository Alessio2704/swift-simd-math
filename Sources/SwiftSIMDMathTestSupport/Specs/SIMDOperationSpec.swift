import Foundation
package import SwiftSIMDMath
public import _SIMDTesting

// MARK: - Shared Domain, Codomain & Hardware Complexity Contracts

/// Single-source-of-truth hardware complexity classification for every cataloged operation.
///
/// - `.hardwareTrivial`: lowers directly to a handful of native hardware/NEON instructions,
///   where `~1.00x` parity against vendor intrinsics is the physical ceiling and microbenchmark
///   jitter dominates ratios. Orthogonal to `maxULP` (numerical accuracy is enforced by each
///   operation's spec contract, not by hardware complexity).
/// - `.algorithmic`: non-trivial mathematical kernel (transcendental, polynomial, table-driven,
///   or iterative), where `SIMDBench` flags low headroom (`< 1.10x`) as `[WARN]`.
public enum SIMDHardwareComplexity: Sendable, Equatable, CaseIterable {
    case hardwareTrivial
    case algorithmic
}

/// Operating system platform targeted by external quality and performance baselines.
public enum SIMDTargetPlatform: String, Sendable, CaseIterable, Hashable {
    case macOS
    case linux
    case windows

    public static var current: Self {
        #if os(macOS)
            .macOS
        #elseif os(Linux)
            .linux
        #elseif os(Windows)
            .windows
        #else
            #error("Unsupported target platform")
        #endif
    }
}

/// Authoritative accuracy reference baseline used by `Tools/SIMDAudit` for a cataloged operation.
public enum SIMDQualityBaseline: String, Sendable, CaseIterable, Equatable {
    /// Raw GNU MPFR (`mpfr.h`, 256-bit rounding).
    case mpfr
    /// Boost.Math evaluated on a 50-digit (~166-bit) GNU MPFR multiprecision backend.
    case boostMPFR
    /// Exact algebraic / IEEE-754-2019 specification (`SIMDExactReferenceOracles`).
    case exactIEEE754

    public var displayTag: String {
        switch self {
        case .mpfr: "MPFR"
        case .boostMPFR: "Boost"
        case .exactIEEE754: "Exact"
        }
    }

    public var maxAllowedContractULP: UInt64 {
        switch self {
        case .exactIEEE754: 0
        case .mpfr: 2
        case .boostMPFR: 256
        }
    }
}

/// Whether a concrete performance baseline executes vectorized SIMD or scalar-only code.
public enum SIMDPerformanceBaselineVectorization: String, Sendable, Equatable {
    /// Native SIMD vector baseline (compared head-to-head per SIMD width `SIMD2`/`SIMD4`/`SIMD8`).
    case vectorized
    /// Scalar-only baseline (benchmarked scalar `Double` vs scalar C/C++, plus SIMD width scaling vs `Double`).
    case scalarOnly
}

/// Concrete external performance baseline resolved for a specific OS/architecture.
public enum SIMDPerformanceBaseline: String, Sendable, CaseIterable, Equatable {
    case appleSIMD = "Apple"
    case sleef = "SLEEF"
    case neon = "NEON"
    case avx2 = "AVX2"
    case boostMath = "Boost"

    public var vectorization: SIMDPerformanceBaselineVectorization {
        switch self {
        case .appleSIMD, .sleef, .neon, .avx2: .vectorized
        case .boostMath: .scalarOnly
        }
    }
}

/// Authoritative throughput baseline family used by `Tools/SIMDBench` for a cataloged operation.
public enum SIMDPerformanceBaselineFamily: String, Sendable, CaseIterable, Equatable {
    /// Apple `<simd/simd.h>` (macOS) or SLEEF inline headers (Linux/Windows).
    case vectorMath
    /// Apple `<simd/simd.h>` (macOS) or native NEON/AVX2 intrinsics (Linux/Windows).
    case hardwareIntrinsic
    /// Boost.Math C++ `double` reference implementations (scalar-only, cross-platform).
    case boostMath

    public func resolvedBaseline(for platform: SIMDTargetPlatform = .current) -> SIMDPerformanceBaseline {
        switch self {
        case .vectorMath:
            switch platform {
            case .macOS: .appleSIMD
            case .linux, .windows: .sleef
            }

        case .hardwareIntrinsic:
            switch platform {
            case .macOS:
                .appleSIMD

            case .linux, .windows:
                #if arch(x86_64)
                    .avx2
                #else
                    .neon
                #endif
            }

        case .boostMath:
            .boostMath
        }
    }
}

/// Shared metadata contract required on every operation category's spec type.
public protocol SIMDOperationSpecMetadata: Sendable {
    var maxULP: UInt64 { get }
    var hardwareComplexity: SIMDHardwareComplexity { get }
    var qualityBaseline: SIMDQualityBaseline { get }
    var performanceBaselineFamily: SIMDPerformanceBaselineFamily { get }
}

extension SIMDOperationSpecMetadata {
    public var isHardwareTrivial: Bool {
        hardwareComplexity == .hardwareTrivial
    }

    public var resolvedPerformanceBaseline: SIMDPerformanceBaseline {
        performanceBaselineFamily.resolvedBaseline()
    }
}

/// Mathematical codomain contract of an operation (accepts `NaN` for out-of-domain inputs).
public enum SIMDCodomain: Sendable {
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

/// Optional absolute-error tolerance for negative arguments near a zero of the target function
/// (for example `lgamma(x)` near negative roots where relative ULP blows up).
public struct SIMDNearZeroNegativeAbsTolerance: Sendable, Equatable {
    public let absThreshold: Double
    public let absTolerance: Double

    public init(absThreshold: Double, absTolerance: Double) {
        self.absThreshold = absThreshold
        self.absTolerance = absTolerance
    }
}

// MARK: - Threshold Probes

/// A numeric threshold (`cutoff`) where two kernel formulas meet, injecting its immediate
/// IEEE-754 seam neighbors (`nextDown`, exact, `nextUp`) into `pointsOfInterest` and
/// `derivedFocusRange`.
///
/// Cutoffs appear in two places depending on how the kernel switches at the threshold:
/// - **Regime boundary (`SIMDRegime.cutoffs`)**: where a runtime `if` branch enters or leaves a
///   distinct algorithm (e.g., `|x| >= 2^27` for Payne–Hanek in `sin`, `min(a, b) >= 10_000` for
///   Temme asymptotics in `regularizedIncompleteBeta`).
/// - **Branchless mask/clamp (`spec.branchlessCutoffs`)**: where a SIMD lane mask or clamp blends
///   two formulas without an `if` branch (e.g., `tanhPolyBound`/`tanhMaxClamp` in `tanh`,
///   `expMinClamp`/`expMaxClamp` in `exp`, or `asinhPolyBound` inside `asinh`'s fast path).
public struct SIMDThresholdProbe: Sendable, Equatable {
    private enum Kind: Sendable, Equatable {
        case oneSided(Double)
        case symmetric(Double)
    }

    private let kind: Kind

    private init(kind: Kind) {
        self.kind = kind
    }

    package static func oneSided(_ cutoff: SIMDThreshold) -> Self {
        Self(kind: .oneSided(cutoff.value))
    }

    package static func symmetric(_ cutoff: SIMDThreshold) -> Self {
        precondition(
            cutoff.value > 0.0 && cutoff.value.isFinite,
            "SIMDThresholdProbe.symmetric requires a finite positive cutoff")
        return Self(kind: .symmetric(cutoff.value))
    }

    public var cutoffValues: [Double] {
        switch kind {
        case .oneSided(let cutoff): [cutoff]
        case .symmetric(let cutoff): [-cutoff, cutoff]
        }
    }

    public var probes: [Double] {
        let raw: [Double] =
            switch kind {
            case .oneSided(let cutoff):
                [cutoff.nextDown, cutoff, cutoff.nextUp]

            case .symmetric(let cutoff):
                [(-cutoff).nextDown, -cutoff, (-cutoff).nextUp, cutoff.nextDown, cutoff, cutoff.nextUp]
            }
        return raw.filter(\.isFinite)
    }
}

extension [SIMDThresholdProbe] {
    /// Derives the non-trivial audit focus window from moderate finite kernel cutoffs (`|c| <= 1e10`).
    public var derivedFocusRange: ClosedRange<Double>? {
        let moderate = self.flatMap(\.cutoffValues).filter { $0.isFinite && Swift.abs($0) <= 1.0e10 }
        guard let lo = moderate.min(), let hi = moderate.max() else { return nil }
        if lo < hi {
            let pad = Swift.max(1.0, (hi - lo) * 0.02)
            return (lo - pad)...(hi + pad)
        }
        if Swift.abs(lo) > 0.0 {
            let r = Swift.max(1.0, Swift.abs(lo) * 2.0)
            return (-r)...r
        }
        return nil
    }
}

// MARK: - Regime & Cold-Path Contracts

/// A distinct runtime-branched (`if`) algorithm or code path inside a kernel.
///
/// Unlike a cutoff (a single threshold value where two formulas stitch together), a regime is an
/// entire region of input space with its own execution path — so `SIMDAudit`, `SIMDCoverage`, and
/// `SIMDBench --divergent` need a `matches` predicate and `sample` generator to exercise it.
///
/// A regime may optionally declare axis-indexed `cutoffs` for the numeric thresholds where its
/// `if` branch starts or ends (e.g., `2^27` for Payne–Hanek, `10_000` for `betaAsymptoticLarge`).
/// Regimes whose boundary is already a domain landmark (e.g., `x <= 0` or subnormals in `pow`)
/// leave `cutoffs` empty. Any branchless SIMD mask/clamp thresholds *inside* a regime (or in a
/// `.branchless` op) belong on `spec.branchlessCutoffs` instead.
public struct SIMDRegime<Input: Sendable>: Sendable {
    public let name: String
    public let cutoffs: [[SIMDThresholdProbe]]
    public let sample: @Sendable (inout DeterministicSplitMix64) -> Input
    private let matcher: @Sendable (Input) -> Bool

    public init(
        _ name: String,
        cutoffs: [[SIMDThresholdProbe]] = [],
        sample: @escaping @Sendable (inout DeterministicSplitMix64) -> Input,
        matches: @escaping @Sendable (Input) -> Bool
    ) {
        self.name = name
        self.cutoffs = cutoffs
        self.sample = sample
        self.matcher = matches
    }

    public func matches(_ input: Input) -> Bool {
        matcher(input)
    }

    /// Deterministically derives representative samples from 6 seeded draws of `sample`.
    public var representativeSamples: [Input] {
        var rng = DeterministicSplitMix64(seed: SIMDDomainAnchorUtilities.fnv1a64(name))
        var derived: [Input] = []
        derived.reserveCapacity(6)
        for _ in 0..<6 {
            derived.append(sample(&rng))
        }
        return derived
    }
}

extension SIMDRegime where Input == Double {
    package static func symmetricAbove(
        _ cutoff: SIMDThreshold,
        max: SIMDThreshold? = nil,
        name: String
    ) -> SIMDRegime<Double> {
        let cut = cutoff.value
        let maxVal = max?.value ?? Double.greatestFiniteMagnitude
        return SIMDRegime(
            name,
            cutoffs: [[.symmetric(cutoff)]],
            sample: { rng in
                let sign: Double = (rng.nextUInt64() & 1) == 0 ? 1.0 : -1.0
                if maxVal <= cut { return sign * cut }
                let logLo = Foundation.log(cut)
                let logHi = Foundation.log(maxVal)
                let mag = Foundation.exp(logLo + rng.nextUnitDouble() * (logHi - logLo))
                return sign * Swift.max(cut, Swift.min(mag, maxVal))
            },
            matches: { Swift.abs($0) >= cut && $0.isFinite }
        )
    }

    package static func above(
        _ cutoff: SIMDThreshold,
        max: SIMDThreshold? = nil,
        name: String
    ) -> SIMDRegime<Double> {
        let cut = cutoff.value
        let maxVal = max?.value ?? Double.greatestFiniteMagnitude
        let probes: [SIMDThresholdProbe] =
            if let max { [.oneSided(cutoff), .oneSided(max)] } else { [.oneSided(cutoff)] }
        return SIMDRegime(
            name,
            cutoffs: [probes],
            sample: { rng in
                if maxVal <= cut { return cut }
                let logLo = Foundation.log(Swift.max(cut, Double.leastNormalMagnitude))
                let logHi = Foundation.log(maxVal)
                let mag = Foundation.exp(logLo + rng.nextUnitDouble() * (logHi - logLo))
                return Swift.max(cut, Swift.min(mag, maxVal))
            },
            matches: { $0 >= cut && $0.isFinite }
        )
    }

    package static func below(
        _ cutoff: SIMDThreshold,
        min: SIMDThreshold? = nil,
        closedHigh: Bool = false,
        avoidNegativeIntegers: Bool = false,
        name: String
    ) -> SIMDRegime<Double> {
        let cut = cutoff.value
        let minVal = min?.value ?? -Double.greatestFiniteMagnitude
        let highProbe = closedHigh ? cut : cut.nextDown
        let effectiveMin = avoidNegativeIntegers ? Swift.max(minVal, -0x1.0p51) : minVal
        let span = highProbe - effectiveMin
        let probes: [SIMDThresholdProbe] =
            if let min { [.oneSided(cutoff), .oneSided(min)] } else { [.oneSided(cutoff)] }
        return SIMDRegime(
            name,
            cutoffs: [probes],
            sample: { rng in
                var raw: Double
                if span > 1000.0 {
                    let minOffset = 1.0e-6
                    let logSpan = Foundation.log(span / minOffset)
                    let offset = minOffset * Foundation.exp(rng.nextUnitDouble() * logSpan)
                    raw = highProbe - offset
                } else {
                    raw = effectiveMin + rng.nextUnitDouble() * span
                }
                raw = Swift.max(effectiveMin, Swift.min(raw, highProbe))
                if avoidNegativeIntegers, raw <= 0.0, raw == raw.rounded(.down) {
                    let nudged = raw + 0.25
                    raw = nudged <= highProbe ? nudged : Swift.max(effectiveMin, raw - 0.25)
                }
                return raw
            },
            matches: { closedHigh ? ($0 <= cut && $0.isFinite) : ($0 < cut && $0.isFinite) }
        )
    }

    package static func between(
        _ low: SIMDThreshold,
        _ high: SIMDThreshold,
        closedLow: Bool = true,
        closedHigh: Bool = false,
        name: String
    ) -> SIMDRegime<Double> {
        let loBound = low.value
        let hiBound = high.value
        let lo = closedLow ? loBound : loBound.nextUp
        let hi = closedHigh ? hiBound : hiBound.nextDown
        return SIMDRegime(
            name,
            cutoffs: [[.oneSided(low), .oneSided(high)]],
            sample: { rng in
                let raw = lo + rng.nextUnitDouble() * (hi - lo)
                return Swift.max(lo, Swift.min(raw, hi))
            },
            matches: { value in
                let loOk = closedLow ? value >= loBound : value > loBound
                let hiOk = closedHigh ? value <= hiBound : value < hiBound
                return loOk && hiOk && value.isFinite
            }
        )
    }

    package static func symmetricBetween(
        _ low: SIMDThreshold,
        _ high: SIMDThreshold,
        closedLow: Bool = false,
        closedHigh: Bool = false,
        logApproachHigh: Bool = false,
        name: String
    ) -> SIMDRegime<Double> {
        let loBound = low.value
        let hiBound = high.value
        let lo = closedLow ? loBound : loBound.nextUp
        let hi = closedHigh ? hiBound : hiBound.nextDown
        let span = hiBound - loBound
        let maxExp = span.exponent - 1
        let minExp = Swift.min(maxExp, Swift.max(-1022, hiBound.exponent - 51))
        return SIMDRegime(
            name,
            cutoffs: [[.symmetric(low), .symmetric(high)]],
            sample: { rng in
                let sign: Double = (rng.nextUInt64() & 1) == 0 ? 1.0 : -1.0
                let mag: Double
                if logApproachHigh, span > 0.0 {
                    let c = rng.nextExponentDouble(minExp: minExp, maxExp: maxExp, signed: false)
                    mag = Swift.max(lo, Swift.min(hiBound - c, hi))
                } else {
                    let raw = lo + rng.nextUnitDouble() * (hi - lo)
                    mag = Swift.max(lo, Swift.min(raw, hi))
                }
                return sign * mag
            },
            matches: { value in
                let ax = Swift.abs(value)
                let loOk = closedLow ? ax >= loBound : ax > loBound
                let hiOk = closedHigh ? ax <= hiBound : ax < hiBound
                return loOk && hiOk && value.isFinite
            }
        )
    }
}

extension SIMDRegime where Input == (Double, Double) {
    package static func maxAbsBelow(_ cutoff: SIMDThreshold, name: String) -> SIMDRegime<(Double, Double)> {
        let cut = cutoff.value
        let expHi = cut.exponent - 1
        let expLo = Swift.max(-1074, expHi - 250)
        return SIMDRegime(
            name,
            cutoffs: [[.symmetric(cutoff)], [.symmetric(cutoff)]],
            sample: { rng in
                let a = rng.nextExponentDouble(minExp: expLo, maxExp: expHi, signed: true)
                let b = rng.nextExponentDouble(minExp: expLo, maxExp: expHi, signed: true)
                let limit = cut.nextDown
                let ca = Swift.max(-limit, Swift.min(a, limit))
                let cb = Swift.max(-limit, Swift.min(b, limit))
                return (ca, cb)
            },
            matches: { pair in
                pair.0.isFinite && pair.1.isFinite && Swift.max(Swift.abs(pair.0), Swift.abs(pair.1)) < cut
            }
        )
    }

    package static func maxAbsAtLeast(_ cutoff: SIMDThreshold, name: String) -> SIMDRegime<(Double, Double)> {
        let cut = cutoff.value
        let expLo = cut.exponent
        let expHi = Swift.min(expLo + 64, 1022)
        return SIMDRegime(
            name,
            cutoffs: [[.symmetric(cutoff)], [.symmetric(cutoff)]],
            sample: { rng in
                let a = rng.nextExponentDouble(minExp: expLo, maxExp: expHi, signed: true)
                let b = rng.nextExponentDouble(minExp: expLo, maxExp: expHi, signed: true)
                if Swift.max(Swift.abs(a), Swift.abs(b)) < cut {
                    return (a < 0.0 ? -cut : cut, b)
                }
                return (a, b)
            },
            matches: { pair in
                pair.0.isFinite && pair.1.isFinite && Swift.max(Swift.abs(pair.0), Swift.abs(pair.1)) >= cut
            }
        )
    }
}

/// Compile-time exhaustive classification of an operation's runtime-branched execution regimes
/// (validated against `Sources/SwiftSIMDMath` by guard tests and enforced by divergent benchmarks).
/// Distinct from `branchlessCutoffs`, which record non-branching SIMD mask/clamp seams.
public enum SIMDRegimeContract<Input: Sendable>: Sendable {
    /// Purely branchless implementation with no cold-path branch.
    case branchless
    /// Cold path exists only for non-finite or accumulator-overflowing outputs (`±Inf`, `NaN`, or `>= 1e307`).
    case nonFiniteOrOverflowOnly
    /// Finite, accumulator-safe cold, fast, and rare cancellation regimes.
    /// `cold` + `fast` drive divergent benchmark tables; `cancellation` drives audit/golden/coverage without skewing bench mix.
    case finiteRegimes(
        cold: [SIMDRegime<Input>] = [],
        fast: [SIMDRegime<Input>] = [],
        cancellation: [SIMDRegime<Input>] = []
    )

    public var isBranchless: Bool {
        if case .branchless = self { return true }
        return false
    }

    public var coldRegimes: [SIMDRegime<Input>] {
        if case .finiteRegimes(let cold, _, _) = self { return cold }
        return []
    }

    public var cancellationRegimes: [SIMDRegime<Input>] {
        if case .finiteRegimes(_, _, let cancellation) = self { return cancellation }
        return []
    }

    public var divergentBenchRegimes: [SIMDRegime<Input>] {
        if case let .finiteRegimes(cold, fast, _) = self { return cold + fast }
        return []
    }

    public var allFiniteRegimes: [SIMDRegime<Input>] {
        if case let .finiteRegimes(cold, fast, cancellation) = self { return cold + fast + cancellation }
        return []
    }

    public func regimeCutoffs(axis: Int = 0) -> [SIMDThresholdProbe] {
        allFiniteRegimes.flatMap { axis < $0.cutoffs.count ? $0.cutoffs[axis] : [] }
    }
}

// MARK: - Dual Output Expected Result & Generic IEEE-754 Spec Container

public struct DualExpectedResult: Sendable {
    public let first: ExpectedIEEE754Result
    public let second: ExpectedIEEE754Result

    public init(first: ExpectedIEEE754Result, second: ExpectedIEEE754Result) {
        self.first = first
        self.second = second
    }
}

/// Generic IEEE-754 special-value class matrix container parameterized by input and expected-result types.
public struct SIMDIEEE754Spec<Input: Sendable, Expected: Sendable>: Sendable {
    public let classMatrixCases: [(Input, Expected)]
}

public typealias UnaryIEEE754Spec = SIMDIEEE754Spec<Double, ExpectedIEEE754Result>
public typealias BinaryIEEE754Spec = SIMDIEEE754Spec<BinaryInput, ExpectedIEEE754Result>
public typealias TernaryIEEE754Spec = SIMDIEEE754Spec<TernaryInput, ExpectedIEEE754Result>
public typealias DualUnaryIEEE754Spec = SIMDIEEE754Spec<Double, DualExpectedResult>

extension SIMDIEEE754Spec where Input == Double, Expected == ExpectedIEEE754Result {
    public init(
        domain: SIMDScalarDomain,
        expectation: (Double) -> ExpectedIEEE754Result
    ) {
        let inputs = SIMDDomainAnchorUtilities.dedupe(
            IEEE754Class.allCases.map(\.representative) + domain.ieee754BoundaryAndPoleProbes,
            by: \.bitPattern
        )
        self.classMatrixCases = inputs.map { ($0, expectation($0)) }
    }

    /// Derives an exact (`0`-ULP) IEEE-754 matrix from a closed-form reference oracle.
    public init(
        domain: SIMDScalarDomain,
        oracle: (Double) -> Double
    ) {
        self.init(domain: domain) { ExpectedIEEE754Result.fromOracle(oracle($0), maxULP: 0) }
    }
}

extension SIMDIEEE754Spec where Input == BinaryInput, Expected == ExpectedIEEE754Result {
    public init(
        domains: (SIMDScalarDomain, SIMDScalarDomain),
        expectation: (Double, Double) -> ExpectedIEEE754Result
    ) {
        let aValues = SIMDDomainAnchorUtilities.dedupe(
            IEEE754Class.allCases.map(\.representative) + domains.0.ieee754BoundaryAndPoleProbes,
            by: \.bitPattern
        )
        let bValues = SIMDDomainAnchorUtilities.dedupe(
            IEEE754Class.allCases.map(\.representative) + domains.1.ieee754BoundaryAndPoleProbes,
            by: \.bitPattern
        )
        var matrix: [(BinaryInput, ExpectedIEEE754Result)] = []
        matrix.reserveCapacity(aValues.count * bValues.count)
        for a in aValues {
            for b in bValues {
                matrix.append((BinaryInput(a: a, b: b), expectation(a, b)))
            }
        }
        self.classMatrixCases = matrix
    }

    /// Derives an exact (`0`-ULP) IEEE-754 matrix from a closed-form reference oracle.
    public init(
        domains: (SIMDScalarDomain, SIMDScalarDomain),
        oracle: (Double, Double) -> Double
    ) {
        self.init(domains: domains) { ExpectedIEEE754Result.fromOracle(oracle($0, $1), maxULP: 0) }
    }
}

extension SIMDIEEE754Spec where Input == TernaryInput, Expected == ExpectedIEEE754Result {
    public init(
        domains: (SIMDScalarDomain, SIMDScalarDomain, SIMDScalarDomain),
        expectation: (Double, Double, Double) -> ExpectedIEEE754Result
    ) {
        let base = IEEE754Class.allCases.map(\.representative)
        let inputs = Self.ternaryProbeInputs(base: base, domains: domains)
        self.classMatrixCases = inputs.map { ($0, expectation($0.a, $0.b, $0.c)) }
    }

    /// Derives an exact (`0`-ULP) IEEE-754 matrix from a closed-form reference oracle.
    public init(
        domains: (SIMDScalarDomain, SIMDScalarDomain, SIMDScalarDomain),
        oracle: (Double, Double, Double) -> Double
    ) {
        self.init(domains: domains) { ExpectedIEEE754Result.fromOracle(oracle($0, $1, $2), maxULP: 0) }
    }

    private static func ternaryProbeInputs(
        base: [Double],
        domains: (SIMDScalarDomain, SIMDScalarDomain, SIMDScalarDomain)
    ) -> [TernaryInput] {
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
        for x in domains.0.ieee754BoundaryAndPoleProbes {
            for lo in base {
                for hi in base { append(x, lo, hi) }
            }
        }
        for lo in domains.1.ieee754BoundaryAndPoleProbes {
            for x in base {
                for hi in base { append(x, lo, hi) }
            }
        }
        for hi in domains.2.ieee754BoundaryAndPoleProbes {
            for x in base {
                for lo in base { append(x, lo, hi) }
            }
        }
        return out
    }
}

extension SIMDIEEE754Spec where Input == Double, Expected == DualExpectedResult {
    public init(combining first: UnaryIEEE754Spec, second: UnaryIEEE754Spec) {
        precondition(
            first.classMatrixCases.count == second.classMatrixCases.count,
            "Combining UnaryIEEE754Spec requires matching classMatrixCases counts"
        )
        self.classMatrixCases = zip(first.classMatrixCases, second.classMatrixCases).map { lhs, rhs in
            precondition(lhs.0.bitPattern == rhs.0.bitPattern, "Combined unary specs must share probe order")
            return (lhs.0, DualExpectedResult(first: lhs.1, second: rhs.1))
        }
    }
}

// MARK: - Global Mathematical & Algebraic Invariant Spec Containers

public enum MonotonicityInvariant: Sendable {
    case nonDecreasing
    case nonIncreasing
}

public enum ParityInvariant: Sendable {
    case odd
    case even
}

public struct UnaryInverseSpec: Sendable {
    public let forward: SIMDUnaryOperation
    public let branchBounds: ClosedRange<Double>?
    public let openPoleBounds: Bool

    public init(
        forward: SIMDUnaryOperation,
        branchBounds: ClosedRange<Double>? = nil,
        openPoleBounds: Bool = false
    ) {
        self.forward = forward
        self.branchBounds = branchBounds
        self.openPoleBounds = openPoleBounds
    }
}

public struct UnaryInvariantSpec: Sendable {
    public let monotonicity: MonotonicityInvariant?
    public let parity: ParityInvariant?
    public let inverseOf: UnaryInverseSpec?
    public let complement: SIMDUnaryOperation?
    public let satisfiesEulerReflection: Bool

    public init(
        monotonicity: MonotonicityInvariant? = nil,
        parity: ParityInvariant? = nil,
        inverseOf: UnaryInverseSpec? = nil,
        complement: SIMDUnaryOperation? = nil,
        satisfiesEulerReflection: Bool = false
    ) {
        self.monotonicity = monotonicity
        self.parity = parity
        self.inverseOf = inverseOf
        self.complement = complement
        self.satisfiesEulerReflection = satisfiesEulerReflection
    }
}

public struct BinaryInvariantSpec: Sendable {
    public let isCommutative: Bool
    public let inverseOf: SIMDBinaryOperation?
    public let complement: SIMDBinaryOperation?
    public let algebraicChecks: @Sendable () -> [(BinaryInput, ExpectedIEEE754Result)]

    public init(
        isCommutative: Bool = false,
        inverseOf: SIMDBinaryOperation? = nil,
        complement: SIMDBinaryOperation? = nil,
        algebraicChecks: @escaping @Sendable () -> [(BinaryInput, ExpectedIEEE754Result)] = { [] }
    ) {
        self.isCommutative = isCommutative
        self.inverseOf = inverseOf
        self.complement = complement
        self.algebraicChecks = algebraicChecks
    }
}

public struct TernaryInvariantSpec: Sendable {
    public let enforcesBoundsAndIdempotence: Bool
    public let inverseOf: SIMDTernaryOperation?
    public let hasSymmetricComplement: Bool
    public let hasSymmetricMidpoint: Bool
    public let algebraicChecks: @Sendable () -> [(TernaryInput, ExpectedIEEE754Result)]

    public init(
        enforcesBoundsAndIdempotence: Bool = false,
        inverseOf: SIMDTernaryOperation? = nil,
        hasSymmetricComplement: Bool = false,
        hasSymmetricMidpoint: Bool = false,
        algebraicChecks: @escaping @Sendable () -> [(TernaryInput, ExpectedIEEE754Result)] = { [] }
    ) {
        self.enforcesBoundsAndIdempotence = enforcesBoundsAndIdempotence
        self.inverseOf = inverseOf
        self.hasSymmetricComplement = hasSymmetricComplement
        self.hasSymmetricMidpoint = hasSymmetricMidpoint
        self.algebraicChecks = algebraicChecks
    }
}

public struct DualUnaryInvariantSpec: Sendable {
    public let firstComponent: SIMDUnaryOperation
    public let secondComponent: SIMDUnaryOperation
    public let firstParity: ParityInvariant?
    public let secondParity: ParityInvariant?
    public let pythagoreanSumIsOne: Bool

    public init(
        firstComponent: SIMDUnaryOperation,
        secondComponent: SIMDUnaryOperation,
        firstParity: ParityInvariant? = nil,
        secondParity: ParityInvariant? = nil,
        pythagoreanSumIsOne: Bool = false
    ) {
        self.firstComponent = firstComponent
        self.secondComponent = secondComponent
        self.firstParity = firstParity
        self.secondParity = secondParity
        self.pythagoreanSumIsOne = pythagoreanSumIsOne
    }
}

// MARK: - Unified Per-Operation Spec Containers

/// Shared axis-generic contract unifying per-axis cutoff derivation and `pointsOfInterest`
/// synthesis identically across unary, binary, ternary, and dual-unary operation specs.
private protocol SIMDOperationAxisSpec {
    associatedtype Input: Sendable
    var axisDomains: [SIMDScalarDomain] { get }
    var axisBranchlessCutoffs: [[SIMDThresholdProbe]] { get }
    var regimeContract: SIMDRegimeContract<Input> { get }
    func makeInput(fromAxes values: [Double]) -> Input
    func bitPatternKey(for input: Input) -> [UInt64]
}

extension SIMDOperationAxisSpec {
    /// Union of branchless mask/clamp cutoffs and runtime-branched regime boundary cutoffs for `axis`.
    func axisAllCutoffs(axis: Int) -> [SIMDThresholdProbe] {
        axisBranchlessCutoffs[axis] + regimeContract.regimeCutoffs(axis: axis)
    }

    /// Single-source-of-truth in-domain points of interest derived identically for every arity:
    /// per-axis domain landmarks + cutoff seam probes (holding sibling axes at `safeInteriorPoint`),
    /// followed by each declared regime's `representativeSamples`, deduplicated by IEEE-754 bit pattern.
    var derivedPointsOfInterest: [Input] {
        let base = axisDomains.map(\.safeInteriorPoint)
        var derived: [Input] = []
        for (axis, domain) in axisDomains.enumerated() {
            let cutoffProbes = axisAllCutoffs(axis: axis).flatMap(\.probes).filter { domain.contains($0) }
            let axisValues = SIMDDomainAnchorUtilities.dedupe(
                domain.inDomainPointsOfInterest + cutoffProbes,
                by: \.bitPattern
            )
            for value in axisValues {
                var coords = base
                coords[axis] = value
                derived.append(makeInput(fromAxes: coords))
            }
        }
        let combined = derived + regimeContract.allFiniteRegimes.flatMap(\.representativeSamples)
        return SIMDDomainAnchorUtilities.dedupe(combined, by: bitPatternKey)
    }
}

public struct SIMDUnarySpec: SIMDOperationSpecMetadata, SIMDOperationAxisSpec {
    public let maxULP: UInt64
    public let hardwareComplexity: SIMDHardwareComplexity
    public let qualityBaseline: SIMDQualityBaseline
    public let performanceBaselineFamily: SIMDPerformanceBaselineFamily
    public let domain: SIMDScalarDomain
    public let codomain: SIMDCodomain
    /// Non-branching SIMD mask/clamp seams (`replacing(with:where:)`); disjoint from `regimeContract.regimeCutoffs()`.
    public let branchlessCutoffs: [SIMDThresholdProbe]
    public let nearZeroNegativeAbsTolerance: SIMDNearZeroNegativeAbsTolerance?
    public let regimeContract: SIMDRegimeContract<Double>
    public let ieee754Spec: UnaryIEEE754Spec
    public let invariantSpec: UnaryInvariantSpec

    /// Union of branchless mask/clamp cutoffs and runtime-branched regime boundary cutoffs.
    public var allCutoffs: [SIMDThresholdProbe] {
        axisAllCutoffs(axis: 0)
    }

    public var pointsOfInterest: [Double] {
        derivedPointsOfInterest
    }

    fileprivate var axisDomains: [SIMDScalarDomain] { [domain] }
    fileprivate var axisBranchlessCutoffs: [[SIMDThresholdProbe]] { [branchlessCutoffs] }
    fileprivate func makeInput(fromAxes values: [Double]) -> Double { values[0] }
    fileprivate func bitPatternKey(for input: Double) -> [UInt64] { [input.bitPattern] }

    public init(
        maxULP: UInt64,
        hardwareComplexity: SIMDHardwareComplexity = .algorithmic,
        qualityBaseline: SIMDQualityBaseline = .mpfr,
        performanceBaselineFamily: SIMDPerformanceBaselineFamily = .vectorMath,
        domain: SIMDScalarDomain,
        codomain: SIMDCodomain,
        branchlessCutoffs: [SIMDThresholdProbe] = [],
        nearZeroNegativeAbsTolerance: SIMDNearZeroNegativeAbsTolerance? = nil,
        regimeContract: SIMDRegimeContract<Double>,
        ieee754Spec: UnaryIEEE754Spec,
        invariantSpec: UnaryInvariantSpec
    ) {
        self.maxULP = maxULP
        self.hardwareComplexity = hardwareComplexity
        self.qualityBaseline = qualityBaseline
        self.performanceBaselineFamily = performanceBaselineFamily
        self.domain = domain
        self.codomain = codomain
        self.branchlessCutoffs = branchlessCutoffs
        self.nearZeroNegativeAbsTolerance = nearZeroNegativeAbsTolerance
        self.regimeContract = regimeContract
        self.ieee754Spec = ieee754Spec
        self.invariantSpec = invariantSpec
    }

    /// Verifies `actual` against a golden vector using this operation's full accuracy contract
    /// (exact special-value semantics, ULP bound, and any negative near-zero absolute tolerance).
    public func matchesGoldenVector(_ vector: UnaryGoldenVector, actual: Double) -> Bool {
        if SIMDIEEE754.matchesReference(actual, expectedBits: vector.expectedBits, maxULP: vector.maxULP) {
            return true
        }
        guard let nearZero = self.nearZeroNegativeAbsTolerance else {
            return false
        }
        let expected = Double(bitPattern: vector.expectedBits)
        guard vector.input < 0.0, actual.isFinite, expected.isFinite, !(expected == 0.0 && actual == 0.0) else {
            return false
        }
        return Swift.abs(expected) < nearZero.absThreshold
            && Swift.abs(actual - expected) <= nearZero.absTolerance
    }
}

public struct SIMDBinarySpec: SIMDOperationSpecMetadata, SIMDOperationAxisSpec {
    public let maxULP: UInt64
    public let hardwareComplexity: SIMDHardwareComplexity
    public let qualityBaseline: SIMDQualityBaseline
    public let performanceBaselineFamily: SIMDPerformanceBaselineFamily
    public let domains: (SIMDScalarDomain, SIMDScalarDomain)
    public let codomain: SIMDCodomain
    public let branchlessCutoffs: ([SIMDThresholdProbe], [SIMDThresholdProbe])
    public let regimeContract: SIMDRegimeContract<(Double, Double)>
    public let ieee754Spec: BinaryIEEE754Spec
    public let invariantSpec: BinaryInvariantSpec

    public var allCutoffs: ([SIMDThresholdProbe], [SIMDThresholdProbe]) {
        (axisAllCutoffs(axis: 0), axisAllCutoffs(axis: 1))
    }

    public var pointsOfInterest: [(Double, Double)] {
        derivedPointsOfInterest
    }

    fileprivate var axisDomains: [SIMDScalarDomain] { [domains.0, domains.1] }
    fileprivate var axisBranchlessCutoffs: [[SIMDThresholdProbe]] { [branchlessCutoffs.0, branchlessCutoffs.1] }
    fileprivate func makeInput(fromAxes values: [Double]) -> (Double, Double) { (values[0], values[1]) }
    fileprivate func bitPatternKey(for input: (Double, Double)) -> [UInt64] {
        [input.0.bitPattern, input.1.bitPattern]
    }

    public init(
        maxULP: UInt64,
        hardwareComplexity: SIMDHardwareComplexity = .algorithmic,
        qualityBaseline: SIMDQualityBaseline = .mpfr,
        performanceBaselineFamily: SIMDPerformanceBaselineFamily = .vectorMath,
        domains: (SIMDScalarDomain, SIMDScalarDomain),
        codomain: SIMDCodomain,
        branchlessCutoffs: ([SIMDThresholdProbe], [SIMDThresholdProbe]) = ([], []),
        regimeContract: SIMDRegimeContract<(Double, Double)>,
        ieee754Spec: BinaryIEEE754Spec,
        invariantSpec: BinaryInvariantSpec
    ) {
        self.maxULP = maxULP
        self.hardwareComplexity = hardwareComplexity
        self.qualityBaseline = qualityBaseline
        self.performanceBaselineFamily = performanceBaselineFamily
        self.domains = domains
        self.codomain = codomain
        self.branchlessCutoffs = branchlessCutoffs
        self.regimeContract = regimeContract
        self.ieee754Spec = ieee754Spec
        self.invariantSpec = invariantSpec
    }

    /// Verifies `actual` against a golden vector using this operation's full accuracy contract.
    public func matchesGoldenVector(_ vector: BinaryGoldenVector, actual: Double) -> Bool {
        SIMDIEEE754.matchesReference(actual, expectedBits: vector.expectedBits, maxULP: vector.maxULP)
    }
}

public struct SIMDTernarySpec: SIMDOperationSpecMetadata, SIMDOperationAxisSpec {
    public let maxULP: UInt64
    public let hardwareComplexity: SIMDHardwareComplexity
    public let qualityBaseline: SIMDQualityBaseline
    public let performanceBaselineFamily: SIMDPerformanceBaselineFamily
    public let domains: (SIMDScalarDomain, SIMDScalarDomain, SIMDScalarDomain)
    public let codomain: SIMDCodomain
    public let branchlessCutoffs: ([SIMDThresholdProbe], [SIMDThresholdProbe], [SIMDThresholdProbe])
    public let regimeContract: SIMDRegimeContract<(Double, Double, Double)>
    public let ieee754Spec: TernaryIEEE754Spec
    public let invariantSpec: TernaryInvariantSpec

    public var allCutoffs: ([SIMDThresholdProbe], [SIMDThresholdProbe], [SIMDThresholdProbe]) {
        (axisAllCutoffs(axis: 0), axisAllCutoffs(axis: 1), axisAllCutoffs(axis: 2))
    }

    public var pointsOfInterest: [(Double, Double, Double)] {
        derivedPointsOfInterest
    }

    fileprivate var axisDomains: [SIMDScalarDomain] { [domains.0, domains.1, domains.2] }
    fileprivate var axisBranchlessCutoffs: [[SIMDThresholdProbe]] {
        [branchlessCutoffs.0, branchlessCutoffs.1, branchlessCutoffs.2]
    }
    fileprivate func makeInput(fromAxes values: [Double]) -> (Double, Double, Double) {
        (values[0], values[1], values[2])
    }
    fileprivate func bitPatternKey(for input: (Double, Double, Double)) -> [UInt64] {
        [input.0.bitPattern, input.1.bitPattern, input.2.bitPattern]
    }

    public init(
        maxULP: UInt64,
        hardwareComplexity: SIMDHardwareComplexity = .algorithmic,
        qualityBaseline: SIMDQualityBaseline = .mpfr,
        performanceBaselineFamily: SIMDPerformanceBaselineFamily = .hardwareIntrinsic,
        domains: (SIMDScalarDomain, SIMDScalarDomain, SIMDScalarDomain),
        codomain: SIMDCodomain,
        branchlessCutoffs: ([SIMDThresholdProbe], [SIMDThresholdProbe], [SIMDThresholdProbe]) = ([], [], []),
        regimeContract: SIMDRegimeContract<(Double, Double, Double)>,
        ieee754Spec: TernaryIEEE754Spec,
        invariantSpec: TernaryInvariantSpec
    ) {
        self.maxULP = maxULP
        self.hardwareComplexity = hardwareComplexity
        self.qualityBaseline = qualityBaseline
        self.performanceBaselineFamily = performanceBaselineFamily
        self.domains = domains
        self.codomain = codomain
        self.branchlessCutoffs = branchlessCutoffs
        self.regimeContract = regimeContract
        self.ieee754Spec = ieee754Spec
        self.invariantSpec = invariantSpec
    }

    /// Verifies `actual` against a golden vector using this operation's full accuracy contract.
    public func matchesGoldenVector(_ vector: TernaryGoldenVector, actual: Double) -> Bool {
        SIMDIEEE754.matchesReference(actual, expectedBits: vector.expectedBits, maxULP: vector.maxULP)
    }
}

public struct SIMDDualUnarySpec: SIMDOperationSpecMetadata, SIMDOperationAxisSpec {
    public let maxULP: UInt64
    public let hardwareComplexity: SIMDHardwareComplexity
    public let qualityBaseline: SIMDQualityBaseline
    public let performanceBaselineFamily: SIMDPerformanceBaselineFamily
    public let domain: SIMDScalarDomain
    public let codomain: (first: SIMDCodomain, second: SIMDCodomain)
    public let branchlessCutoffs: [SIMDThresholdProbe]
    public let regimeContract: SIMDRegimeContract<Double>
    public let ieee754Spec: DualUnaryIEEE754Spec
    public let invariantSpec: DualUnaryInvariantSpec

    public var allCutoffs: [SIMDThresholdProbe] {
        axisAllCutoffs(axis: 0)
    }

    public var pointsOfInterest: [Double] {
        derivedPointsOfInterest
    }

    fileprivate var axisDomains: [SIMDScalarDomain] { [domain] }
    fileprivate var axisBranchlessCutoffs: [[SIMDThresholdProbe]] { [branchlessCutoffs] }
    fileprivate func makeInput(fromAxes values: [Double]) -> Double { values[0] }
    fileprivate func bitPatternKey(for input: Double) -> [UInt64] { [input.bitPattern] }

    public init(
        maxULP: UInt64,
        hardwareComplexity: SIMDHardwareComplexity = .algorithmic,
        qualityBaseline: SIMDQualityBaseline = .mpfr,
        performanceBaselineFamily: SIMDPerformanceBaselineFamily = .vectorMath,
        domain: SIMDScalarDomain,
        codomain: (first: SIMDCodomain, second: SIMDCodomain),
        branchlessCutoffs: [SIMDThresholdProbe] = [],
        regimeContract: SIMDRegimeContract<Double>,
        ieee754Spec: DualUnaryIEEE754Spec,
        invariantSpec: DualUnaryInvariantSpec
    ) {
        self.maxULP = maxULP
        self.hardwareComplexity = hardwareComplexity
        self.qualityBaseline = qualityBaseline
        self.performanceBaselineFamily = performanceBaselineFamily
        self.domain = domain
        self.codomain = codomain
        self.branchlessCutoffs = branchlessCutoffs
        self.regimeContract = regimeContract
        self.ieee754Spec = ieee754Spec
        self.invariantSpec = invariantSpec
    }

    /// Verifies `actual` against a golden vector using this operation's full accuracy contract.
    public func matchesGoldenVector(_ vector: DualUnaryGoldenVector, actual: DualOutput) -> Bool {
        SIMDIEEE754.matchesReference(actual.first, expectedBits: vector.expectedFirstBits, maxULP: vector.maxULP)
            && SIMDIEEE754.matchesReference(
                actual.second, expectedBits: vector.expectedSecondBits, maxULP: vector.maxULP)
    }
}

// MARK: - Stable Anchor Deduplication

private enum SIMDDomainAnchorUtilities {
    static func fnv1a64(_ text: String) -> UInt64 {
        var hash: UInt64 = 0xCBF2_9CE4_8422_2325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash &*= 0x0100_0000_01B3
        }
        return hash
    }

    static func dedupe<T, Key: Hashable>(_ values: [T], by key: (T) -> Key) -> [T] {
        var seen = Set<Key>()
        seen.reserveCapacity(values.count)
        var out: [T] = []
        out.reserveCapacity(values.count)
        for value in values where seen.insert(key(value)).inserted {
            out.append(value)
        }
        return out
    }
}
