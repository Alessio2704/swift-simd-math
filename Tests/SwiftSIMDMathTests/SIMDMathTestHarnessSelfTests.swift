import Foundation
import SwiftSIMDMathTestSupport
import Testing

@Suite("SIMDMath Test Harness Self-Tests: Catalog Parser & Metadata")
struct SIMDMathTestHarnessSelfTests {
    @Test("SIMDUnarySpec.matchesGoldenVector enforces negative near-zero absolute tolerance only where contracted")
    func verifyUnaryOperationGoldenVectorContract() {
        let negNearZero = UnaryGoldenVector(
            inputBits: (-2.7467848223885483).bitPattern,
            expectedBits: (-0.00171104624200304).bitPattern,
            maxULP: 4,
            label: "lgamma-near-zero"
        )
        let withinAbsTol = negNearZero.expected + 4.0 * Double.ulpOfOne
        let beyondAbsTol = negNearZero.expected + 5.0 * Double.ulpOfOne
        #expect(SIMDUnaryOperation.lgamma.spec.matchesGoldenVector(negNearZero, actual: withinAbsTol))
        #expect(!SIMDUnaryOperation.lgamma.spec.matchesGoldenVector(negNearZero, actual: beyondAbsTol))
        #expect(!SIMDUnaryOperation.exp.spec.matchesGoldenVector(negNearZero, actual: withinAbsTol))

        // |expected| >= 0.5 or non-negative input must NOT waive > maxULP error
        let negAboveThreshold = UnaryGoldenVector(
            inputBits: (-2.5).bitPattern,
            expectedBits: (0.5).bitPattern,
            maxULP: 4,
            label: "above-threshold"
        )
        #expect(
            !SIMDUnaryOperation.lgamma.spec.matchesGoldenVector(
                negAboveThreshold, actual: 0.5 + 4.0 * Double.ulpOfOne)
        )

        let posNearZero = UnaryGoldenVector(
            inputBits: (1.0).bitPattern,
            expectedBits: (0.001).bitPattern,
            maxULP: 4,
            label: "positive-input"
        )
        #expect(!SIMDUnaryOperation.lgamma.spec.matchesGoldenVector(posNearZero, actual: 0.001 + 4.0 * Double.ulpOfOne))

        // Signed zeros, NaNs, and infinities remain strictly enforced
        let negZeroVec = UnaryGoldenVector(
            inputBits: (-2.0).bitPattern,
            expectedBits: (-0.0).bitPattern,
            maxULP: 4,
            label: "neg-zero"
        )
        #expect(SIMDUnaryOperation.lgamma.spec.matchesGoldenVector(negZeroVec, actual: -0.0))
        #expect(!SIMDUnaryOperation.lgamma.spec.matchesGoldenVector(negZeroVec, actual: 0.0))
        #expect(!SIMDUnaryOperation.lgamma.spec.matchesGoldenVector(negNearZero, actual: .nan))
        #expect(!SIMDUnaryOperation.lgamma.spec.matchesGoldenVector(negNearZero, actual: .infinity))
    }

    @Test("ExpectedIEEE754Result.fromOracle and matches enforce all 8 semantic IEEE-754 result cases")
    func verifyExpectedIEEE754ResultMatcher() {
        #expect(ExpectedIEEE754Result.fromOracle(.nan, maxULP: 2).matches(.nan))
        #expect(!ExpectedIEEE754Result.fromOracle(.nan, maxULP: 2).matches(0.0))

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

    @Test("Catalog parser strips comments, classifies all categories, and catches missing/unknown widths & arities")
    func verifyCatalogParserOnSyntheticSwiftSources() throws {
        let syntheticSource = """
            // public static func commentedLine(_ x: SIMD2<Double>) -> SIMD2<Double> { x }
            /*
               public static func commentedBlock(_ x: SIMD2<Double>) -> SIMD2<Double> { x }
            */
            extension SIMDMath {
                public static func myUnary(_ x: Double) -> Double { x }
                public static func myUnary(_ x: SIMD2<Double>) -> SIMD2<Double> { x }
                public static func myUnary(_ x: SIMD4<Double>) -> SIMD4<Double> { x }
                public static func myUnary(_ x: SIMD8<Double>) -> SIMD8<Double> { x }

                public static func myBinary(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> { a + b }
                public static func myBinary(_ a: SIMD4<Double>, _ b: SIMD4<Double>) -> SIMD4<Double> { a + b }

                public static func myTernary(
                    _ a: SIMD2<Double>,
                    _ b: SIMD2<Double>,
                    _ c: SIMD2<Double>
                ) -> SIMD2<Double> { a + b + c }

                public static func myDual(_ x: Double) -> (first: Double, second: Double) { (x, x) }
                public static func myDual(_ x: SIMD4<Double>) -> (first: SIMD4<Double>, second: SIMD4<Double>) { (x, x) }

                public static func myBadScalar(_ x: Float) -> Float { x }
                public static func myWide(_ x: SIMD16<Double>) -> SIMD16<Double> { x }
                public static func myFloat(_ x: SIMD4<Float>) -> SIMD4<Float> { x }
                public static func myQuat(
                    _ a: SIMD2<Double>, _ b: SIMD2<Double>, _ c: SIMD2<Double>, _ d: SIMD2<Double>
                ) -> SIMD2<Double> { a + b + c + d }

                public static func myTriple(
                    _ x: SIMD2<Double>
                ) -> (a: SIMD2<Double>, b: SIMD2<Double>, c: SIMD2<Double>) { (x, x, x) }
            }
            """

        let discovered = try SIMDMathCatalogCoverageTests.discoverPublicOperations(
            inSources: [(fileName: "Synthetic.swift", source: syntheticSource)]
        )

        // Comments must not produce phantom operations
        #expect(discovered["commentedLine"] == nil)
        #expect(discovered["commentedBlock"] == nil)

        // Complete unary op: 1 category, all 3 widths, 0 unknown widths
        let unary = try #require(discovered["myUnary"])
        #expect(unary.categories == [.unary])
        #expect(unary.widths == SIMDMathCatalogCoverageTests.requiredWidths)
        #expect(unary.unknownWidths.isEmpty && !unary.hasUnsupportedSignature)

        // Missing SIMD8 overload detected cleanly
        let binary = try #require(discovered["myBinary"])
        #expect(binary.categories == [.binary])
        #expect(binary.widths == ["SIMD2<Double>", "SIMD4<Double>"])
        #expect(binary.widths != SIMDMathCatalogCoverageTests.requiredWidths)

        // Multi-line ternary and tuple-return dual-unary classified accurately
        let ternary = try #require(discovered["myTernary"])
        #expect(ternary.categories == [.ternary] && ternary.widths == ["SIMD2<Double>"])
        let dual = try #require(discovered["myDual"])
        #expect(dual.categories == [.dualUnary] && dual.widths == ["Double", "SIMD4<Double>"])
        #expect(dual.unknownWidths.isEmpty)

        // Uncataloged lane width (SIMD16<Double>) and scalar element types (SIMD4<Float>, Float) flagged in unknownWidths
        let badScalar = try #require(discovered["myBadScalar"])
        #expect(badScalar.unknownWidths == ["Float"])
        let wide = try #require(discovered["myWide"])
        #expect(wide.unknownWidths == ["SIMD16<Double>"])
        let floatOp = try #require(discovered["myFloat"])
        #expect(floatOp.unknownWidths == ["SIMD4<Float>"])

        // Unsupported 4-input quaternary and 3-tuple signatures flagged cleanly
        let quat = try #require(discovered["myQuat"])
        #expect(quat.hasUnsupportedSignature && quat.categories.isEmpty)
        let triple = try #require(discovered["myTriple"])
        #expect(triple.hasUnsupportedSignature && triple.categories.isEmpty)
    }

    @Test("SIMDOperationCategory, SIMDVectorWidth, and IEEE754Class metadata catalogs are self-consistent")
    func verifyMetadataCatalogInvariants() {
        let sumCount = SIMDOperationCategory.allCases.reduce(0) { $0 + $1.operationCount }
        #expect(sumCount == SIMDOperationCategory.totalOperationCount)
        for category in SIMDOperationCategory.allCases {
            #expect(category.operationNames.count == category.operationCount)
            #expect(Set(category.operationNames).count == category.operationCount)
        }
        #expect(SIMDOperation.allCases.count == SIMDOperationCategory.totalOperationCount)
        #expect(SIMDOperation.allCases.map(\.rawValue) == SIMDOperationCategory.allCases.flatMap(\.operationNames))
        #expect(SIMDOperation.allCases.allSatisfy { $0.description == $0.rawValue })

        let laneCounts = SIMDVectorWidth.allCases.map(\.laneCount)
        #expect(Set(laneCounts).count == SIMDVectorWidth.allCases.count)
        for width in SIMDVectorWidth.allCases {
            #expect(width.laneCount > 0)
            #expect(width.swiftTypeName == "SIMD\(width.laneCount)<Double>")
        }
        #expect(SIMDEvaluationWidth.allCases.map(\.laneCount) == [1, 2, 4, 8])
        for width in SIMDEvaluationWidth.allCases {
            let expectedName = width == .scalar ? "Double" : "SIMD\(width.laneCount)<Double>"
            #expect(width.swiftTypeName == expectedName)
        }

        // Verify IEEE-754 10-class representatives truly belong to their stated classes
        #expect(IEEE754Class.negativeInfinity.representative == -.infinity)
        #expect(IEEE754Class.positiveInfinity.representative == .infinity)
        #expect(IEEE754Class.negativeZero.representative.bitPattern == (-0.0).bitPattern)
        #expect(IEEE754Class.positiveZero.representative.bitPattern == (0.0).bitPattern)
        #expect(IEEE754Class.negativeSubnormal.representative.isSubnormal)
        #expect(IEEE754Class.positiveSubnormal.representative.isSubnormal)
        #expect(IEEE754Class.quietNaN.representative.isNaN && !IEEE754Class.quietNaN.representative.isSignalingNaN)
        #expect(IEEE754Class.signalingNaN.representative.isSignalingNaN)
    }
}

@Suite("SIMDMath Invariant Harness Self-Tests: Codomain, Domains & Shared Contracts")
struct SIMDMathInvariantHarnessSelfTests {
    @Test("SIMDCodomain and SIMDUnaryDomain enforce exact boundaries and NaN rules")
    func verifyDomainAndCodomainBoundaries() {
        #expect(SIMDCodomain.unbounded.contains(-Double.greatestFiniteMagnitude))
        #expect(SIMDCodomain.unbounded.contains(.nan))

        #expect(SIMDCodomain.nonNegative.contains(0.0))
        #expect(SIMDCodomain.nonNegative.contains(-0.0))
        #expect(!SIMDCodomain.nonNegative.contains(-Double.leastNonzeroMagnitude))
        #expect(SIMDCodomain.nonNegative.contains(.nan))

        #expect(SIMDCodomain.atLeast(1.0).contains(1.0))
        #expect(!SIMDCodomain.atLeast(1.0).contains(1.0.nextDown))

        #expect(SIMDCodomain.closed(-1.0...1.0).contains(-1.0))
        #expect(SIMDCodomain.closed(-1.0...1.0).contains(1.0))
        #expect(!SIMDCodomain.closed(-1.0...1.0).contains(1.0.nextUp))
        #expect(!SIMDCodomain.closed(-1.0...1.0).contains((-1.0).nextDown))

        #expect(SIMDCodomain.halfOpenUpper(low: 0.0, high: 1.0).contains(0.0))
        #expect(SIMDCodomain.halfOpenUpper(low: 0.0, high: 1.0).contains(1.0.nextDown))
        #expect(!SIMDCodomain.halfOpenUpper(low: 0.0, high: 1.0).contains(1.0))

        #expect(SIMDCodomain.discreteSet([-1.0, 0.0, 1.0]).contains(-1.0))
        #expect(SIMDCodomain.discreteSet([-1.0, 0.0, 1.0]).contains(-0.0))
        #expect(!SIMDCodomain.discreteSet([-1.0, 0.0, 1.0]).contains(0.5))

        #expect(SIMDUnaryDomain.positive.contains(1.0) && !SIMDUnaryDomain.positive.contains(0.0))
        #expect(
            SIMDUnaryDomain.greaterThanMinusOne.contains(-0.5) && !SIMDUnaryDomain.greaterThanMinusOne.contains(-1.0))
        #expect(SIMDUnaryDomain.unitClosed.contains(-1.0) && SIMDUnaryDomain.unitClosed.contains(1.0))
        #expect(!SIMDUnaryDomain.unitOpen.contains(1.0) && SIMDUnaryDomain.unitOpen.contains(1.0.nextDown))
        #expect(SIMDUnaryDomain.atLeastOne.contains(1.0) && !SIMDUnaryDomain.atLeastOne.contains(1.0.nextDown))
        #expect(SIMDUnaryDomain.nonPoleReal.contains(-0.5) && !SIMDUnaryDomain.nonPoleReal.contains(-1.0))
    }

    @Test("Shared ULP neighborhood, bit-identity helper, exact oracles, and 43-op contracts are consistent")
    func verifySharedContractsAndOracles() {
        let window = SIMDDomainSamplers.anchorULPNeighborhood(around: 0.0, denseRadius: 32, includePrimeStrides: true)
        #expect(window.contains(0.0))
        #expect(window.contains(Double.leastNonzeroMagnitude))
        #expect(window.contains(-Double.leastNonzeroMagnitude))
        #expect(window.contains { $0 < 0.0 } && window.contains { $0 > 0.0 })

        #expect(SIMDIEEE754.bitIdenticalOrBothNaN(.nan, SIMDIEEE754.canonicalSignalingNaN))
        #expect(!SIMDIEEE754.bitIdenticalOrBothNaN(0.0, -0.0))
        #expect(SIMDExactReferenceOracles.abs(-0.0).bitPattern == (0.0).bitPattern)
        #expect(SIMDExactReferenceOracles.sign(-2.0) == -1.0 && SIMDExactReferenceOracles.sign(.nan) == 0.0)
        #expect(SIMDExactReferenceOracles.fract(-0.0).bitPattern == (0.0).bitPattern)
        #expect(SIMDExactReferenceOracles.step(1.0.nextDown, edge: 1.0) == 0.0)
        #expect(SIMDExactReferenceOracles.clamp(5.0, min: -1.0, max: 1.0) == 1.0)
        #expect(SIMDExactReferenceOracles.clamp(.nan, min: -1.0, max: 1.0).isNaN)
        #expect(SIMDExactReferenceOracles.mix(1.0, 5.0, t: 0.5) == 3.0)
        #expect(SIMDExactReferenceOracles.smoothstep(0.5, edge0: 0.0, edge1: 1.0) == 0.5)

        for op in SIMDOperation.allCases {
            switch op {
            case .unary(let u):
                #expect(!u.spec.criticalAnchors.isEmpty && u.spec.maxULP <= 8)

            case .binary(let b):
                #expect(!b.spec.criticalAnchors.isEmpty && b.spec.maxULP <= 8)

            case .ternary(let t):
                #expect(!t.spec.criticalAnchors.isEmpty && t.spec.maxULP <= 8)

            case .dualUnary(let d):
                #expect(!d.spec.criticalAnchors.isEmpty && d.spec.maxULP <= 8)
            }
        }
    }

    @Test("DeterministicSplitMix64 is reproducible and stays within declared numeric bounds")
    func verifySplitMix64ReproducibilityAndBounds() {
        var rngA = DeterministicSplitMix64(seed: 0xDEAD_BEEF_1234_5678)
        var rngB = DeterministicSplitMix64(seed: 0xDEAD_BEEF_1234_5678)

        for _ in 0..<256 {
            #expect(rngA.nextUInt64() == rngB.nextUInt64())
            let unit = rngA.nextUnitDouble()
            #expect(unit >= 0.0 && unit < 1.0)
            let signedUnit = rngA.nextSignedUnitDouble()
            #expect(signedUnit >= -1.0 && signedUnit < 1.0)
            _ = rngB.nextUnitDouble()
            _ = rngB.nextSignedUnitDouble()
        }
    }

    @Test("denseULPWindow preserves center, produces symmetric finite neighbors, and handles non-finite inputs")
    func verifyDenseULPWindow() {
        let window = SIMDDomainSamplers.denseULPWindow(around: 1.0, radius: 4)
        #expect(window.count == 9)
        #expect(window.first == 1.0)
        #expect(window.contains((1.0).nextUp))
        #expect(window.contains((1.0).nextDown))

        #expect(SIMDDomainSamplers.denseULPWindow(around: .infinity, radius: 4) == [.infinity])
        #expect(SIMDDomainSamplers.denseULPWindow(around: .nan, radius: 4).first?.isNaN == true)

        let narrow = SIMDDomainSamplers.anchorULPNeighborhood(
            around: 1.0, denseRadius: 8, includePrimeStrides: false)
        #expect(narrow.count == 17)

        let wideZero = SIMDDomainSamplers.anchorULPNeighborhood(
            around: 0.0, denseRadius: 8, includePrimeStrides: true)
        #expect(wideZero.count > 800)
        #expect(wideZero.allSatisfy { $0.isFinite })
        #expect(wideZero.contains { $0 < 0.0 } && wideZero.contains { $0 > 0.0 })
    }
}

@Suite("SIMDMath Test Harness Self-Tests: IEEE-754 Special & Finite Matcher")
struct SIMDMathSpecialOrFiniteMatcherTests {
    @Test("SIMDIEEE754.ulpDistance and matchesReference enforce ULP bounds, signed zeros, NaNs, and infinities")
    func verifyGoldenReferenceMatchers() {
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
        let qNaNBits = SIMDIEEE754.canonicalQuietNaNBits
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
        // Exact matches
        let zeroExact = SIMDIEEE754.matchesSpecialOrFinite(actual: 0.0, expected: 0.0)
        #expect(!zeroExact.isSpecialMismatch && zeroExact.ulp == 0)
        let negZeroExact = SIMDIEEE754.matchesSpecialOrFinite(actual: -0.0, expected: -0.0)
        #expect(!negZeroExact.isSpecialMismatch && negZeroExact.ulp == 0)
        let nanMatch = SIMDIEEE754.matchesSpecialOrFinite(actual: .nan, expected: .nan)
        #expect(!nanMatch.isSpecialMismatch && nanMatch.ulp == 0)
        let posInfMatch = SIMDIEEE754.matchesSpecialOrFinite(actual: .infinity, expected: .infinity)
        #expect(!posInfMatch.isSpecialMismatch && posInfMatch.ulp == 0)

        // Signed-zero flip MUST be flagged as a special mismatch
        let signedZeroFlip = SIMDIEEE754.matchesSpecialOrFinite(actual: 0.0, expected: -0.0)
        #expect(signedZeroFlip.isSpecialMismatch)
        let reverseZeroFlip = SIMDIEEE754.matchesSpecialOrFinite(actual: -0.0, expected: 0.0)
        #expect(reverseZeroFlip.isSpecialMismatch)

        // Special-value mismatches
        #expect(SIMDIEEE754.matchesSpecialOrFinite(actual: 1.0, expected: .nan).isSpecialMismatch)
        #expect(SIMDIEEE754.matchesSpecialOrFinite(actual: .nan, expected: 1.0).isSpecialMismatch)
        #expect(SIMDIEEE754.matchesSpecialOrFinite(actual: -.infinity, expected: .infinity).isSpecialMismatch)
        #expect(SIMDIEEE754.matchesSpecialOrFinite(actual: .infinity, expected: 1.0).isSpecialMismatch)

        // Exact ULP distances including 1-ULP, 3-ULP, and crossing zero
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

    @Test("Binary, ternary, and dual-unary specs enforce matchesGoldenVector ULP and component contracts")
    func verifyMultiArityGoldenVectorContract() {
        let binVec = BinaryGoldenVector(
            firstInputBits: (3.0).bitPattern,
            secondInputBits: (4.0).bitPattern,
            expectedBits: (5.0).bitPattern,
            maxULP: 1,
            label: "hypot-3-4"
        )
        #expect(SIMDBinaryOperation.hypot.spec.matchesGoldenVector(binVec, actual: (5.0).nextUp))
        #expect(!SIMDBinaryOperation.hypot.spec.matchesGoldenVector(binVec, actual: (5.0).nextUp.nextUp))

        let ternVec = TernaryGoldenVector(
            firstInputBits: (1.0).bitPattern,
            secondInputBits: (5.0).bitPattern,
            thirdInputBits: (0.5).bitPattern,
            expectedBits: (3.0).bitPattern,
            maxULP: 0,
            label: "mix-half"
        )
        #expect(SIMDTernaryOperation.mix.spec.matchesGoldenVector(ternVec, actual: 3.0))
        #expect(!SIMDTernaryOperation.mix.spec.matchesGoldenVector(ternVec, actual: (3.0).nextUp))

        let dualVec = DualUnaryGoldenVector(
            inputBits: (0.0).bitPattern,
            expectedFirstBits: (0.0).bitPattern,
            expectedSecondBits: (1.0).bitPattern,
            maxULP: 1,
            label: "sincos-zero"
        )
        #expect(
            SIMDDualUnaryOperation.sincos.spec.matchesGoldenVector(
                dualVec, actual: DualOutput(first: 0.0, second: (1.0).nextUp)))
        #expect(
            !SIMDDualUnaryOperation.sincos.spec.matchesGoldenVector(
                dualVec, actual: DualOutput(first: -0.0, second: 1.0)))
        #expect(
            !SIMDDualUnaryOperation.sincos.spec.matchesGoldenVector(
                dualVec, actual: DualOutput(first: 0.0, second: (1.0).nextUp.nextUp)))
    }

    @Test("SIMDOperation hardwareComplexity metadata matches the audited hardware-trivial set")
    func verifyHardwareComplexityMetadataConsistency() {
        let expectedTrivial: Set<SIMDOperation> = [
            .unary(.abs), .unary(.rsqrt), .unary(.sign), .unary(.fract),
            .binary(.min), .binary(.max), .binary(.step),
            .ternary(.clamp), .ternary(.mix), .ternary(.smoothstep)
        ]
        let trivialOps = SIMDOperation.allCases.filter(\.isHardwareTrivial)
        let algorithmicOps = SIMDOperation.allCases.filter { !$0.isHardwareTrivial }
        #expect(Set(trivialOps) == expectedTrivial)
        #expect(trivialOps.count + algorithmicOps.count == SIMDOperation.allCases.count)
        for op in trivialOps {
            #expect(op.hardwareComplexity == .hardwareTrivial)
        }
        for op in algorithmicOps {
            #expect(op.hardwareComplexity == .algorithmic)
        }
    }
}
