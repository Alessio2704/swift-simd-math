import SwiftSIMDMathTestSupport
import Testing
import _SIMDTesting

@Suite("SIMDScalarDomain: Membership, Probes & Points of Interest")
struct SIMDScalarDomainContractSelfTests {
    @Test("All domains reject NaN, signaling NaN, and infinities", arguments: SIMDScalarDomain.allCases)
    func verifyNonFiniteRejection(domain: SIMDScalarDomain) {
        let nonFiniteValues: [Double] = [
            .nan,
            SIMDIEEE754.canonicalSignalingNaN,
            .infinity,
            -.infinity
        ]
        for value in nonFiniteValues {
            #expect(!domain.contains(value), "\(domain) must reject non-finite \(value)")
        }
    }

    @Test("Every domain enforces exact interior, endpoint, nextDown/nextUp, zero, and pole boundaries")
    func verifyExactMembershipBoundaries() {
        for domain in SIMDScalarDomain.allCases {
            switch domain {
            case .allFinite, .powerOperand:
                #expect(domain.contains(-Double.greatestFiniteMagnitude))
                #expect(domain.contains(-0.0) && domain.contains(0.0))
                #expect(domain.contains(Double.greatestFiniteMagnitude))

            case .positive:
                #expect(!domain.contains(-Double.leastNonzeroMagnitude))
                #expect(!domain.contains(-0.0) && !domain.contains(0.0))
                #expect(domain.contains(Double.leastNonzeroMagnitude))
                #expect(domain.contains(Double.greatestFiniteMagnitude))

            case .nonNegative:
                #expect(!domain.contains(-Double.leastNonzeroMagnitude))
                #expect(domain.contains(-0.0) && domain.contains(0.0))
                #expect(domain.contains(Double.greatestFiniteMagnitude))

            case .greaterThanMinusOne:
                #expect(!domain.contains((-1.0).nextDown) && !domain.contains(-1.0))
                #expect(domain.contains((-1.0).nextUp))
                #expect(domain.contains(-0.0) && domain.contains(0.0))
                #expect(domain.contains(Double.greatestFiniteMagnitude))

            case .unitClosed:
                #expect(!domain.contains((-1.0).nextDown) && domain.contains(-1.0))
                #expect(domain.contains(-0.0) && domain.contains(0.0))
                #expect(domain.contains(1.0) && !domain.contains(Double(1.0).nextUp))

            case .unitOpen:
                #expect(!domain.contains(-1.0) && domain.contains((-1.0).nextUp))
                #expect(domain.contains(-0.0) && domain.contains(0.0))
                #expect(domain.contains(Double(1.0).nextDown) && !domain.contains(1.0))

            case .probabilityClosed:
                #expect(!domain.contains(-Double.leastNonzeroMagnitude))
                #expect(domain.contains(-0.0) && domain.contains(0.0))
                #expect(domain.contains(1.0) && !domain.contains(Double(1.0).nextUp))

            case .probabilityOpen:
                #expect(!domain.contains(-0.0) && !domain.contains(0.0))
                #expect(domain.contains(Double.leastNonzeroMagnitude))
                #expect(domain.contains(Double(1.0).nextDown) && !domain.contains(1.0))

            case .zeroToTwoOpen:
                #expect(!domain.contains(-0.0) && !domain.contains(0.0))
                #expect(domain.contains(Double.leastNonzeroMagnitude))
                #expect(domain.contains(1.0))
                #expect(domain.contains(Double(2.0).nextDown) && !domain.contains(2.0))

            case .atLeastOne:
                #expect(!domain.contains(Double(1.0).nextDown) && domain.contains(1.0))
                #expect(domain.contains(Double(1.0).nextUp))
                #expect(domain.contains(Double.greatestFiniteMagnitude))

            case .nonPoleReal:
                #expect(!domain.contains(-0.0) && !domain.contains(0.0))
                #expect(!domain.contains(-1.0) && !domain.contains(-2.0) && !domain.contains(-0x1.0p52))
                #expect(domain.contains(-0.5) && domain.contains(-1.5) && domain.contains(1.0))

            case .nonHalfIntegerReal:
                #expect(domain.contains(-0.0) && domain.contains(0.0) && domain.contains(0.25))
                #expect(domain.contains(1.0) && domain.contains(-1.0))
                #expect(!domain.contains(0.5) && !domain.contains(-0.5) && !domain.contains(-1.5))
                #expect(!domain.contains(0x1.0p52 - 0.5) && !domain.contains(-(0x1.0p52 - 0.5)))
                #expect(domain.contains(0x1.0p52) && domain.contains(-0x1.0p52))
            }
        }
    }

    @Test("Every domain declares valid, unique IEEE-754 boundary and pole probes")
    func verifyIEEE754BoundaryAndPoleProbes() {
        for domain in SIMDScalarDomain.allCases {
            let probes = domain.ieee754BoundaryAndPoleProbes
            #expect(probes.allSatisfy { $0.isFinite }, "\(domain) probe list must be finite")
            #expect(
                Set(probes.map(\.bitPattern)).count == probes.count,
                "\(domain) probe list must have unique bit patterns"
            )
            switch domain {
            case .allFinite, .positive, .nonNegative:
                #expect(probes.isEmpty, "\(domain) should rely on base IEEE754Class probes")

            case .powerOperand:
                for expected in [-1.0e200, -3.0, -2.0, -1.0, -0.5, 0.5, 1.0, 2.0, 3.0, 1.0e200] {
                    #expect(probes.contains(expected), ".powerOperand missing \(expected)")
                }

            case .greaterThanMinusOne, .unitClosed, .unitOpen, .probabilityClosed,
                .probabilityOpen, .zeroToTwoOpen, .atLeastOne, .nonPoleReal, .nonHalfIntegerReal:
                #expect(!probes.isEmpty, "\(domain) must declare boundary/pole probes")
                #expect(
                    probes.contains { domain.contains($0) },
                    "\(domain) probes must include at least one in-domain value"
                )
                #expect(
                    probes.contains { !domain.contains($0) },
                    "\(domain) probes must include at least one out-of-domain or pole value"
                )
            }
        }
        #expect(SIMDScalarDomain.greaterThanMinusOne.ieee754BoundaryAndPoleProbes.contains(-1.0))
        #expect(SIMDScalarDomain.unitClosed.ieee754BoundaryAndPoleProbes.contains(1.0))
        #expect(SIMDScalarDomain.unitOpen.ieee754BoundaryAndPoleProbes.contains((-1.0).nextDown))
        #expect(SIMDScalarDomain.probabilityClosed.ieee754BoundaryAndPoleProbes.contains(0.0))
        #expect(SIMDScalarDomain.probabilityOpen.ieee754BoundaryAndPoleProbes.contains(1.0))
        #expect(SIMDScalarDomain.zeroToTwoOpen.ieee754BoundaryAndPoleProbes.contains(2.0))
        #expect(SIMDScalarDomain.atLeastOne.ieee754BoundaryAndPoleProbes.contains(Double(1.0).nextDown))
        #expect(SIMDScalarDomain.nonPoleReal.ieee754BoundaryAndPoleProbes.contains(-2.0))
        #expect(SIMDScalarDomain.nonHalfIntegerReal.ieee754BoundaryAndPoleProbes.contains(0.5))
    }

    @Test("Every domain declares a finite safeInteriorPoint and unique in-domain pointsOfInterest")
    func verifySafeInteriorAndPointsOfInterest() {
        for domain in SIMDScalarDomain.allCases {
            #expect(domain.safeInteriorPoint.isFinite, "\(domain) safeInteriorPoint must be finite")
            #expect(domain.contains(domain.safeInteriorPoint), "\(domain) safeInteriorPoint out of domain")
            let points = domain.inDomainPointsOfInterest
            #expect(!points.isEmpty, "\(domain) inDomainPointsOfInterest empty")
            #expect(points.allSatisfy { domain.contains($0) }, "\(domain) inDomainPointsOfInterest out of domain")
            #expect(
                Set(points.map(\.bitPattern)).count == points.count,
                "\(domain) inDomainPointsOfInterest contains duplicate bit patterns"
            )
        }
    }
}

@Suite("SIMDScalarDomain: Benchmark & Full-Domain Samplers")
struct SIMDScalarDomainSamplerSelfTests {
    @Test("sampleCoherentBenchmarkLane is deterministic, wraps lanes mod 8, varies, and stays in-domain")
    func verifyCoherentBenchmarkLane() {
        for domain in SIMDScalarDomain.allCases {
            var rngA = DeterministicSplitMix64(seed: 0xC04E_0001)
            var rngB = DeterministicSplitMix64(seed: 0xC04E_0001)
            var rngWrap = DeterministicSplitMix64(seed: 0xC04E_0001)
            var lanes: [Double] = []
            lanes.reserveCapacity(8)
            for lane in 0..<8 {
                let first = domain.sampleCoherentBenchmarkLane(lane: lane, rng: &rngA)
                let second = domain.sampleCoherentBenchmarkLane(lane: lane, rng: &rngB)
                let wrapped = domain.sampleCoherentBenchmarkLane(lane: lane + 8, rng: &rngWrap)
                #expect(first.bitPattern == second.bitPattern, "\(domain) coherent lane \(lane) not deterministic")
                #expect(first.bitPattern == wrapped.bitPattern, "\(domain) coherent lane \(lane) did not wrap")
                #expect(domain.contains(first), "\(domain) coherent lane \(lane) out of domain \(first)")
                lanes.append(first)
            }
            #expect(Set(lanes.map(\.bitPattern)).count >= 4, "\(domain) coherent lanes collapsed")
        }
    }

    @Test("divergentBenchmarkStrata are deterministic, uniquely named, in-domain, and hit target regions")
    func verifyDivergentBenchmarkStrata() {
        for domain in SIMDScalarDomain.allCases {
            let strata = domain.divergentBenchmarkStrata
            #expect(!strata.isEmpty, "\(domain) divergentBenchmarkStrata empty")
            #expect(
                Set(strata.map(\.name)).count == strata.count && strata.allSatisfy { !$0.name.isEmpty },
                "\(domain) divergentBenchmarkStrata names must be non-empty and unique"
            )
            for stratum in strata {
                var rngA = DeterministicSplitMix64(seed: 0xBEEF_0001)
                var rngB = DeterministicSplitMix64(seed: 0xBEEF_0001)
                for _ in 0..<32 {
                    let first = stratum.sample(&rngA)
                    let second = stratum.sample(&rngB)
                    #expect(first.bitPattern == second.bitPattern, "\(domain) '\(stratum.name)' not deterministic")
                    #expect(domain.contains(first), "\(domain) '\(stratum.name)' out of domain \(first)")
                }
            }
        }

        var checkRng = DeterministicSplitMix64(seed: 0x57AA_7A01)
        let posSub = SIMDScalarDomain.positive.divergentBenchmarkStrata.first { $0.name == "subnormal" }
        #expect(posSub != nil)
        if let posSub {
            for _ in 0..<16 { #expect(posSub.sample(&checkRng).isSubnormal) }
        }
        let nonPoleNeg = SIMDScalarDomain.nonPoleReal.divergentBenchmarkStrata.first { stratum in
            stratum.name == "negative(-50..-0.5)"
        }
        #expect(nonPoleNeg != nil)
        if let nonPoleNeg {
            for _ in 0..<16 { #expect(nonPoleNeg.sample(&checkRng) < 0.0) }
        }
        let gtNear = SIMDScalarDomain.greaterThanMinusOne.divergentBenchmarkStrata.first { stratum in
            stratum.name == "nearMinusOne"
        }
        #expect(gtNear != nil)
        if let gtNear {
            for _ in 0..<16 {
                let val = gtNear.sample(&checkRng)
                #expect(val > -1.0 && val < -0.4)
            }
        }
        let unitEdge = SIMDScalarDomain.unitOpen.divergentBenchmarkStrata.first { $0.name == "nearUnitEdge" }
        #expect(unitEdge != nil)
        if let unitEdge {
            for _ in 0..<16 {
                let mag = Swift.abs(unitEdge.sample(&checkRng))
                #expect(mag > 0.5 && mag < 1.0)
            }
        }
        let probOne = SIMDScalarDomain.probabilityOpen.divergentBenchmarkStrata.first { $0.name == "nearOne" }
        #expect(probOne != nil)
        if let probOne {
            for _ in 0..<16 {
                let val = probOne.sample(&checkRng)
                #expect(val > 0.7 && val < 1.0)
            }
        }
        let allFiniteMed = SIMDScalarDomain.allFinite.divergentBenchmarkStrata.first { $0.name == "medium(|x|<=25)" }
        #expect(allFiniteMed != nil)
        if let allFiniteMed {
            let draws = (0..<64).map { _ in allFiniteMed.sample(&checkRng) }
            #expect(draws.contains { $0 < 0.0 } && draws.contains { $0 > 0.0 })
        }
    }

    @Test("sampleFullDomain is deterministic, stays in-domain, and covers all mixture regions")
    func verifyFullDomainMixture() {
        var rng = DeterministicSplitMix64(seed: 0xD0A1_1111)
        var samplesByDomain: [SIMDScalarDomain: [Double]] = [:]
        for domain in SIMDScalarDomain.allCases {
            var detA = DeterministicSplitMix64(seed: 0xD0A1_2222)
            var detB = DeterministicSplitMix64(seed: 0xD0A1_2222)
            for _ in 0..<64 {
                #expect(
                    domain.sampleFullDomain(rng: &detA).bitPattern
                        == domain.sampleFullDomain(rng: &detB).bitPattern,
                    "\(domain) sampleFullDomain not deterministic"
                )
            }
            var draws: [Double] = []
            draws.reserveCapacity(512)
            for _ in 0..<512 {
                let sample = domain.sampleFullDomain(rng: &rng)
                #expect(domain.contains(sample), "\(domain) sampleFullDomain emitted out-of-domain \(sample)")
                draws.append(sample)
            }
            samplesByDomain[domain] = draws
        }

        Self.verifyMixtureRegions(samplesByDomain)
    }

    private static func verifyMixtureRegions(_ samplesByDomain: [SIMDScalarDomain: [Double]]) {
        for domain in [
            SIMDScalarDomain.allFinite, .powerOperand, .nonPoleReal, .nonHalfIntegerReal
        ] {
            if let draws = samplesByDomain[domain] {
                #expect(draws.contains { $0 < 0.0 } && draws.contains { $0 > 0.0 }, "\(domain) missing sign")
                #expect(draws.contains { Swift.abs($0) < 1.0e-6 }, "\(domain) missed small scale")
                #expect(draws.contains { Swift.abs($0) > 1.0e6 }, "\(domain) missed large scale")
            }
        }
        for domain in [SIMDScalarDomain.positive, .nonNegative] {
            if let draws = samplesByDomain[domain] {
                #expect(draws.contains { $0 < 1.0e-6 }, "\(domain) missed small positive scale")
                #expect(draws.contains { $0 > 1.0e6 }, "\(domain) missed large positive scale")
            }
        }
        if let unit = samplesByDomain[.unitOpen] {
            #expect(unit.contains { Swift.abs($0) < 1.0e-4 }, ".unitOpen missed near-zero bucket")
            #expect(unit.contains { Swift.abs($0) > 0.2 && Swift.abs($0) < 0.8 }, ".unitOpen missed interior bucket")
            #expect(unit.contains { Swift.abs($0) > 0.9999 }, ".unitOpen missed near-±1 bucket")
        }
        if let prob = samplesByDomain[.probabilityOpen] {
            #expect(prob.contains { $0 < 1.0e-6 }, ".probabilityOpen missed near-0 bucket")
            #expect(prob.contains { $0 > 0.2 && $0 < 0.8 }, ".probabilityOpen missed interior bucket")
            #expect(prob.contains { $0 > 0.999999 }, ".probabilityOpen missed near-1 bucket")
        }
        if let zeroTwo = samplesByDomain[.zeroToTwoOpen] {
            #expect(zeroTwo.contains { $0 < 1.0e-4 }, ".zeroToTwoOpen missed near-0 bucket")
            #expect(zeroTwo.contains { $0 > 0.5 && $0 < 1.5 }, ".zeroToTwoOpen missed interior bucket")
            #expect(zeroTwo.contains { $0 > 1.9999 }, ".zeroToTwoOpen missed near-2 bucket")
        }
        if let gtNegOne = samplesByDomain[.greaterThanMinusOne] {
            #expect(gtNegOne.contains { $0 < -0.99 }, ".greaterThanMinusOne missed near--1 bucket")
            #expect(gtNegOne.contains { $0 > -0.8 && $0 < 0.0 }, ".greaterThanMinusOne missed (-1, 0) bucket")
            #expect(gtNegOne.contains { $0 > 100.0 }, ".greaterThanMinusOne missed large positive bucket")
        }
        if let geOne = samplesByDomain[.atLeastOne] {
            #expect(geOne.contains { $0 < 1.01 }, ".atLeastOne missed near-1 bucket")
            #expect(geOne.contains { $0 > 1.0e6 }, ".atLeastOne missed large bucket")
        }
    }
}

@Suite("SIMDScalarDomain: Stratified Corpus & Exhaustive Exponent Coverage")
struct SIMDScalarDomainCorpusSelfTests {
    @Test("sampleStratifiedCorpus honors determinism, focusRange, filtering, budget, and wideAnchors")
    func verifyStratifiedCorpusContracts() {
        for (index, domain) in SIMDScalarDomain.allCases.enumerated() {
            let seed = 0x517C_C1B7_2722_0A95 &+ UInt64(index)
            let points = domain.inDomainPointsOfInterest
            let nilFirst = domain.sampleStratifiedCorpus(
                count: 600, seed: seed, focusRange: nil, pointsOfInterest: points + [.nan, .infinity]
            )
            let nilSecond = domain.sampleStratifiedCorpus(
                count: 600, seed: seed, focusRange: nil, pointsOfInterest: points + [.nan, .infinity]
            )
            #expect(nilFirst.map(\.bitPattern) == nilSecond.map(\.bitPattern), "\(domain) not reproducible")
            #expect(nilFirst.allSatisfy { domain.contains($0) }, "\(domain) emitted out-of-domain sample")
            let outputBits = Set(nilFirst.map(\.bitPattern))
            for point in points {
                #expect(outputBits.contains(point.bitPattern), "\(domain) dropped point of interest \(point)")
            }

            let focused = domain.sampleStratifiedCorpus(
                count: 600, seed: seed, focusRange: (-20.0)...20.0, pointsOfInterest: points
            )
            #expect(focused.allSatisfy { domain.contains($0) }, "\(domain) focused corpus out of domain")
        }

        let large = SIMDScalarDomain.allFinite.sampleStratifiedCorpus(
            count: 6000, seed: 0xAA01, focusRange: nil, pointsOfInterest: []
        )
        #expect(large.count >= 6000)

        let focusedAllFinite = SIMDScalarDomain.allFinite.sampleStratifiedCorpus(
            count: 6000, seed: 0xAA02, focusRange: 10.0...11.0, pointsOfInterest: []
        )
        let unfocusedInBand = large.filter { $0 >= 10.0 && $0 <= 11.0 }.count
        let focusedInBand = focusedAllFinite.filter { $0 >= 10.0 && $0 <= 11.0 }.count
        #expect(focusedInBand > 1000 && unfocusedInBand < 100)

        let narrowAnchor = SIMDScalarDomain.positive.sampleStratifiedCorpus(
            count: 999, seed: 0xAA03, focusRange: nil, pointsOfInterest: [1.0]
        )
        let wideAnchor = SIMDScalarDomain.positive.sampleStratifiedCorpus(
            count: 1000, seed: 0xAA03, focusRange: nil, pointsOfInterest: [1.0]
        )
        let narrowNearOne = narrowAnchor.filter { Swift.abs($0 - 1.0) < 1.0e-10 }.count
        let wideNearOne = wideAnchor.filter { Swift.abs($0 - 1.0) < 1.0e-10 }.count
        #expect(wideNearOne > narrowNearOne)
    }

    @Test("Every domain sweeps every valid unbiased IEEE-754 exponent bin")
    func verifyExhaustiveUnbiasedExponentSweep() {
        func unbiasedExponent(_ x: Double) -> Int {
            let biased = Int((x.bitPattern & 0x7FF0_0000_0000_0000) >> 52)
            if biased == 0 {
                let mant = x.bitPattern & 0x000F_FFFF_FFFF_FFFF
                return mant == 0 ? Int.min : -1075 + (64 - mant.leadingZeroBitCount)
            }
            return biased - 1023
        }

        for domain in SIMDScalarDomain.allCases {
            let samples = domain.sampleStratifiedCorpus(
                count: 600, seed: 0xE701_0001, focusRange: nil, pointsOfInterest: []
            )
            let posExps = Set(samples.filter { $0 > 0.0 }.map(unbiasedExponent))
            let negExps = Set(samples.filter { $0 < 0.0 }.map(unbiasedExponent))
            switch domain {
            case .allFinite, .powerOperand:
                #expect(Set(-1074...1023).isSubset(of: posExps), "\(domain) missing +exp")
                #expect(Set(-1074...1023).isSubset(of: negExps), "\(domain) missing -exp")

            case .positive, .nonNegative:
                #expect(Set(-1074...1023).isSubset(of: posExps), "\(domain) missing +exp")

            case .greaterThanMinusOne:
                #expect(Set(-1074...1023).isSubset(of: posExps), "\(domain) missing +exp")
                #expect(Set(-1074...(-1)).isSubset(of: negExps), "\(domain) missing -exp")

            case .unitClosed, .unitOpen:
                #expect(Set(-1074...(-1)).isSubset(of: posExps), "\(domain) missing +exp")
                #expect(Set(-1074...(-1)).isSubset(of: negExps), "\(domain) missing -exp")

            case .probabilityClosed:
                #expect(Set(-1074...(-1)).isSubset(of: posExps), "\(domain) missing +exp")

            case .probabilityOpen:
                #expect(Set(-1074...(-1)).isSubset(of: posExps), "\(domain) missing +exp")
                let oneMinusExps = Set(samples.filter { $0 > 0.5 && $0 < 1.0 }.map { unbiasedExponent(1.0 - $0) })
                #expect(Set(-53...(-2)).isSubset(of: oneMinusExps), ".probabilityOpen missing 1-2^exp sweep")

            case .zeroToTwoOpen:
                #expect(Set(-1074...0).isSubset(of: posExps), "\(domain) missing +exp")

            case .atLeastOne:
                #expect(Set(0...1023).isSubset(of: posExps), "\(domain) missing +exp")

            case .nonPoleReal, .nonHalfIntegerReal:
                #expect(Set(-1074...1023).isSubset(of: posExps), "\(domain) missing +exp")
                #expect(Set(-1074...51).isSubset(of: negExps), "\(domain) missing -exp")
            }
        }
    }

    @Test("SIMDDomainContract and DualCodomain enforce axes and component-wise containment")
    func verifyCompositeDomainAndCodomainContracts() {
        for scalar in SIMDScalarDomain.allCases {
            #expect(scalar.axes == [scalar])
        }

        let bin = BinaryDomain(.probabilityOpen, .positive)
        #expect(bin.axes == [.probabilityOpen, .positive])
        #expect(bin.contains(BinaryInput(a: 0.5, b: 2.0)))
        #expect(!bin.contains(BinaryInput(a: 0.0, b: 2.0)))
        #expect(!bin.contains(BinaryInput(a: 0.5, b: -1.0)))

        let trip = TernaryDomain(.probabilityClosed, .positive, .atLeastOne)
        #expect(trip.axes == [.probabilityClosed, .positive, .atLeastOne])
        #expect(trip.contains(TernaryInput(a: 0.0, b: 1.0, c: 1.0)))
        #expect(!trip.contains(TernaryInput(a: 1.5, b: 1.0, c: 1.0)))
        #expect(!trip.contains(TernaryInput(a: 0.5, b: 0.0, c: 1.0)))
        #expect(!trip.contains(TernaryInput(a: 0.5, b: 1.0, c: 0.5)))

        let dual = DualCodomain(first: .closed(-1.0...1.0), second: .nonNegative)
        #expect(dual.contains(DualOutput(first: -1.0, second: 0.0)))
        #expect(dual.contains(DualOutput(first: .nan, second: .nan)))
        #expect(!dual.contains(DualOutput(first: 1.5, second: 0.0)))
        #expect(!dual.contains(DualOutput(first: 0.0, second: -0.5)))

        let baseCount = IEEE754Class.allCases.count
        for scalar in SIMDScalarDomain.allCases {
            let probes = scalar.ieee754ProbeInputs
            #expect(Set(probes.map(\.bitPattern)).count == probes.count)
            #expect(probes.count >= baseCount)
            for rep in IEEE754Class.allCases.map(\.representative) {
                #expect(probes.contains { $0.bitPattern == rep.bitPattern })
            }
            for extra in scalar.ieee754BoundaryAndPoleProbes {
                #expect(probes.contains { $0.bitPattern == extra.bitPattern })
            }
        }
        let binProbes = bin.ieee754ProbeInputs
        #expect(binProbes.count == bin.a.ieee754ProbeInputs.count * bin.b.ieee754ProbeInputs.count)
        #expect(
            Set(binProbes.map { "\($0.a.bitPattern):\($0.b.bitPattern)" }).count == binProbes.count
        )
        let tripProbes = trip.ieee754ProbeInputs
        #expect(tripProbes.count >= baseCount * baseCount * baseCount)
        #expect(
            Set(tripProbes.map { "\($0.a.bitPattern):\($0.b.bitPattern):\($0.c.bitPattern)" }).count
                == tripProbes.count
        )
    }
}
