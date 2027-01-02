import Foundation
package import SwiftSIMDMath
public import _SIMDTesting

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
        var rng = DeterministicSplitMix64(seed: Self.fnv1a64(name))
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

// MARK: - Deterministic Regime Seed Hashing

extension SIMDRegime {
    private static func fnv1a64(_ text: String) -> UInt64 {
        var hash: UInt64 = 0xCBF2_9CE4_8422_2325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash &*= 0x0100_0000_01B3
        }
        return hash
    }
}
