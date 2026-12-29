import Foundation
import SwiftSIMDMath
import SwiftSIMDMathTestSupport
import Testing
import _SIMDTesting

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

    @Test("SIMDOperationCategory metadata catalog is self-consistent")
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
    }
}

@Suite("SIMDMath Invariant Harness Self-Tests: Codomain, Domains & Shared Contracts")
struct SIMDMathInvariantHarnessSelfTests {
    @Test("SIMDCodomain and SIMDScalarDomain enforce exact boundaries, probes, and NaN rules")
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

        #expect(SIMDScalarDomain.positive.contains(1.0) && !SIMDScalarDomain.positive.contains(0.0))
        #expect(SIMDScalarDomain.nonNegative.contains(0.0) && !SIMDScalarDomain.nonNegative.contains(-0.1))
        #expect(
            SIMDScalarDomain.greaterThanMinusOne.contains(-0.5)
                && !SIMDScalarDomain.greaterThanMinusOne.contains(-1.0))
        #expect(SIMDScalarDomain.unitClosed.contains(-1.0) && SIMDScalarDomain.unitClosed.contains(1.0))
        #expect(!SIMDScalarDomain.unitOpen.contains(1.0) && SIMDScalarDomain.unitOpen.contains(1.0.nextDown))
        #expect(SIMDScalarDomain.probabilityClosed.contains(0.0) && SIMDScalarDomain.probabilityClosed.contains(1.0))
        #expect(
            !SIMDScalarDomain.probabilityOpen.contains(0.0)
                && SIMDScalarDomain.probabilityOpen.contains(0.5))
        #expect(
            SIMDScalarDomain.zeroToTwoOpen.contains(1.0) && !SIMDScalarDomain.zeroToTwoOpen.contains(2.0))
        #expect(SIMDScalarDomain.atLeastOne.contains(1.0) && !SIMDScalarDomain.atLeastOne.contains(1.0.nextDown))
        #expect(SIMDScalarDomain.nonPoleReal.contains(-0.5) && !SIMDScalarDomain.nonPoleReal.contains(-1.0))
        #expect(
            SIMDScalarDomain.nonHalfIntegerReal.contains(0.25)
                && !SIMDScalarDomain.nonHalfIntegerReal.contains(0.5)
                && !SIMDScalarDomain.nonHalfIntegerReal.contains(-1.5))

        for domain in SIMDScalarDomain.allCases {
            #expect(domain.contains(domain.defaultRepresentative), "\(domain) defaultRepresentative invalid")
            #expect(!domain.derivedBoundaryAnchors.isEmpty, "\(domain) derivedBoundaryAnchors empty")
            #expect(
                domain.derivedBoundaryAnchors.allSatisfy { domain.contains($0) },
                "\(domain) derivedBoundaryAnchors contains out-of-domain value")
        }
        #expect(SIMDThreshold(708.0).bits == 0x4086_2000_0000_0000)
        #expect(SIMDThreshold(bitPattern: 0x419F_FFFF_FFFF_FFFF).value == Double(bitPattern: 0x419F_FFFF_FFFF_FFFF))
        #expect((-SIMDThreshold(8.0)).value == -8.0)
        #expect(SIMDThreshold(8.0).splat == SIMD2<Double>(repeating: 8.0))
        #expect(SIMDThreshold(8.0).bitsSplat == SIMD2<UInt64>(repeating: Double(8.0).bitPattern))
        #expect(
            SIMDThresholdProbe.oneSided(SIMDThreshold(8.0)).probes == [Double(8.0).nextDown, 8.0, Double(8.0).nextUp])
        #expect(
            SIMDThresholdProbe.symmetric(SIMDThreshold(2.0)).probes
                == [(-2.0).nextDown, -2.0, (-2.0).nextUp, Double(2.0).nextDown, 2.0, Double(2.0).nextUp])
        #expect(SIMDScalarDomain.powerOperand.contains(-1.0e200))
        #expect(SIMDScalarDomain.powerOperand.ieee754ExtraProbeValues.contains(-1.0))
        #expect(SIMDScalarDomain.powerOperand.ieee754ExtraProbeValues.contains(2.0))
        #expect([SIMDThresholdProbe]().derivedFocusRange == nil)
        #expect([SIMDThresholdProbe.symmetric(SIMDThreshold(1.0e20))].derivedFocusRange == nil)
        #expect([SIMDThresholdProbe.oneSided(SIMDThreshold(6.0))].derivedFocusRange == (-12.0)...12.0)
        if let bounded = [SIMDThresholdProbe.oneSided(SIMDThreshold(-10.0)), .oneSided(SIMDThreshold(10.0))]
            .derivedFocusRange
        {
            #expect(bounded.lowerBound < -10.0 && bounded.upperBound > 10.0)
        } else {
            Issue.record("Expected non-nil derivedFocusRange for bounded cutoffs")
        }
        var regimeRng = DeterministicSplitMix64(seed: 0x1234_5678)
        let smallRegime = SIMDRegime.maxAbsBelow(SIMDThreshold(0x1.0p-450), name: "testSmall")
        let largeRegime = SIMDRegime.maxAbsAtLeast(SIMDThreshold(0x1.0p500), name: "testLarge")
        let symLogRegime = SIMDRegime.symmetricBetween(
            SIMDThreshold(0.5), .one, logApproachHigh: true, name: "testSymLog"
        )
        let symLinearRegime = SIMDRegime.symmetricBetween(
            SIMDThreshold(0.5), .one, closedLow: true, name: "testSymLinear"
        )
        for _ in 0..<16 {
            #expect(smallRegime.matches(smallRegime.sample(&regimeRng)))
            #expect(largeRegime.matches(largeRegime.sample(&regimeRng)))
            #expect(symLogRegime.matches(symLogRegime.sample(&regimeRng)))
            #expect(symLinearRegime.matches(symLinearRegime.sample(&regimeRng)))
        }
        #expect(SIMDUnaryOperation.sin.spec.kernelCutoffs.isEmpty)
        #expect(!SIMDUnaryOperation.sin.spec.allCutoffs.isEmpty)
        #expect(SIMDUnaryOperation.erfinv.spec.kernelCutoffs.isEmpty)
        #expect(!SIMDUnaryOperation.erfinv.spec.allCutoffs.isEmpty)
        #expect(SIMDBinaryOperation.hypot.spec.kernelCutoffs.0.isEmpty)
        #expect(SIMDBinaryOperation.hypot.spec.kernelCutoffs.1.isEmpty)
        #expect(!SIMDBinaryOperation.hypot.spec.allCutoffs.0.isEmpty)
        #expect(!SIMDBinaryOperation.hypot.spec.allCutoffs.1.isEmpty)
    }

    @Test("Exact reference oracles and operation contracts are consistent")
    func verifySharedContractsAndOracles() {
        func assertDisjointCutoffs(
            _ explicit: [SIMDThresholdProbe],
            _ derived: [SIMDThresholdProbe],
            label: String
        ) {
            let explicitBits = Set(explicit.flatMap(\.probes).map(\.bitPattern))
            let derivedBits = Set(derived.flatMap(\.probes).map(\.bitPattern))
            #expect(
                explicitBits.isDisjoint(with: derivedBits),
                "\(label) duplicates cutoff(s) across kernelCutoffs and coldPathContract"
            )
        }

        #expect(SIMDExactReferenceOracles.abs(-0.0).bitPattern == (0.0).bitPattern)
        #expect(SIMDExactReferenceOracles.sign(-2.0) == -1.0 && SIMDExactReferenceOracles.sign(.nan) == 0.0)
        #expect(SIMDExactReferenceOracles.fract(-0.0).bitPattern == (0.0).bitPattern)
        #expect(SIMDExactReferenceOracles.step(1.0.nextDown, edge: 1.0) == 0.0)
        #expect(SIMDExactReferenceOracles.clamp(5.0, min: -1.0, max: 1.0) == 1.0)
        #expect(SIMDExactReferenceOracles.clamp(.nan, min: -1.0, max: 1.0).isNaN)
        #expect(SIMDExactReferenceOracles.mix(1.0, 5.0, t: 0.5) == 3.0)
        #expect(SIMDExactReferenceOracles.smoothstep(0.5, edge0: 0.0, edge1: 1.0) == 0.5)

        for op in SIMDOperation.allCases {
            let meta = op.specMetadata
            let quality = SIMDBaseline.quality(meta.qualityBaseline)
            let performance = SIMDBaseline.performance(meta.resolvedPerformanceBaseline)
            #expect(quality.isSupported() && performance.isSupported())
            #expect(meta.maxULP <= meta.qualityBaseline.maxAllowedContractULP)
            switch op {
            case .unary(let u):
                #expect(!u.spec.criticalAnchors.isEmpty)
                assertDisjointCutoffs(
                    u.spec.kernelCutoffs,
                    u.spec.coldPathContract.derivedCutoffs(),
                    label: u.rawValue
                )

            case .binary(let b):
                #expect(!b.spec.criticalAnchors.isEmpty)
                assertDisjointCutoffs(
                    b.spec.kernelCutoffs.0,
                    b.spec.coldPathContract.derivedCutoffs(axis: 0),
                    label: "\(b.rawValue)[axis0]"
                )
                assertDisjointCutoffs(
                    b.spec.kernelCutoffs.1,
                    b.spec.coldPathContract.derivedCutoffs(axis: 1),
                    label: "\(b.rawValue)[axis1]"
                )

            case .ternary(let t):
                #expect(!t.spec.criticalAnchors.isEmpty)
                assertDisjointCutoffs(
                    t.spec.kernelCutoffs.0,
                    t.spec.coldPathContract.derivedCutoffs(axis: 0),
                    label: "\(t.rawValue)[axis0]"
                )
                assertDisjointCutoffs(
                    t.spec.kernelCutoffs.1,
                    t.spec.coldPathContract.derivedCutoffs(axis: 1),
                    label: "\(t.rawValue)[axis1]"
                )
                assertDisjointCutoffs(
                    t.spec.kernelCutoffs.2,
                    t.spec.coldPathContract.derivedCutoffs(axis: 2),
                    label: "\(t.rawValue)[axis2]"
                )

            case .dualUnary(let d):
                #expect(!d.spec.criticalAnchors.isEmpty)
                assertDisjointCutoffs(
                    d.spec.kernelCutoffs,
                    d.spec.coldPathContract.derivedCutoffs(),
                    label: d.rawValue
                )
            }
        }
    }
}

@Suite("SIMDMath Test Harness Self-Tests: Multi-Arity Golden Matchers & Hardware Complexity")
struct SIMDMathSpecialOrFiniteMatcherTests {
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
