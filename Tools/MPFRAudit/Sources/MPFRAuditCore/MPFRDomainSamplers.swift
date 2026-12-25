import Foundation
import SwiftSIMDMathTestSupport
import _SIMDIEEE754Testing

// MARK: - Domain-Aware Stratified IEEE-754 Samplers for MPFR Audits

package enum MPFRDomainSamplers: Sendable {
    package static func stratifiedExponents(
        seed: UInt64,
        count: Int,
        minExp: Int,
        maxExp: Int,
        signed: Bool,
        anchors: [Double]
    ) -> [Double] {
        var samples: [Double] = []
        samples.reserveCapacity(count + anchors.count * 17)
        let wideAnchors = count >= 1000
        for anchor in anchors {
            let window = SIMDDomainSamplers.anchorULPNeighborhood(
                around: anchor, denseRadius: 8, includePrimeStrides: wideAnchors)
            if signed {
                samples.append(contentsOf: window)
            } else {
                samples.append(contentsOf: window.filter { $0 >= 0.0 })
            }
        }
        var rng = DeterministicSplitMix64(seed: seed)
        // Stratified sweep across all exponents in [minExp, maxExp]
        let expSpan = maxExp - minExp + 1
        let perExp = Swift.max(1, count / Swift.max(1, expSpan * 2))
        for exp in minExp...maxExp {
            for _ in 0..<perExp {
                let val = rng.nextFiniteDouble(exponent: exp)
                samples.append(val)
                if signed { samples.append(-val) }
            }
        }
        while samples.count < count {
            samples.append(rng.nextExponentDouble(minExp: minExp, maxExp: maxExp, signed: signed))
        }
        return samples
    }

    static func uniformInterval(
        seed: UInt64,
        count: Int,
        low: Double,
        high: Double,
        anchors: [Double]
    ) -> [Double] {
        var samples: [Double] = []
        samples.reserveCapacity(count + anchors.count * 17)
        let wideAnchors = count >= 1000
        for anchor in anchors {
            samples.append(
                contentsOf: SIMDDomainSamplers.anchorULPNeighborhood(
                    around: anchor, denseRadius: 8, includePrimeStrides: wideAnchors))
        }
        var rng = DeterministicSplitMix64(seed: seed)
        let span = high - low
        while samples.count < count {
            samples.append(low + rng.nextUnitDouble() * span)
        }
        return samples
    }

    package static func unitIntervalAndEdges(seed: UInt64, count: Int, includeEndpoints: Bool, anchors: [Double])
        -> [Double]
    {
        var samples: [Double] = []
        samples.reserveCapacity(count + anchors.count * 17)
        let wideAnchors = count >= 1000
        for anchor in anchors {
            for val in SIMDDomainSamplers.anchorULPNeighborhood(
                around: anchor, denseRadius: 12, includePrimeStrides: wideAnchors)
            {
                let inRange = includeEndpoints ? Swift.abs(val) <= 1.0 : Swift.abs(val) < 1.0
                if inRange { samples.append(val) }
            }
        }
        var rng = DeterministicSplitMix64(seed: seed)
        for exp in -1074...(-1) {
            let val = rng.nextFiniteDouble(exponent: exp)
            samples.append(val)
            samples.append(-val)
        }
        let half = count / 2
        for _ in 0..<half {
            let val = rng.nextSignedUnitDouble()
            if includeEndpoints || Swift.abs(val) < 1.0 { samples.append(val) }
        }
        while samples.count < count {
            // Focus densely near 0 and near ±1 where inverse trig/hyperbolic derivatives diverge
            let delta = rng.nextExponentDouble(minExp: -52, maxExp: -1, signed: false)
            let val = (rng.nextUInt64() & 1) == 0 ? delta : (1.0 - delta)
            let signedVal = (rng.nextUInt64() & 2) == 0 ? val : -val
            if includeEndpoints ? Swift.abs(signedVal) <= 1.0 : Swift.abs(signedVal) < 1.0 {
                samples.append(signedVal)
            }
        }
        return samples
    }

    package static func atLeastOneAndEdge(seed: UInt64, count: Int, anchors: [Double]) -> [Double] {
        var samples: [Double] = []
        samples.reserveCapacity(count + anchors.count * 17)
        let wideAnchors = count >= 1000
        for anchor in anchors {
            for val in SIMDDomainSamplers.anchorULPNeighborhood(
                around: anchor, denseRadius: 12, includePrimeStrides: wideAnchors)
            where val >= 1.0 {
                samples.append(val)
            }
        }
        var rng = DeterministicSplitMix64(seed: seed)
        for exp in 0...1023 {
            samples.append(Double(sign: .plus, exponent: exp, significand: rng.nextSignificand()))
        }
        let nearOne = count / 3
        for _ in 0..<nearOne {
            samples.append(1.0 + rng.nextExponentDouble(minExp: -52, maxExp: 4, signed: false))
        }
        while samples.count < count {
            samples.append(rng.nextExponentDouble(minExp: 0, maxExp: 1023, signed: false))
        }
        return samples
    }

    package static func nonPoleReals(seed: UInt64, count: Int, minX: Double, maxX: Double, anchors: [Double])
        -> [Double]
    {
        var samples: [Double] = []
        samples.reserveCapacity(count + anchors.count * 17)
        let wideAnchors = count >= 1000
        for anchor in anchors {
            for val in SIMDDomainSamplers.anchorULPNeighborhood(
                around: anchor, denseRadius: 8, includePrimeStrides: wideAnchors)
            {
                if val > 0.0 || val != val.rounded(.down) { samples.append(val) }
            }
        }
        var rng = DeterministicSplitMix64(seed: seed)
        for exp in -1074...1023 {
            samples.append(rng.nextFiniteDouble(exponent: exp))
        }
        for exp in -1074...51 {
            let neg: Double
            if exp >= 0 {
                let fracBits = (rng.nextUInt64() >> 12) | 1
                let sig = 1.0 + Double(fracBits) * 0x1.0p-52
                neg = -Double(sign: .plus, exponent: exp, significand: sig)
            } else {
                neg = -rng.nextFiniteDouble(exponent: exp)
            }
            if neg != neg.rounded(.down) {
                samples.append(neg)
            }
        }
        let negCount = count / 4
        for _ in 0..<negCount {
            let candidate = minX + rng.nextUnitDouble() * (-minX)
            if candidate != candidate.rounded(.down) { samples.append(candidate) }
        }
        while samples.count < count {
            if (rng.nextUInt64() & 3) == 0 {
                let wide = (rng.nextUInt64() & 4) == 0
                samples.append(
                    rng.nextExponentDouble(
                        minExp: wide ? -1074 : -40, maxExp: wide ? 1023 : 7, signed: false))
            } else {
                samples.append(rng.nextUnitDouble() * maxX)
            }
        }
        return samples
    }
}
