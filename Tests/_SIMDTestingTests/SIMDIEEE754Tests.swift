import Testing
import _SIMDTesting

@Suite("IEEE-754 Binary64 Partition, Matchers & ULP Probes")
struct SIMDIEEE754Tests {
    @Test("IEEE754Class 10-class representatives belong strictly to their stated classes")
    func verifyIEEE754ClassRepresentatives() {
        #expect(IEEE754Class.allCases.count == 10)
        #expect(IEEE754Class.negativeInfinity.representative == -.infinity)
        #expect(IEEE754Class.positiveInfinity.representative == .infinity)
        #expect(IEEE754Class.negativeNormal.representative.isNormal && IEEE754Class.negativeNormal.representative < 0.0)
        #expect(IEEE754Class.positiveNormal.representative.isNormal && IEEE754Class.positiveNormal.representative > 0.0)
        #expect(IEEE754Class.negativeZero.representative.bitPattern == (-0.0).bitPattern)
        #expect(IEEE754Class.positiveZero.representative.bitPattern == (0.0).bitPattern)
        #expect(
            IEEE754Class.negativeSubnormal.representative.isSubnormal
                && IEEE754Class.negativeSubnormal.representative < 0.0)
        #expect(
            IEEE754Class.positiveSubnormal.representative.isSubnormal
                && IEEE754Class.positiveSubnormal.representative > 0.0)
        #expect(IEEE754Class.quietNaN.representative.isNaN && !IEEE754Class.quietNaN.representative.isSignalingNaN)
        #expect(IEEE754Class.signalingNaN.representative.isSignalingNaN)
    }

    @Test("ExpectedIEEE754Result.fromOracle and matches enforce all semantic IEEE-754 result cases")
    func verifyExpectedIEEE754ResultMatcher() {
        #expect(ExpectedIEEE754Result.fromOracle(.nan, maxULP: 2).matches(.nan))
        #expect(!ExpectedIEEE754Result.fromOracle(.nan, maxULP: 2).matches(SIMDIEEE754.canonicalSignalingNaN))
        #expect(!ExpectedIEEE754Result.fromOracle(.nan, maxULP: 2).matches(0.0))

        let sNaNExpected = ExpectedIEEE754Result.fromOracle(SIMDIEEE754.canonicalSignalingNaN, maxULP: 0)
        #expect(sNaNExpected.matches(SIMDIEEE754.canonicalSignalingNaN))
        #expect(!sNaNExpected.matches(.nan))
        #expect(!sNaNExpected.matches(0.0))

        #expect(ExpectedIEEE754Result.anyNaN.matches(.nan))
        #expect(ExpectedIEEE754Result.anyNaN.matches(SIMDIEEE754.canonicalSignalingNaN))
        #expect(!ExpectedIEEE754Result.anyNaN.matches(0.0))

        #expect(ExpectedIEEE754Result.fromOracle(.infinity, maxULP: 2).matches(.infinity))
        #expect(!ExpectedIEEE754Result.fromOracle(.infinity, maxULP: 2).matches(-.infinity))
        #expect(ExpectedIEEE754Result.fromOracle(-.infinity, maxULP: 2).matches(-.infinity))
        #expect(!ExpectedIEEE754Result.fromOracle(-.infinity, maxULP: 2).matches(.infinity))

        #expect(ExpectedIEEE754Result.fromOracle(0.0, maxULP: 2).matches(0.0))
        #expect(!ExpectedIEEE754Result.fromOracle(0.0, maxULP: 2).matches(-0.0))
        #expect(ExpectedIEEE754Result.fromOracle(-0.0, maxULP: 2).matches(-0.0))
        #expect(!ExpectedIEEE754Result.fromOracle(-0.0, maxULP: 2).matches(0.0))

        // Exact zero checks sign bit; exact finite rejects 1-ULP drift
        #expect(ExpectedIEEE754Result.exact(-0.0).matches(-0.0))
        #expect(!ExpectedIEEE754Result.exact(-0.0).matches(0.0))
        #expect(ExpectedIEEE754Result.exact(2.0).matches(2.0))
        #expect(!ExpectedIEEE754Result.exact(2.0).matches((2.0).nextUp))

        // Finite ULP bound rejects non-finite and > maxULP
        let fin = ExpectedIEEE754Result.fromOracle(3.0, maxULP: 1)
        #expect(fin.matches((3.0).nextUp))
        #expect(!fin.matches((3.0).nextUp.nextUp))
        #expect(!fin.matches(.infinity))
        #expect(!fin.matches(.nan))

        // Subnormal case requires actual.isSubnormal AND <= maxULP
        let sub = Double.leastNonzeroMagnitude * 4.0
        let subExpected = ExpectedIEEE754Result.fromOracle(sub, maxULP: 1)
        #expect(subExpected.matches(sub))
        #expect(subExpected.matches(sub.nextUp))
        #expect(!subExpected.matches(sub.nextUp.nextUp))
        #expect(!subExpected.matches(0.0))
        #expect(!subExpected.matches(Double.leastNormalMagnitude))

        #expect(ExpectedIEEE754Result.anyFinite.matches(1.0))
        #expect(!ExpectedIEEE754Result.anyFinite.matches(.infinity))
        #expect(!ExpectedIEEE754Result.anyFinite.matches(.nan))
        #expect(ExpectedIEEE754Result.anySubnormal.matches(sub))
        #expect(!ExpectedIEEE754Result.anySubnormal.matches(1.0))
    }

    @Test("SIMDIEEE754.ulpDistance and matchesReference enforce ULP bounds, signed zeros, NaNs, and infinities")
    func verifyGoldenReferenceMatchers() {
        #expect(SIMDIEEE754.bitIdenticalOrBothNaN(.nan, SIMDIEEE754.canonicalSignalingNaN))
        #expect(!SIMDIEEE754.bitIdenticalOrBothNaN(0.0, -0.0))

        // Exact, 1-ULP, k-ULP, and cross-zero ULP distances
        #expect(SIMDIEEE754.ulpDistance(1.0, 1.0) == 0)
        #expect(SIMDIEEE754.ulpDistance(0.0, -0.0) == 0)
        #expect(SIMDIEEE754.ulpDistance(1.0, (1.0).nextUp) == 1)
        #expect(SIMDIEEE754.ulpDistance(1.0, (1.0).nextDown) == 1)
        #expect(SIMDIEEE754.ulpDistance(0.0, Double.leastNonzeroMagnitude) == 1)
        #expect(SIMDIEEE754.ulpDistance(Double.leastNormalMagnitude.nextDown, Double.leastNormalMagnitude) == 1)
        #expect(SIMDIEEE754.ulpDistance(-Double.leastNonzeroMagnitude, Double.leastNonzeroMagnitude) == 2)

        // ULP threshold boundary (accept <= maxULP, reject maxULP + 1)
        let refBits = (1.0).bitPattern
        #expect(SIMDIEEE754.matchesReference((1.0).nextUp.nextUp, expectedBits: refBits, maxULP: 2))
        #expect(!SIMDIEEE754.matchesReference((1.0).nextUp.nextUp.nextUp, expectedBits: refBits, maxULP: 2))

        // Signed zeros MUST match sign bit strictly
        #expect(SIMDIEEE754.matchesReference(0.0, expectedBits: (0.0).bitPattern, maxULP: 0))
        #expect(SIMDIEEE754.matchesReference(-0.0, expectedBits: (-0.0).bitPattern, maxULP: 0))
        #expect(!SIMDIEEE754.matchesReference(0.0, expectedBits: (-0.0).bitPattern, maxULP: 4))
        #expect(!SIMDIEEE754.matchesReference(-0.0, expectedBits: (0.0).bitPattern, maxULP: 4))

        // NaN (quiet & signaling) and signed infinities
        let qNaNBits = Double.nan.bitPattern
        let sNaN = SIMDIEEE754.canonicalSignalingNaN
        #expect(SIMDIEEE754.matchesReference(.nan, expectedBits: qNaNBits, maxULP: 0))
        #expect(SIMDIEEE754.matchesReference(sNaN, expectedBits: qNaNBits, maxULP: 0))
        #expect(!SIMDIEEE754.matchesReference(1.0, expectedBits: qNaNBits, maxULP: 4))
        #expect(!SIMDIEEE754.matchesReference(.nan, expectedBits: refBits, maxULP: 4))
        #expect(SIMDIEEE754.matchesReference(.infinity, expectedBits: Double.infinity.bitPattern, maxULP: 0))
        #expect(!SIMDIEEE754.matchesReference(-.infinity, expectedBits: Double.infinity.bitPattern, maxULP: 4))
        #expect(!SIMDIEEE754.matchesReference(.infinity, expectedBits: refBits, maxULP: 4))
    }

    @Test("SIMDIEEE754.matchesSpecialOrFinite detects signed-zero flips, NaN/Inf mismatches, and exact ULP distances")
    func verifyIEEE754MatcherSemantics() {
        let zeroExact = SIMDIEEE754.matchesSpecialOrFinite(actual: 0.0, expected: 0.0)
        #expect(!zeroExact.isSpecialMismatch && zeroExact.ulp == 0)
        let negZeroExact = SIMDIEEE754.matchesSpecialOrFinite(actual: -0.0, expected: -0.0)
        #expect(!negZeroExact.isSpecialMismatch && negZeroExact.ulp == 0)
        let nanMatch = SIMDIEEE754.matchesSpecialOrFinite(actual: .nan, expected: .nan)
        #expect(!nanMatch.isSpecialMismatch && nanMatch.ulp == 0)
        let posInfMatch = SIMDIEEE754.matchesSpecialOrFinite(actual: .infinity, expected: .infinity)
        #expect(!posInfMatch.isSpecialMismatch && posInfMatch.ulp == 0)

        let signedZeroFlip = SIMDIEEE754.matchesSpecialOrFinite(actual: 0.0, expected: -0.0)
        #expect(signedZeroFlip.isSpecialMismatch)
        let reverseZeroFlip = SIMDIEEE754.matchesSpecialOrFinite(actual: -0.0, expected: 0.0)
        #expect(reverseZeroFlip.isSpecialMismatch)

        #expect(SIMDIEEE754.matchesSpecialOrFinite(actual: 1.0, expected: .nan).isSpecialMismatch)
        #expect(SIMDIEEE754.matchesSpecialOrFinite(actual: .nan, expected: 1.0).isSpecialMismatch)
        #expect(SIMDIEEE754.matchesSpecialOrFinite(actual: -.infinity, expected: .infinity).isSpecialMismatch)
        #expect(SIMDIEEE754.matchesSpecialOrFinite(actual: .infinity, expected: 1.0).isSpecialMismatch)

        let oneULP = SIMDIEEE754.matchesSpecialOrFinite(actual: (1.0).nextUp, expected: 1.0)
        #expect(!oneULP.isSpecialMismatch && oneULP.ulp == 1)
        let threeULP = SIMDIEEE754.matchesSpecialOrFinite(actual: (1.0).nextUp.nextUp.nextUp, expected: 1.0)
        #expect(!threeULP.isSpecialMismatch && threeULP.ulp == 3)
        let crossZero = SIMDIEEE754.matchesSpecialOrFinite(
            actual: Double.leastNonzeroMagnitude,
            expected: -Double.leastNonzeroMagnitude
        )
        #expect(!crossZero.isSpecialMismatch && crossZero.ulp == 2)
    }

    @Test("denseULPWindow and anchorULPNeighborhood cover centers, subnormals, exact radii, and clamping")
    func verifyULPNeighborhoodProbes() {
        let zeroWindow = SIMDIEEE754.anchorULPNeighborhood(
            around: 0.0, denseRadius: 32, includePrimeStrides: true)
        #expect(zeroWindow.count == 65 + 2 * 402)
        #expect(zeroWindow.contains(0.0))
        #expect(zeroWindow.contains(Double.leastNonzeroMagnitude))
        #expect(zeroWindow.contains(-Double.leastNonzeroMagnitude))
        #expect(zeroWindow.contains { $0 < 0.0 } && zeroWindow.contains { $0 > 0.0 })

        let window = SIMDIEEE754.denseULPWindow(around: 1.0, radius: 4)
        #expect(window.count == 9)
        #expect(window.first == 1.0)
        #expect(window.contains((1.0).nextUp))
        #expect(window.contains((1.0).nextDown))

        #expect(SIMDIEEE754.denseULPWindow(around: .infinity, radius: 4) == [.infinity])
        #expect(SIMDIEEE754.denseULPWindow(around: .nan, radius: 4).first?.isNaN == true)

        let narrow = SIMDIEEE754.anchorULPNeighborhood(
            around: 1.0, denseRadius: 8, includePrimeStrides: false)
        #expect(narrow.count == 17)

        let wideExactRadius = SIMDIEEE754.anchorULPNeighborhood(
            around: 0.0, denseRadius: 8, includePrimeStrides: true)
        #expect(wideExactRadius.count == 17 + 2 * 402)
        #expect(wideExactRadius.allSatisfy { $0.isFinite })
        #expect(wideExactRadius.contains { $0 < 0.0 } && wideExactRadius.contains { $0 > 0.0 })

        for extreme in [Double.greatestFiniteMagnitude, -Double.greatestFiniteMagnitude] {
            for includeStrides in [false, true] {
                let probe = SIMDIEEE754.anchorULPNeighborhood(
                    around: extreme, denseRadius: 8, includePrimeStrides: includeStrides)
                #expect(probe.contains(extreme))
                #expect(probe.allSatisfy { $0.isFinite && Swift.abs($0) <= Double.greatestFiniteMagnitude })
            }
        }
    }
}

extension SIMDIEEE754Tests {
    @Test("DualOutput and DualExpectedIEEE754Result enforce component-wise bit-identity and matching")
    func verifyDualOutputAndExpectation() {
        let pair = DualOutput(first: .nan, second: -0.0)
        #expect(pair.isBitIdenticalOrBothNaN(to: DualOutput(first: SIMDIEEE754.canonicalSignalingNaN, second: -0.0)))
        #expect(!pair.isBitIdenticalOrBothNaN(to: DualOutput(first: .nan, second: 0.0)))
        #expect(!pair.isBitIdenticalOrBothNaN(to: DualOutput(first: 1.0, second: -0.0)))

        let expected = DualExpectedIEEE754Result(first: .exact(1.0), second: .negativeZero)
        #expect(expected.matches(DualOutput(first: 1.0, second: -0.0)))
        #expect(!expected.matches(DualOutput(first: (1.0).nextUp, second: -0.0)))
        #expect(!expected.matches(DualOutput(first: 1.0, second: 0.0)))
    }

    @Test("stepULP moves finite values accurately, crosses zero/subnormals, saturates, and preserves non-finites")
    func verifyStepULP() {
        #expect(SIMDIEEE754.stepULP(1.0, by: 0).bitPattern == (1.0).bitPattern)
        #expect(SIMDIEEE754.stepULP(-0.0, by: 0).bitPattern == (-0.0).bitPattern)

        for center in [1.0, -1.0, Double.leastNormalMagnitude] {
            let up = SIMDIEEE754.stepULP(center, by: 5)
            let down = SIMDIEEE754.stepULP(center, by: -5)
            #expect(SIMDIEEE754.ulpDistance(center, up) == 5 && up > center)
            #expect(SIMDIEEE754.ulpDistance(center, down) == 5 && down < center)
        }

        let crossUp = SIMDIEEE754.stepULP(-Double.leastNonzeroMagnitude, by: 2)
        #expect(crossUp == Double.leastNonzeroMagnitude)
        let crossDown = SIMDIEEE754.stepULP(Double.leastNonzeroMagnitude, by: -2)
        #expect(crossDown == -Double.leastNonzeroMagnitude)

        #expect(SIMDIEEE754.stepULP(Double.greatestFiniteMagnitude, by: 3) == .infinity)
        #expect(SIMDIEEE754.stepULP(-Double.greatestFiniteMagnitude, by: -3) == -.infinity)
        #expect(SIMDIEEE754.stepULP(-Double.greatestFiniteMagnitude, by: Int.min) == -.infinity)

        for nonFinite in [Double.infinity, -.infinity, .nan, SIMDIEEE754.canonicalSignalingNaN] {
            #expect(SIMDIEEE754.stepULP(nonFinite, by: 4).bitPattern == nonFinite.bitPattern)
            #expect(SIMDIEEE754.stepULP(nonFinite, by: -4).bitPattern == nonFinite.bitPattern)
        }
    }
}
