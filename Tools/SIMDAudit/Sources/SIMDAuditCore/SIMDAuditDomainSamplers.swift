import Foundation
package import SwiftSIMDMathTestSupport
import _SIMDTesting

// MARK: - Domain-Aware Stratified IEEE-754 Samplers for Accuracy Audits

package enum SIMDAuditDomainSamplers: Sendable {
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

// MARK: - Spec-Derived Audit Sample Generators

extension SIMDAuditDomainSamplers {
    package static func unarySamples(for spec: SIMDUnarySpec, count: Int, seed: UInt64) -> [Double] {
        var samples = spec.domain.sampleAudit(
            count: count,
            seed: seed,
            focusRange: spec.allCutoffs.derivedFocusRange,
            anchors: spec.criticalAnchors
        )
        let regimes = spec.coldPathContract.allFiniteRegimes
        if !regimes.isEmpty {
            let perRegime = Swift.max(8, count / (8 * regimes.count))
            var rng = DeterministicSplitMix64(seed: seed &+ 0x517C_C1B7_2722_0A95)
            for regime in regimes {
                for _ in 0..<perRegime { samples.append(regime.sample(&rng)) }
            }
        }
        return samples
    }

    package static func dualUnarySamples(for spec: SIMDDualUnarySpec, count: Int, seed: UInt64) -> [Double] {
        var samples = spec.domain.sampleAudit(
            count: count,
            seed: seed,
            focusRange: spec.allCutoffs.derivedFocusRange,
            anchors: spec.criticalAnchors
        )
        let regimes = spec.coldPathContract.allFiniteRegimes
        if !regimes.isEmpty {
            let perRegime = Swift.max(8, count / (8 * regimes.count))
            var rng = DeterministicSplitMix64(seed: seed &+ 0x517C_C1B7_2722_0A95)
            for regime in regimes {
                for _ in 0..<perRegime { samples.append(regime.sample(&rng)) }
            }
        }
        return samples
    }

    package static func binarySamples(
        for spec: SIMDBinarySpec,
        count: Int,
        seed: UInt64,
        isPow: Bool = false
    ) -> [(Double, Double)] {
        if isPow {
            return Self.powStressSamples(spec: spec, count: count, seed: seed)
        }
        let xs = spec.domains.0.sampleAudit(
            count: count,
            seed: seed,
            focusRange: spec.allCutoffs.0.derivedFocusRange,
            anchors: spec.criticalAnchors.map(\.0)
        )
        let ys = spec.domains.1.sampleAudit(
            count: count,
            seed: seed &+ 0x9E37_79B9_7F4A_7C15,
            focusRange: spec.allCutoffs.1.derivedFocusRange,
            anchors: spec.criticalAnchors.map(\.1)
        )
        var pairs: [(Double, Double)] = []
        let target = Swift.max(count, Swift.min(xs.count, ys.count))
        pairs.reserveCapacity(target + 64)
        for idx in 0..<target {
            pairs.append((xs[idx % xs.count], ys[idx % ys.count]))
        }
        let regimes = spec.coldPathContract.allFiniteRegimes
        if !regimes.isEmpty {
            let perRegime = Swift.max(8, count / (8 * regimes.count))
            var rng = DeterministicSplitMix64(seed: seed &+ 0x517C_C1B7_2722_0A95)
            for regime in regimes {
                for _ in 0..<perRegime { pairs.append(regime.sample(&rng)) }
            }
        }
        return pairs
    }

    package static func ternarySamples(for spec: SIMDTernarySpec, count: Int, seed: UInt64) -> [(
        Double, Double, Double
    )] {
        let v0 = spec.domains.0.sampleAudit(
            count: count,
            seed: seed,
            focusRange: spec.allCutoffs.0.derivedFocusRange,
            anchors: spec.criticalAnchors.map(\.0)
        )
        let v1 = spec.domains.1.sampleAudit(
            count: count,
            seed: seed &+ 0x9E37_79B9_7F4A_7C15,
            focusRange: spec.allCutoffs.1.derivedFocusRange,
            anchors: spec.criticalAnchors.map(\.1)
        )
        let v2 = spec.domains.2.sampleAudit(
            count: count,
            seed: seed &+ 0xBF58_476D_1CE4_E5B9,
            focusRange: spec.allCutoffs.2.derivedFocusRange,
            anchors: spec.criticalAnchors.map(\.2)
        )
        var triplets: [(Double, Double, Double)] = []
        triplets.reserveCapacity(count + 64)
        for idx in 0..<count {
            triplets.append((v0[idx % v0.count], v1[idx % v1.count], v2[idx % v2.count]))
        }
        let regimes = spec.coldPathContract.allFiniteRegimes
        if !regimes.isEmpty {
            let perRegime = Swift.max(8, count / (8 * regimes.count))
            var rng = DeterministicSplitMix64(seed: seed &+ 0x517C_C1B7_2722_0A95)
            for regime in regimes {
                for _ in 0..<perRegime { triplets.append(regime.sample(&rng)) }
            }
        }
        return triplets
    }

    private static func powStressSamples(
        spec: SIMDBinarySpec,
        count: Int,
        seed: UInt64
    ) -> [(Double, Double)] {
        var rng = DeterministicSplitMix64(seed: seed)
        var pairs: [(Double, Double)] = []
        pairs.reserveCapacity(count + 512)
        for idx in 0..<256 {
            let mid = 1.0 + (Double(idx) + 0.5) / 256.0
            let target = rng.nextSignedUnitDouble() * 1018.0
            let lm = Foundation.log2(mid)
            if lm != 0.0 { pairs.append((mid, target / lm)) }
            let exp = Int(rng.nextUInt64() % 2046) - 1022
            let carry = Double(sign: .plus, exponent: exp, significand: 2.0 - (1.0 / 512.0) * rng.nextUnitDouble())
            let lc = Foundation.log2(carry)
            if lc != 0.0 { pairs.append((carry, target / lc)) }
        }
        for _ in 0..<(count / 4) {
            let x = 0.01 + rng.nextUnitDouble() * 100.0
            if x != 1.0 { pairs.append((x, (rng.nextSignedUnitDouble() * 1076.0) / Foundation.log2(x))) }
        }
        for _ in 0..<(count / 4) {
            let x = 1.0 + rng.nextSignedUnitDouble() * 0.02
            if x > 0.0, x != 1.0 { pairs.append((x, (rng.nextSignedUnitDouble() * 1076.0) / Foundation.log2(x))) }
        }
        for _ in 0..<(count / 5) {
            let x = -(0.01 + rng.nextUnitDouble() * 10.0)
            switch rng.nextUInt64() % 3 {
            case 0: pairs.append((x, Double(Int64(rng.nextUInt64() % 2000) - 1000)))

            case 1:
                let nearNegOne = -(0.9999999999999 + rng.nextUnitDouble() * 2.0e-13)
                pairs.append((nearNegOne, Double((1 << 52) + Int64(rng.nextUInt64() % 1000))))

            default: pairs.append((x, Double(Int64(rng.nextUInt64() % 100) - 50) + 0.25))
            }
        }
        for regime in spec.coldPathContract.allFiniteRegimes {
            for _ in 0..<Swift.max(8, count / 32) { pairs.append(regime.sample(&rng)) }
        }
        while pairs.count < count {
            pairs.append(
                (
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: false),
                    rng.nextSignedUnitDouble() * 4.0
                )
            )
        }
        return pairs
    }
}
