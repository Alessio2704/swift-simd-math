import Foundation
import SwiftSIMDMathTestSupport
import Testing
import _SIMDTesting

@Suite("SIMDMath Global Mathematical & Algebraic Invariants")
struct SIMDMathInvariantTests {
    // MARK: - Unary Monotonicity & Exact Odd/Even Parity

    @Test(
        "Unary codomain, monotonicity across regime boundaries, and exact odd/even parity",
        arguments: SIMDUnaryOperation.allCases
    )
    func verifyUnaryInvariants(op: SIMDUnaryOperation) {
        let inv = op.invariantSpec
        let samples = SIMDInvariantSampleFactory.unarySamples(
            for: op.spec, seed: 0xA100_0000 &+ UInt64(op.rawValue.utf8.reduce(0) { $0 &+ Int($1) })
        )
        #expect(!samples.isEmpty, "\(op) unary samples must not be empty")
        Self.verifyUnaryCodomain(op, inputs: samples, codomain: op.spec.codomain)

        if let mono = inv.monotonicity {
            #expect(!op.spec.criticalAnchors.isEmpty, "\(op) monotonic op must declare criticalAnchors")
            for anchor in op.spec.criticalAnchors where op.spec.domain.contains(anchor) {
                let window = SIMDDomainSamplers.anchorULPNeighborhood(
                    around: anchor, denseRadius: 32, includePrimeStrides: true
                ).filter { op.spec.domain.contains($0) }.sorted()
                Self.verifyUnaryCodomain(op, inputs: window, codomain: op.spec.codomain)
                Self.verifyUnaryMonotonic(op, sortedInputs: window, direction: mono)
            }
            Self.verifyUnaryMonotonic(op, sortedInputs: samples.filter { $0.isFinite }.sorted(), direction: mono)
        }

        if let parity = inv.parity {
            Self.verifyUnaryParity(op, inputs: samples, parity: parity)
        }
    }

    // MARK: - Binary Codomain, Bit-Identical Commutativity & Exact Algebraic Identities

    @Test(
        "Binary codomain, bit-identical commutativity, and exact algebraic identities",
        arguments: SIMDBinaryOperation.allCases)
    func verifyBinaryInvariants(op: SIMDBinaryOperation) {
        let inv = op.invariantSpec
        let pairs = SIMDInvariantSampleFactory.binaryPairs(
            for: op.spec, seed: 0xB200_0000 &+ UInt64(op.rawValue.utf8.reduce(0) { $0 &+ Int($1) })
        )
        #expect(!pairs.isEmpty, "\(op) binary pairs must not be empty")

        for base in stride(from: 0, to: pairs.count, by: 4) {
            let va = SIMD4((0..<4).map { pairs[(base + $0) % pairs.count].a })
            let vb = SIMD4((0..<4).map { pairs[(base + $0) % pairs.count].b })
            let ab = op.evaluate(va, vb)
            let ba = inv.isCommutative ? op.evaluate(vb, va) : .zero
            for lane in 0..<4 {
                #expect(op.spec.codomain.contains(ab[lane]), "\(op) codomain violated: \(ab[lane])")
                if inv.isCommutative {
                    #expect(
                        SIMDIEEE754.bitIdenticalOrBothNaN(ab[lane], ba[lane]),
                        "\(op) commutativity failed for (\(va[lane]), \(vb[lane]))")
                }
            }
        }

        let algebraic = inv.algebraicChecks()
        if !algebraic.isEmpty {
            Self.verifyBinaryIdentitiesAllWidths(op, checks: algebraic)
        }
    }

    // MARK: - Ternary Codomain, Bounds, Idempotence & Algebraic Identities

    @Test("Ternary codomain, bounds, idempotence, and algebraic identities", arguments: SIMDTernaryOperation.allCases)
    func verifyTernaryInvariants(op: SIMDTernaryOperation) {
        let inv = op.invariantSpec
        let triplets = SIMDInvariantSampleFactory.ternaryTriplets(
            for: op.spec, seed: 0xC300_0000 &+ UInt64(op.rawValue.utf8.reduce(0) { $0 &+ Int($1) })
        )
        #expect(!triplets.isEmpty, "\(op) ternary triplets must not be empty")

        let count = triplets.count
        for base in stride(from: 0, to: count, by: 4) {
            let vx = SIMD4((0..<4).map { triplets[(base + $0) % count].x })
            let vl = SIMD4((0..<4).map { triplets[(base + $0) % count].lower })
            let vu = SIMD4((0..<4).map { triplets[(base + $0) % count].upper })
            let out = op.evaluate(vx, vl, vu)
            let idem = inv.enforcesBoundsAndIdempotence ? op.evaluate(out, vl, vu) : .zero
            for lane in 0..<4 {
                #expect(op.spec.codomain.contains(out[lane]), "\(op) codomain violated: \(out[lane])")
                if inv.enforcesBoundsAndIdempotence {
                    #expect(SIMDIEEE754.bitIdenticalOrBothNaN(idem[lane], out[lane]), "\(op) idempotence failed")
                    if vl[lane] <= vu[lane], !out[lane].isNaN {
                        #expect(out[lane] >= vl[lane] && out[lane] <= vu[lane], "\(op) bounds failed")
                    }
                }
            }
        }

        let algebraic = inv.algebraicChecks()
        if !algebraic.isEmpty {
            Self.verifyTernaryIdentitiesAllWidths(op, checks: algebraic)
        }
    }

    // MARK: - Dual-Unary Pythagorean Identity, Parity & Unary Consistency

    @Test(
        "Dual-unary Pythagorean identity, parity, and unary sin/cos consistency",
        arguments: SIMDDualUnaryOperation.allCases
    )
    func verifyDualUnaryInvariants(op: SIMDDualUnaryOperation) {
        #expect(!op.spec.criticalAnchors.isEmpty, "\(op) criticalAnchors must not be empty")
        var inputs = SIMDInvariantSampleFactory.dualUnarySamples(
            for: op.spec, seed: 0xD400_0000 &+ UInt64(op.rawValue.utf8.reduce(0) { $0 &+ Int($1) })
        )
        #expect(!inputs.isEmpty, "\(op) dual-unary samples must not be empty")
        for anchor in op.spec.criticalAnchors {
            inputs.append(
                contentsOf: SIMDDomainSamplers.anchorULPNeighborhood(
                    around: anchor, denseRadius: 32, includePrimeStrides: true
                ).filter { op.spec.domain.contains($0) })
        }
        let (sinOp, cosOp): (SIMDUnaryOperation, SIMDUnaryOperation) =
            switch op {
            case .sincos: (.sin, .cos)
            case .sincospi: (.sinpi, .cospi)
            }

        let count = inputs.count
        for base in stride(from: 0, to: count, by: 4) {
            let v = SIMD4((0..<4).map { inputs[(base + $0) % count] })
            let (first, second) = op.evaluate(v)
            let (negFirst, negSecond) = op.evaluate(-v)
            let sinOut = sinOp.evaluate(v)
            let cosOut = cosOp.evaluate(v)
            for lane in 0..<4 {
                #expect(op.spec.codomain.first.contains(first[lane]), "\(op).first codomain violated: \(first[lane])")
                #expect(
                    op.spec.codomain.second.contains(second[lane]),
                    "\(op).second codomain violated: \(second[lane])"
                )
                let norm2 = first[lane] * first[lane] + second[lane] * second[lane]
                #expect(SIMDIEEE754.ulpDistance(norm2, 1.0) <= 4, "\(op) norm2=\(norm2) at x=\(v[lane])")
                #expect(negFirst[lane] == -first[lane], "\(op) first odd parity failed at x=\(v[lane])")
                #expect(negSecond[lane] == second[lane], "\(op) second even parity failed at x=\(v[lane])")
                #expect(
                    ExpectedIEEE754Result.fromOracle(sinOut[lane], maxULP: 2).matches(first[lane]),
                    "\(op).first != \(sinOp) at x=\(v[lane])")
                #expect(
                    ExpectedIEEE754Result.fromOracle(cosOut[lane], maxULP: 2).matches(second[lane]),
                    "\(op).second != \(cosOp) at x=\(v[lane])")
            }
        }
    }

    // MARK: - Compile-Time Exhaustive Category Coverage Gate (Zero default: Branches)

    @Test(
        "Every operation in every category has exhaustive invariant coverage",
        arguments: SIMDOperationCategory.allCases
    )
    func verifyCategoryInvariantCoverage(category: SIMDOperationCategory) {
        switch category {
        case .unary:
            for op in SIMDUnaryOperation.allCases {
                #expect(!SIMDInvariantSampleFactory.unarySamples(for: op.spec, seed: 1, count: 64).isEmpty)
            }

        case .binary:
            for op in SIMDBinaryOperation.allCases {
                #expect(!SIMDInvariantSampleFactory.binaryPairs(for: op.spec, seed: 2, count: 64).isEmpty)
            }

        case .ternary:
            for op in SIMDTernaryOperation.allCases {
                #expect(!SIMDInvariantSampleFactory.ternaryTriplets(for: op.spec, seed: 3, count: 64).isEmpty)
            }

        case .dualUnary:
            for op in SIMDDualUnaryOperation.allCases {
                #expect(!SIMDInvariantSampleFactory.dualUnarySamples(for: op.spec, seed: 4, count: 64).isEmpty)
            }
        }
    }

    @Test("Gamma Euler reflection formula and extreme asymptotic branches")
    func verifyGammaReflectionAndAsymptotics() {
        for x in [-9.0000027556, -12.25, -0.25] {
            let lhs = SIMDUnaryOperation.lgamma.evaluate(x) + SIMDUnaryOperation.lgamma.evaluate(1.0 - x)
            let sinMag = Swift.abs(SIMDUnaryOperation.sinpi.evaluate(x))
            let rhs = Foundation.log(Double.pi / sinMag)
            #expect(lhs.isFinite && rhs.isFinite)
            #expect(Swift.abs(lhs - rhs) <= 1.0e-12 * Swift.max(1.0, Swift.abs(rhs)))
        }
        let subNeg = SIMDUnaryOperation.tgamma.evaluate(-172.5)
        #expect(subNeg.isFinite && subNeg < 0.0 && subNeg.isSubnormal)

        let hugeX = 1.0e200
        let hugeLg = SIMDUnaryOperation.lgamma.evaluate(hugeX)
        let asymp = hugeX * (Foundation.log(hugeX) - 1.0)
        #expect(hugeLg.isFinite && hugeLg > 0.0)
        #expect(Swift.abs(hugeLg - asymp) <= 1.0e-12 * Swift.abs(asymp))
    }
}

// MARK: - Codomain, Monotonicity & Parity Verification Helpers

extension SIMDMathInvariantTests {
    private static func verifyUnaryCodomain(
        _ op: SIMDUnaryOperation,
        inputs: [Double],
        codomain: SIMDCodomain
    ) {
        let count = inputs.count
        for base in stride(from: 0, to: count, by: 4) {
            let v = SIMD4((0..<4).map { inputs[(base + $0) % count] })
            let out = op.evaluate(v)
            for lane in 0..<4 {
                #expect(codomain.contains(out[lane]), "\(op) codomain violated at x=\(v[lane]): \(out[lane])")
            }
        }
    }

    private static func verifyBinaryIdentitiesAllWidths(
        _ op: SIMDBinaryOperation,
        checks: [(BinaryInput, ExpectedIEEE754Result)]
    ) {
        let count = checks.count
        for width in SIMDEvaluationWidth.allCases {
            let lanes = width.laneCount
            for base in stride(from: 0, to: count, by: lanes) {
                let batch = (0..<lanes).map { checks[(base + $0) % count].0 }
                let out = op.evaluateLanes(at: width, inputs: batch)
                for lane in 0..<lanes {
                    let idx = (base + lane) % count
                    #expect(
                        checks[idx].1.matches(out[lane]),
                        "\(op) \(width.swiftTypeName) identity failed for (\(batch[lane].a), \(batch[lane].b)) -> \(out[lane])"
                    )
                }
            }
        }
    }

    private static func verifyTernaryIdentitiesAllWidths(
        _ op: SIMDTernaryOperation,
        checks: [(TernaryInput, ExpectedIEEE754Result)]
    ) {
        let count = checks.count
        for width in SIMDEvaluationWidth.allCases {
            let lanes = width.laneCount
            for base in stride(from: 0, to: count, by: lanes) {
                let batch = (0..<lanes).map { checks[(base + $0) % count].0 }
                let out = op.evaluateLanes(at: width, inputs: batch)
                for lane in 0..<lanes {
                    let idx = (base + lane) % count
                    #expect(
                        checks[idx].1.matches(out[lane]),
                        "\(op) \(width.swiftTypeName) identity failed -> \(out[lane])")
                }
            }
        }
    }

    private static func verifyUnaryMonotonic(
        _ op: SIMDUnaryOperation,
        sortedInputs: [Double],
        direction: MonotonicityInvariant
    ) {
        guard sortedInputs.count >= 2 else { return }
        var outputs: [Double] = []
        outputs.reserveCapacity(sortedInputs.count)
        let count = sortedInputs.count
        for base in stride(from: 0, to: count, by: 4) {
            let v4 = SIMD4((0..<4).map { sortedInputs[min(base + $0, count - 1)] })
            let r4 = op.evaluate(v4)
            for lane in 0..<4 where base + lane < count {
                outputs.append(r4[lane])
            }
        }
        for idx in 1..<outputs.count {
            let ok =
                direction == .nonDecreasing
                ? outputs[idx - 1] <= outputs[idx]
                : outputs[idx - 1] >= outputs[idx]
            #expect(
                ok,
                "\(op) monotonicity violated: f(\(sortedInputs[idx - 1]))=\(outputs[idx - 1]) vs f(\(sortedInputs[idx]))=\(outputs[idx])"
            )
        }
    }

    private static func verifyUnaryParity(_ op: SIMDUnaryOperation, inputs: [Double], parity: ParityInvariant) {
        let count = inputs.count
        for base in stride(from: 0, to: count, by: 4) {
            let v = SIMD4((0..<4).map { inputs[(base + $0) % count] })
            let pos = op.evaluate(v)
            let neg = op.evaluate(-v)
            for lane in 0..<4 {
                if parity == .odd {
                    #expect(neg[lane] == -pos[lane], "\(op) odd parity failed at x=\(v[lane])")
                } else if parity == .even {
                    #expect(neg[lane] == pos[lane], "\(op) even parity failed at x=\(v[lane])")
                }
            }
        }
    }
}

@Suite("SIMDMath Special-Function Cross Identities")
struct SIMDMathSpecialIdentityTests {
    @Test("erfinv satisfies round-trip and mixed-lane boundary parity across all widths")
    func verifyErfInvIdentitiesAndMixedLanes() {
        let erfPoints: [Double] = [-0.99, -0.875, -0.75, -0.5, -0.1, 0.0, 0.1, 0.5, 0.75, 0.875, 0.99]
        for width in SIMDEvaluationWidth.allCases {
            let lanes = width.laneCount
            for base in stride(from: 0, to: erfPoints.count, by: lanes) {
                let batch = (0..<lanes).map { lane in erfPoints[(lane + base) % erfPoints.count] }
                let rt = SIMDUnaryOperation.erf.evaluateLanes(
                    at: width, inputs: SIMDUnaryOperation.erfinv.evaluateLanes(at: width, inputs: batch))
                for lane in 0..<lanes {
                    #expect(
                        abs(rt[lane] - batch[lane]) <= 1.0e-14,
                        "\(width.swiftTypeName) erf(erfinv(\(batch[lane])))=\(rt[lane])")
                }
            }
        }

        let mixedPairs: [SIMD2<Double>] = [
            SIMD2(0.25, 1.0),
            SIMD2(0.75, -1.0),
            SIMD2(0.75, 2.0),
            SIMD2(0.75, 0.95),
            SIMD2(0.25, 0.95),
            SIMD2(-0.95, 0.75)
        ]
        for pair in mixedPairs {
            let got = SIMDUnaryOperation.erfinv.evaluate(pair)
            for lane in 0..<2 {
                let expected = SIMDUnaryOperation.erfinv.evaluate(pair[lane])
                if expected.isNaN {
                    #expect(got[lane].isNaN)
                } else {
                    #expect(got[lane].bitPattern == expected.bitPattern)
                }
            }
        }
    }

    @Test("Special functions satisfy erfcinv, incomplete gamma, and incomplete beta identities across all widths")
    func verifySpecialFunctionIdentities() {
        for width in SIMDEvaluationWidth.allCases {
            Self.verifyErfcInvIdentities(at: width)
            Self.verifyGammaIdentities(at: width)
            Self.verifyBetaIdentities(at: width)
        }
    }

    private static func verifyErfcInvIdentities(at width: SIMDEvaluationWidth) {
        let lanes = width.laneCount
        let erfcPoints: [Double] = [1.0e-100, 1.0e-6, 0.25, 0.5, 1.0, 1.5, 1.999]
        for base in stride(from: 0, to: erfcPoints.count, by: lanes) {
            let batch = (0..<lanes).map { lane in erfcPoints[(lane + base) % erfcPoints.count] }
            let inv = SIMDUnaryOperation.erfcinv.evaluateLanes(at: width, inputs: batch)
            let rt = SIMDUnaryOperation.erfc.evaluateLanes(at: width, inputs: inv)
            for lane in 0..<lanes {
                let rel = abs(rt[lane] - batch[lane]) / max(batch[lane], 1.0e-300)
                #expect(rel <= 1.0e-12, "\(width.swiftTypeName) erfc(erfcinv(\(batch[lane])))=\(rt[lane])")
            }
        }

        let mixedPairs: [SIMD2<Double>] = [
            SIMD2(0.25, 1.0),
            SIMD2(0.75, 0.0),
            SIMD2(0.75, 2.0),
            SIMD2(0.75, 0.05),
            SIMD2(0.25, 1.0e-310)
        ]
        for pair in mixedPairs {
            let got = SIMDUnaryOperation.erfcinv.evaluate(pair)
            for lane in 0..<2 {
                let expected = SIMDUnaryOperation.erfcinv.evaluate(pair[lane])
                if expected.isNaN {
                    #expect(got[lane].isNaN)
                } else {
                    #expect(got[lane].bitPattern == expected.bitPattern)
                }
            }
        }
    }

    private static func verifyGammaIdentities(at width: SIMDEvaluationWidth) {
        let lanes = width.laneCount
        let gammaPairs: [(x: Double, a: Double)] = [
            (0.5, 0.5), (1.0, 1.0), (2.5, 3.0), (8.0, 5.0), (20.0, 15.0), (120.0, 100.0)
        ]
        for base in stride(from: 0, to: gammaPairs.count, by: lanes) {
            let batch = (0..<lanes).map { lane in
                let item = gammaPairs[(lane + base) % gammaPairs.count]
                return BinaryInput(a: item.x, b: item.a)
            }
            let pVals = SIMDBinaryOperation.regularizedLowerGamma.evaluateLanes(at: width, inputs: batch)
            let qVals = SIMDBinaryOperation.regularizedUpperGamma.evaluateLanes(at: width, inputs: batch)
            for lane in 0..<lanes {
                #expect(
                    abs(pVals[lane] + qVals[lane] - 1.0) <= 1.0e-12,
                    "\(width.swiftTypeName) P+Q=\(pVals[lane] + qVals[lane]) for \(batch[lane])")
            }
        }

        let probShapes: [(p: Double, a: Double)] = [
            (0.01, 0.5), (0.2, 1.0), (0.5, 2.5), (0.8, 10.0), (0.95, 50.0)
        ]
        for base in stride(from: 0, to: probShapes.count, by: lanes) {
            let batch = (0..<lanes).map { lane in
                let item = probShapes[(lane + base) % probShapes.count]
                return BinaryInput(a: item.p, b: item.a)
            }
            let xLower = SIMDBinaryOperation.regularizedLowerGammaInv.evaluateLanes(at: width, inputs: batch)
            let pBack = SIMDBinaryOperation.regularizedLowerGamma.evaluateLanes(
                at: width, inputs: (0..<lanes).map { lane in BinaryInput(a: xLower[lane], b: batch[lane].b) })
            let xUpper = SIMDBinaryOperation.regularizedUpperGammaInv.evaluateLanes(at: width, inputs: batch)
            let qBack = SIMDBinaryOperation.regularizedUpperGamma.evaluateLanes(
                at: width, inputs: (0..<lanes).map { lane in BinaryInput(a: xUpper[lane], b: batch[lane].b) })
            for lane in 0..<lanes {
                #expect(
                    abs(pBack[lane] - batch[lane].a) <= 1.0e-11,
                    "\(width.swiftTypeName) P(Pinv(\(batch[lane])))=\(pBack[lane])")
                #expect(
                    abs(qBack[lane] - batch[lane].a) <= 1.0e-11,
                    "\(width.swiftTypeName) Q(Qinv(\(batch[lane])))=\(qBack[lane])")
            }
        }
    }

    private static func verifyBetaIdentities(at width: SIMDEvaluationWidth) {
        let lanes = width.laneCount
        let lbetaPairs: [(a: Double, b: Double)] = [
            (0.25, 173.0), (10.0, 40.0), (20.0, 20.0), (10.0, 40.0),
            (0.5, 25.0), (1.0, 1.0), (0.5, 3.38175), (9.0, 30.0)
        ]
        for base in stride(from: 0, to: lbetaPairs.count, by: lanes) {
            let lhsBatch = (0..<lanes).map { lane in
                let pair = lbetaPairs[(lane + base) % lbetaPairs.count]
                return BinaryInput(a: pair.a, b: pair.b)
            }
            let rhsBatch = (0..<lanes).map { lane in
                let pair = lbetaPairs[(lane + base) % lbetaPairs.count]
                return BinaryInput(a: pair.b, b: pair.a)
            }
            let lhs = SIMDBinaryOperation.lbeta.evaluateLanes(at: width, inputs: lhsBatch)
            let rhs = SIMDBinaryOperation.lbeta.evaluateLanes(at: width, inputs: rhsBatch)
            for lane in 0..<lanes {
                #expect(
                    lhs[lane] == rhs[lane],
                    "\(width.swiftTypeName) lbeta symmetry failed for \(lhsBatch[lane]): \(lhs[lane]) vs \(rhs[lane])"
                )
            }
        }
        let betaTriplets: [(x: Double, a: Double, b: Double)] = [
            (0.2, 0.5, 0.5), (0.3, 2.0, 5.0), (0.5, 1.0, 1.0), (0.7, 4.0, 2.0), (0.85, 15.0, 10.0),
            (0.502, 12_000.0, 12_000.0), (0.15, 200.0, 2000.0), (0.48, 2000.0, 2000.0), (0.15, 10_000.0, 40_000.0)
        ]
        for base in stride(from: 0, to: betaTriplets.count, by: lanes) {
            let lhsBatch = (0..<lanes).map { lane in
                let triplet = betaTriplets[(lane + base) % betaTriplets.count]
                return TernaryInput(x: triplet.x, lower: triplet.a, upper: triplet.b)
            }
            let rhsBatch = (0..<lanes).map { lane in
                let triplet = betaTriplets[(lane + base) % betaTriplets.count]
                return TernaryInput(x: 1.0 - triplet.x, lower: triplet.b, upper: triplet.a)
            }
            let lhs = SIMDTernaryOperation.regularizedIncompleteBeta.evaluateLanes(at: width, inputs: lhsBatch)
            let rhs = SIMDTernaryOperation.regularizedIncompleteBeta.evaluateLanes(at: width, inputs: rhsBatch)
            for lane in 0..<lanes {
                #expect(
                    abs(lhs[lane] + rhs[lane] - 1.0) <= 1.0e-11,
                    "\(width.swiftTypeName) I_x(a,b)+I_{1-x}(b,a)=\(lhs[lane] + rhs[lane])")
            }
        }

        Self.verifyBetaInvIdentities(at: width)
    }
}

extension SIMDMathSpecialIdentityTests {
    private static func verifyBetaInvIdentities(at width: SIMDEvaluationWidth) {
        let lanes = width.laneCount
        let betaInvTriplets: [(p: Double, a: Double, b: Double)] = [
            (0.05, 0.5, 0.5),
            (0.25, 2.0, 5.0),
            (0.5, 1.0, 1.0),
            (0.75, 4.0, 2.0),
            (0.95, 15.0, 10.0),
            (0.1, 0.02, 0.02),
            (0.2792023008358224, 0.002200272980787638, 0.0009312798697586477),
            (0.35, 0.02, 0.01),
            (0.5, 0.02, 0.5),
            (0.8, 0.02, 0.5),
            (0.05, 0.5, 0.02),
            (1.0e-96, 0.1, 1.0e-94)
        ]
        for base in stride(from: 0, to: betaInvTriplets.count, by: lanes) {
            let batch = (0..<lanes).map { lane in
                let triplet = betaInvTriplets[(lane + base) % betaInvTriplets.count]
                return TernaryInput(x: triplet.p, lower: triplet.a, upper: triplet.b)
            }
            let xVals = SIMDTernaryOperation.regularizedIncompleteBetaInv.evaluateLanes(at: width, inputs: batch)
            let pBack = SIMDTernaryOperation.regularizedIncompleteBeta.evaluateLanes(
                at: width,
                inputs: (0..<lanes).map { lane in
                    TernaryInput(x: xVals[lane], lower: batch[lane].lower, upper: batch[lane].upper)
                })
            for lane in 0..<lanes {
                #expect(
                    abs(pBack[lane] - batch[lane].x) <= 1.0e-11 * max(batch[lane].x, 1.0e-300),
                    "\(width.swiftTypeName) I(Iinv(\(batch[lane])))=\(pBack[lane])")
            }
        }

        let symShapes: [Double] = [
            Double.leastNonzeroMagnitude, 8.0e-323, 1.0e-308, 0.01, 2.5
        ]
        for base in stride(from: 0, to: symShapes.count, by: lanes) {
            let batch = (0..<lanes).map { lane in
                let s = symShapes[(lane + base) % symShapes.count]
                return TernaryInput(x: 0.5, lower: s, upper: s)
            }
            let out = SIMDTernaryOperation.regularizedIncompleteBetaInv.evaluateLanes(at: width, inputs: batch)
            for lane in 0..<lanes {
                #expect(out[lane] == 0.5, "\(width.swiftTypeName) I_{0.5}^-1(\(batch[lane].lower)) = \(out[lane])")
            }
        }
    }
}
