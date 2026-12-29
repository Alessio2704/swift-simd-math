import Foundation
package import SwiftSIMDMath
public import _SIMDTesting

// MARK: - Typed Scalar Parameter Domains

/// Mathematical domain of a scalar `Double` parameter across all operation arities.
///
/// Drives automatic IEEE-754 boundary/interior probes (replacing manual `extraPoles`),
/// derived `boundaryAnchors`, multi-decade audit sampling, and `SIMDBench` coherent/divergent tables.
public enum SIMDScalarDomain: String, Sendable, CaseIterable {
    case allFinite
    case powerOperand
    case positive
    case positiveShape
    case nonNegative
    case nonNegativeScale
    case greaterThanMinusOne
    case unitClosed
    case unitOpen
    case probabilityClosed
    case probabilityOpen
    case distributionProbability
    case zeroToTwoOpen
    case atLeastOne
    case nonPoleReal
    case nonHalfIntegerReal

    public func contains(_ x: Double) -> Bool {
        guard x.isFinite else { return false }
        return switch self {
        case .allFinite, .powerOperand: true
        case .positive, .positiveShape: x > 0.0
        case .nonNegative, .nonNegativeScale: x >= 0.0
        case .greaterThanMinusOne: x > -1.0
        case .unitClosed: x >= -1.0 && x <= 1.0
        case .unitOpen: x > -1.0 && x < 1.0
        case .probabilityClosed, .distributionProbability: x >= 0.0 && x <= 1.0
        case .probabilityOpen: x > 0.0 && x < 1.0
        case .zeroToTwoOpen: x > 0.0 && x < 2.0
        case .atLeastOne: x >= 1.0
        case .nonPoleReal: x > 0.0 || x != x.rounded(.down)

        case .nonHalfIntegerReal:
            !x.isInfinite && Swift.abs(x - (x - 0.5).rounded(.toNearestOrAwayFromZero) - 0.5) != 0.0
        }
    }

    /// Domain-specific boundary and interior values appended to `IEEE754Class.allCases`
    /// whenever `±2.5` does not exercise interior/boundary transitions.
    public var ieee754ExtraProbeValues: [Double] {
        switch self {
        case .allFinite, .positive, .nonNegative, .nonNegativeScale:
            []

        case .positiveShape:
            [0.5, 1.0]

        case .powerOperand:
            [-1e200, -3.0, -2.0, -1.0, -0.5, 0.5, 1.0, 2.0, 3.0, 1e200]

        case .greaterThanMinusOne:
            [(-1.0).nextDown, -1.0, (-1.0).nextUp, -0.5]

        case .unitClosed, .unitOpen:
            [(-1.0).nextDown, -1.0, (-1.0).nextUp, -0.5, 0.5, Double(1.0).nextDown, 1.0, Double(1.0).nextUp]

        case .probabilityClosed:
            [
                -Double.leastNonzeroMagnitude, 0.0, Double.leastNonzeroMagnitude, 0.5, Double(1.0).nextDown, 1.0,
                Double(1.0).nextUp
            ]

        case .probabilityOpen, .distributionProbability:
            [
                -Double.leastNonzeroMagnitude, 0.0, 0.5, 1.0, Double(1.0).nextUp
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

    /// Strictly interior finite representative guaranteed to satisfy `contains(defaultRepresentative)`.
    public var defaultRepresentative: Double {
        switch self {
        case .allFinite, .powerOperand, .positive, .nonNegative, .greaterThanMinusOne,
            .unitClosed, .unitOpen, .probabilityClosed, .probabilityOpen, .distributionProbability,
            .zeroToTwoOpen, .nonPoleReal:
            0.5

        case .positiveShape, .nonNegativeScale:
            2.0

        case .atLeastOne:
            1.5

        case .nonHalfIntegerReal:
            0.25
        }
    }

    /// Finite in-domain boundary and interior anchors derived directly from the domain contract.
    public var derivedBoundaryAnchors: [Double] {
        let raw: [Double] =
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

            case .positiveShape:
                [0.05, 0.5, 1.0, 2.0, 8.0, 12.0, 50.0, 150.0]

            case .nonNegative:
                [
                    0.0, Double.leastNonzeroMagnitude, Double.leastNormalMagnitude,
                    0.5, 1.0, Double.greatestFiniteMagnitude
                ]

            case .nonNegativeScale:
                [0.0, 0.05, 0.5, 1.0, 2.0, 8.0, 12.0, 50.0, 150.0]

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
                [1.0e-4, 0.01, 0.25, 0.5, 0.75, 0.99, 0.9999]

            case .distributionProbability:
                [0.0, 1.0e-3, 0.05, 0.25, 0.5, 0.75, 0.95, 0.999, 1.0]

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
                    -0x1.0p53, -0x1.0p52 - 1.0, -0x1.0p52, -0x1.0p52 + 0.25,
                    -2.25, -1.25, -1.0, -0.25, -Double.leastNonzeroMagnitude, -0.0, 0.0,
                    Double.leastNonzeroMagnitude, 0.25, 1.0, 1.25, 2.25,
                    0x1.0p52 - 0.25, 0x1.0p52, 0x1.0p52 + 1.0, 0x1.0p53
                ]
            }
        return SIMDDomainAnchorUtilities.dedupeDoubles(raw.filter { contains($0) })
    }
}

// MARK: - Domain Sampling Utilities

extension SIMDScalarDomain {
    public func sampleCoherent(
        lane: Int,
        rng: inout DeterministicSplitMix64
    ) -> Double {
        let t = (Double(lane & 7) + 0.5) / 8.0
        let jitter = (rng.nextUnitDouble() - 0.5) * 0.05
        let u = Swift.min(Swift.max(t + jitter, 0.02), 0.98)
        return self.avoidPoleIfNeeded(defaultCoherentSample(unit: u))
    }

    public func sampleDivergent(
        stratum: Int,
        rng: inout DeterministicSplitMix64
    ) -> Double {
        let raw = defaultDivergentSample(stratum: stratum & 3, rng: &rng)
        return self.avoidPoleIfNeeded(raw)
    }

    public func sampleAudit(
        count: Int,
        seed: UInt64,
        focusRange: ClosedRange<Double>?,
        anchors: [Double]
    ) -> [Double] {
        var samples: [Double] = []
        samples.reserveCapacity(count + anchors.count * 17)
        let wideAnchors = count >= 1000
        for anchor in anchors where self.contains(anchor) {
            let window = SIMDDomainSamplers.anchorULPNeighborhood(
                around: anchor, denseRadius: 8, includePrimeStrides: wideAnchors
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
                let candidate = self.sampleWideAuditCandidate(rng: &rng)
                if self.contains(candidate) { samples.append(candidate) }
            }
        }
        return samples
    }

    public func avoidPoleIfNeeded(_ x: Double) -> Double {
        switch self {
        case .nonPoleReal:
            if x <= 0.0, x == x.rounded(.down) {
                return x + 0.125
            }
            return x

        case .nonHalfIntegerReal:
            let frac = x - (x - 0.5).rounded(.toNearestOrAwayFromZero) - 0.5
            if Swift.abs(frac) == 0.0 {
                return x + 0.0625
            }
            return x

        default:
            return x
        }
    }

    private func defaultCoherentSample(unit u: Double) -> Double {
        switch self {
        case .allFinite, .powerOperand: -6.0 + 12.0 * u
        case .positive: 0.1 + 12.0 * u
        case .positiveShape: 1.25 + 6.25 * u
        case .nonNegative: 0.05 + 12.0 * u
        case .nonNegativeScale: 0.2 + 10.0 * u
        case .greaterThanMinusOne: -0.75 + 6.0 * u
        case .unitClosed, .unitOpen: -0.92 + 1.84 * u
        case .probabilityClosed, .probabilityOpen, .distributionProbability: 0.04 + 0.92 * u
        case .zeroToTwoOpen: 0.1 + 1.8 * u
        case .atLeastOne: 1.05 + 10.0 * u
        case .nonPoleReal: 0.35 + 10.0 * u
        case .nonHalfIntegerReal: -3.1 + 6.2 * u
        }
    }

    private func defaultDivergentSample(stratum: Int, rng: inout DeterministicSplitMix64) -> Double {
        let sign: Double = (rng.nextUInt64() & 1) == 0 ? 1.0 : -1.0
        switch self {
        case .allFinite, .powerOperand:
            return switch stratum {
            case 0: sign * rng.nextUnitDouble() * 0.25
            case 1: sign * rng.nextUnitDouble() * 4.0
            case 2: sign * rng.nextUnitDouble() * 25.0
            default: sign * rng.nextUnitDouble() * 100.0
            }

        case .positive, .nonNegative:
            return switch stratum {
            case 0: rng.nextFiniteDouble(exponent: -1023 - Int(rng.nextUInt64() % 50))
            case 1: rng.nextExponentDouble(minExp: -40, maxExp: -1, signed: false)
            case 2: 0.25 + rng.nextUnitDouble() * 12.0
            default: rng.nextExponentDouble(minExp: 4, maxExp: 120, signed: false)
            }

        case .greaterThanMinusOne:
            return switch stratum {
            case 0: -0.999 + rng.nextUnitDouble() * 0.5
            case 1: -0.25 + rng.nextUnitDouble() * 0.5
            case 2: 0.5 + rng.nextUnitDouble() * 10.0
            default: rng.nextExponentDouble(minExp: 4, maxExp: 60, signed: false)
            }

        case .unitClosed, .unitOpen:
            let delta = rng.nextExponentDouble(minExp: -40, maxExp: -2, signed: false)
            return switch stratum {
            case 0: sign * delta
            case 1: sign * rng.nextUnitDouble() * 0.5
            case 2: sign * (0.5 + rng.nextUnitDouble() * 0.45)
            default: sign * (1.0 - Swift.max(delta, 1.0e-12))
            }

        case .positiveShape:
            return switch stratum {
            case 0: 1.0
            case 1: 0.1 + rng.nextUnitDouble() * 7.5
            case 2: 8.0 + rng.nextUnitDouble() * 40.0
            default: 50.0 + rng.nextUnitDouble() * 150.0
            }

        case .nonNegativeScale:
            return switch stratum {
            case 0: 0.05 + rng.nextUnitDouble() * 0.95
            case 1: 1.0 + rng.nextUnitDouble() * 11.0
            case 2: 12.0 + rng.nextUnitDouble() * 88.0
            default: 100.0 + rng.nextUnitDouble() * 300.0
            }

        case .probabilityClosed, .probabilityOpen:
            let delta = rng.nextExponentDouble(minExp: -20, maxExp: -3, signed: false)
            return switch stratum {
            case 0: Swift.max(delta, 1.0e-9)
            case 1: 0.05 + rng.nextUnitDouble() * 0.4
            case 2: 0.55 + rng.nextUnitDouble() * 0.4
            default: 1.0 - Swift.max(delta, 1.0e-9)
            }

        case .distributionProbability:
            return switch stratum {
            case 0: 1.0e-3 + rng.nextUnitDouble() * 0.049
            case 1: 0.05 + rng.nextUnitDouble() * 0.4
            case 2: 0.55 + rng.nextUnitDouble() * 0.4
            default: 0.95 + rng.nextUnitDouble() * 0.049
            }

        case .zeroToTwoOpen:
            let delta = rng.nextExponentDouble(minExp: -20, maxExp: -3, signed: false)
            return switch stratum {
            case 0: Swift.max(delta, 1.0e-9)
            case 1: 0.1 + rng.nextUnitDouble() * 0.85
            case 2: 1.05 + rng.nextUnitDouble() * 0.85
            default: 2.0 - Swift.max(delta, 1.0e-9)
            }

        case .atLeastOne:
            return switch stratum {
            case 0: 1.0 + rng.nextExponentDouble(minExp: -30, maxExp: -2, signed: false)
            case 1: 1.25 + rng.nextUnitDouble() * 4.0
            case 2: 5.0 + rng.nextUnitDouble() * 100.0
            default: rng.nextExponentDouble(minExp: 7, maxExp: 26, signed: false)
            }

        case .nonPoleReal:
            return switch stratum {
            case 0: -50.0 + rng.nextUnitDouble() * 49.5
            case 1: 0.1 + rng.nextUnitDouble() * 7.5
            case 2: 8.0 + rng.nextUnitDouble() * 80.0
            default: 88.0 + rng.nextUnitDouble() * 80.0
            }

        case .nonHalfIntegerReal:
            return switch stratum {
            case 0: sign * rng.nextUnitDouble() * 0.5
            case 1: sign * (0.6 + rng.nextUnitDouble() * 6.0)
            case 2: sign * (10.0 + rng.nextUnitDouble() * 500.0)
            default: sign * (1000.0 + rng.nextUnitDouble() * 1.0e6)
            }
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

        case .positiveShape:
            for exp in -4...7 { samples.append(rng.nextFiniteDouble(exponent: exp)) }

        case .nonNegativeScale:
            for exp in -12...8 { samples.append(rng.nextFiniteDouble(exponent: exp)) }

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
            for exp in -13...(-1) { samples.append(rng.nextFiniteDouble(exponent: exp)) }

        case .distributionProbability:
            for exp in -10...(-1) { samples.append(rng.nextFiniteDouble(exponent: exp)) }

        case .zeroToTwoOpen:
            for exp in -1074...0 { samples.append(rng.nextFiniteDouble(exponent: exp)) }

        case .atLeastOne:
            for exp in 0...1023 { samples.append(rng.nextFiniteDouble(exponent: exp)) }

        case .nonPoleReal, .nonHalfIntegerReal:
            for exp in -1074...1023 { samples.append(rng.nextFiniteDouble(exponent: exp)) }
            for exp in -1074...51 {
                let neg = -rng.nextFiniteDouble(exponent: exp)
                if self.contains(neg) { samples.append(neg) }
            }
        }
    }

    private func sampleWideAuditCandidate(rng: inout DeterministicSplitMix64) -> Double {
        let pick = rng.nextUInt64() & 3
        switch self {
        case .allFinite, .powerOperand:
            return rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true)

        case .positive, .nonNegative:
            return rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: false)

        case .positiveShape:
            return 0.05 + rng.nextExponentDouble(minExp: -4, maxExp: 7, signed: false)

        case .nonNegativeScale:
            return rng.nextExponentDouble(minExp: -12, maxExp: 8, signed: false)

        case .greaterThanMinusOne:
            if pick == 0 {
                return -1.0 + rng.nextExponentDouble(minExp: -52, maxExp: -1, signed: false)
            }
            if pick == 1 {
                return -rng.nextUnitDouble()
            }
            return rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: false)

        case .unitClosed, .unitOpen:
            if pick < 2 {
                return rng.nextSignedUnitDouble()
            }
            let delta = rng.nextExponentDouble(minExp: -52, maxExp: -1, signed: false)
            let mag = pick == 2 ? delta : (1.0 - delta)
            return (rng.nextUInt64() & 1) == 0 ? mag : -mag

        case .probabilityClosed:
            if pick < 2 { return rng.nextUnitDouble() }
            let delta = rng.nextExponentDouble(minExp: -52, maxExp: -1, signed: false)
            return pick == 2 ? delta : (1.0 - delta)

        case .probabilityOpen:
            return 1.0e-4 + rng.nextUnitDouble() * 0.9998

        case .distributionProbability:
            return 1.0e-3 + rng.nextUnitDouble() * 0.998

        case .zeroToTwoOpen:
            if pick < 2 { return rng.nextUnitDouble() * 2.0 }
            let delta = rng.nextExponentDouble(minExp: -52, maxExp: -1, signed: false)
            return pick == 2 ? delta : (2.0 - delta)

        case .atLeastOne:
            if pick == 0 { return 1.0 + rng.nextExponentDouble(minExp: -52, maxExp: 4, signed: false) }
            return rng.nextExponentDouble(minExp: 0, maxExp: 1023, signed: false)

        case .nonPoleReal, .nonHalfIntegerReal:
            if pick == 0 {
                return rng.nextExponentDouble(minExp: -40, maxExp: 8, signed: true)
            }
            return rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true)
        }
    }
}

// MARK: - Threshold Probes & Stable Anchor Deduplication

/// Kernel piecewise cutoff whose immediate IEEE-754 neighbors (`nextDown`, exact, `nextUp`)
/// are automatically injected into `criticalAnchors`.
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
        Self(kind: .symmetric(cutoff.value))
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
        return SIMDDomainAnchorUtilities.dedupeDoubles(raw.filter(\.isFinite))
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

enum SIMDDomainAnchorUtilities {
    static func fnv1a64(_ text: String) -> UInt64 {
        var hash: UInt64 = 0xCBF2_9CE4_8422_2325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash &*= 0x0100_0000_01B3
        }
        return hash
    }

    static func dedupeDoubles(_ values: [Double]) -> [Double] {
        var seen = Set<UInt64>()
        seen.reserveCapacity(values.count)
        var out: [Double] = []
        out.reserveCapacity(values.count)
        for val in values where seen.insert(val.bitPattern).inserted {
            out.append(val)
        }
        return out
    }

    static func dedupePairs(_ values: [(Double, Double)]) -> [(Double, Double)] {
        var seen = Set<String>()
        seen.reserveCapacity(values.count)
        var out: [(Double, Double)] = []
        out.reserveCapacity(values.count)
        for pair in values where seen.insert("\(pair.0.bitPattern):\(pair.1.bitPattern)").inserted {
            out.append(pair)
        }
        return out
    }

    static func dedupeTriplets(_ values: [(Double, Double, Double)]) -> [(Double, Double, Double)] {
        var seen = Set<String>()
        seen.reserveCapacity(values.count)
        var out: [(Double, Double, Double)] = []
        out.reserveCapacity(values.count)
        for trip in values {
            let key = "\(trip.0.bitPattern):\(trip.1.bitPattern):\(trip.2.bitPattern)"
            if seen.insert(key).inserted { out.append(trip) }
        }
        return out
    }
}
