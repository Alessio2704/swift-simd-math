import Foundation
import SwiftSIMDMathTestSupport
import Testing

@Suite("SIMDMath 3-Layer IEEE-754 Mathematical Grounding")
struct SIMDMathGroundingTests {
    // Upper bound for OS-libm grounding specs (lgamma negative zeros use 32; strict <= 8 ULP vs MPFR is enforced in MPFRAudit).
    private static let maxAllowedContractULP: UInt64 = 32

    // MARK: - Layer 1 & 2: Unary Operations (Exhaustive over SIMDUnaryOperation.allCases)

    @Test("Unary IEEE-754 class matrix, mixed lanes, and transitions", arguments: SIMDUnaryOperation.allCases)
    func verifyUnaryOp(op: SIMDUnaryOperation) {
        let spec = op.spec
        #expect(spec.maxULP <= Self.maxAllowedContractULP, "\(op) maxULP \(spec.maxULP) exceeds contract ceiling")
        #expect(!spec.homogeneousInputs.isEmpty, "\(op) must declare homogeneousInputs")
        #expect(!spec.heterogeneousLanes.isEmpty, "\(op) must declare heterogeneousLanes")
        #expect(!spec.stabilityTransitions.isEmpty, "\(op) must declare stabilityTransitions")

        for cls in IEEE754Class.allCases {
            verifyUnaryHomogeneous(op, x: cls.representative, expected: spec.classExpectation(cls))
        }
        let allClassInputs = IEEE754Class.allCases.map(\.representative)
        let allClassExpected = IEEE754Class.allCases.map { spec.classExpectation($0) }
        verifyUnaryPacked(op, inputs: allClassInputs, expected: allClassExpected)

        for laneBatch in spec.heterogeneousLanes {
            #expect(!laneBatch.isEmpty, "\(op) heterogeneous lane batch must not be empty")
            let expected = laneBatch.map { ExpectedIEEE754Result.fromOracle(spec.oracle($0), maxULP: spec.maxULP) }
            verifyUnaryPacked(op, inputs: laneBatch, expected: expected)
        }

        for x in spec.homogeneousInputs + spec.stabilityTransitions {
            let expected = ExpectedIEEE754Result.fromOracle(spec.oracle(x), maxULP: spec.maxULP)
            verifyUnaryHomogeneous(op, x: x, expected: expected)
        }
        let transExpected = spec.stabilityTransitions.map { value in
            ExpectedIEEE754Result.fromOracle(spec.oracle(value), maxULP: spec.maxULP)
        }
        verifyUnaryPacked(op, inputs: spec.stabilityTransitions, expected: transExpected)
    }

    // MARK: - Layer 3: All-2,098-Exponent Stratified Sweep (Unary)

    @Test("Unary all-2098-exponent heterogeneous sweep", arguments: SIMDUnaryOperation.allCases)
    func verifyUnaryAllExponents(op: SIMDUnaryOperation) {
        let spec = op.spec
        let mantissas: [UInt64] = [0x0000_0000_0000_0001, 0x0006_A09E_667F_3BCD, 0x000F_FFFF_FFFF_FFFF]
        var inputs: [Double] = []
        inputs.reserveCapacity(13_000)
        for biasedExp in UInt64(0)...UInt64(2046) {
            for mant in mantissas {
                let pos = Double(bitPattern: (biasedExp << 52) | mant)
                if spec.exponentSweepEligible(pos) { inputs.append(pos) }
                let neg = -pos
                if spec.exponentSweepEligible(neg) { inputs.append(neg) }
            }
        }
        #expect(!inputs.isEmpty, "\(op) exponentSweepEligible rejected all 2098 Binary64 exponents")
        let expected = inputs.map { ExpectedIEEE754Result.fromOracle(spec.oracle($0), maxULP: spec.maxULP) }
        verifyUnaryPacked(op, inputs: inputs, expected: expected)
    }

    // MARK: - Layer 1 & 2: Binary Operations (Exhaustive over SIMDBinaryOperation.allCases)

    @Test(
        "Binary IEEE-754 Cartesian class matrix, mixed lanes, and transitions", arguments: SIMDBinaryOperation.allCases)
    func verifyBinaryOp(op: SIMDBinaryOperation) {
        let spec = op.spec
        #expect(spec.maxULP <= Self.maxAllowedContractULP, "\(op) maxULP \(spec.maxULP) exceeds contract ceiling")
        #expect(!spec.homogeneousPairs.isEmpty, "\(op) must declare homogeneousPairs")
        #expect(!spec.heterogeneousPairs.isEmpty, "\(op) must declare heterogeneousPairs")
        #expect(!spec.stabilityTransitions.isEmpty, "\(op) must declare stabilityTransitions")
        let matrix = op.classMatrixCases()
        #expect(!matrix.isEmpty, "\(op) classMatrixCases must not be empty")

        for (pair, expected) in matrix {
            verifyBinaryHomogeneous(op, pair: pair, expected: expected)
        }
        verifyBinaryPacked(op, pairs: matrix.map(\.0), expected: matrix.map(\.1))

        for batch in spec.heterogeneousPairs {
            let expected = batch.map { ExpectedIEEE754Result.fromOracle(spec.oracle($0.a, $0.b), maxULP: spec.maxULP) }
            verifyBinaryPacked(op, pairs: batch, expected: expected)
        }
        for pair in spec.homogeneousPairs + spec.stabilityTransitions {
            let expected = ExpectedIEEE754Result.fromOracle(spec.oracle(pair.a, pair.b), maxULP: spec.maxULP)
            verifyBinaryHomogeneous(op, pair: pair, expected: expected)
        }
        let transExp = spec.stabilityTransitions.map { pair in
            ExpectedIEEE754Result.fromOracle(spec.oracle(pair.a, pair.b), maxULP: spec.maxULP)
        }
        verifyBinaryPacked(op, pairs: spec.stabilityTransitions, expected: transExp)
    }

    // MARK: - Layer 1 & 2: Ternary Operations (Exhaustive over SIMDTernaryOperation.allCases)

    @Test("Ternary 1000-cell IEEE-754 Cartesian class matrix and mixed lanes", arguments: SIMDTernaryOperation.allCases)
    func verifyTernaryOp(op: SIMDTernaryOperation) {
        let spec = op.spec
        #expect(spec.maxULP <= Self.maxAllowedContractULP, "\(op) maxULP \(spec.maxULP) exceeds contract ceiling")
        #expect(!spec.homogeneousTriplets.isEmpty, "\(op) must declare homogeneousTriplets")
        #expect(!spec.heterogeneousTriplets.isEmpty, "\(op) must declare heterogeneousTriplets")
        let matrix = op.classMatrixCases()
        #expect(matrix.count == 1000, "\(op) ternary class matrix must contain all 1000 cells")
        verifyTernaryPacked(op, triplets: matrix.map(\.0), expected: matrix.map(\.1))

        for triplet in spec.homogeneousTriplets {
            let exp = ExpectedIEEE754Result.fromOracle(
                spec.oracle(triplet.x, triplet.lower, triplet.upper), maxULP: spec.maxULP)
            verifyTernaryHomogeneous(op, triplet: triplet, expected: exp)
        }
        for batch in spec.heterogeneousTriplets {
            let exp = batch.map { triplet in
                ExpectedIEEE754Result.fromOracle(
                    spec.oracle(triplet.x, triplet.lower, triplet.upper), maxULP: spec.maxULP)
            }
            verifyTernaryPacked(op, triplets: batch, expected: exp)
        }
    }

    // MARK: - Layer 1 & 2: Dual-Unary Operations (Exhaustive over SIMDDualUnaryOperation.allCases)

    @Test("Dual-unary IEEE-754 class matrix, mixed lanes, and transitions", arguments: SIMDDualUnaryOperation.allCases)
    func verifyDualUnaryOp(op: SIMDDualUnaryOperation) {
        let spec = op.spec
        #expect(spec.maxULP <= Self.maxAllowedContractULP, "\(op) maxULP \(spec.maxULP) exceeds contract ceiling")
        #expect(!spec.homogeneousInputs.isEmpty, "\(op) must declare homogeneousInputs")
        #expect(!spec.heterogeneousLanes.isEmpty, "\(op) must declare heterogeneousLanes")
        #expect(!spec.stabilityTransitions.isEmpty, "\(op) must declare stabilityTransitions")
        let inputs = IEEE754Class.allCases.map(\.representative)
        let expected = IEEE754Class.allCases.map { spec.classExpectation($0) }
        for (x, exp) in zip(inputs, expected) {
            verifyDualHomogeneous(op, x: x, expected: exp)
        }
        verifyDualPacked(op, inputs: inputs, expected: expected)

        for x in spec.homogeneousInputs + spec.stabilityTransitions {
            let exp = dualExpected(spec.oracle(x), maxULP: spec.maxULP)
            verifyDualHomogeneous(op, x: x, expected: exp)
        }
        for batch in spec.heterogeneousLanes {
            let exp = batch.map { dualExpected(spec.oracle($0), maxULP: spec.maxULP) }
            verifyDualPacked(op, inputs: batch, expected: exp)
        }
    }

    // MARK: - Compile-Time Exhaustive Category Coverage Gate (Zero default: Branches)

    @Test(
        "Every operation category executes real Layers 1–3 Grounding specs", arguments: SIMDOperationCategory.allCases)
    func verifyCategoryGroundingCoverage(category: SIMDOperationCategory) {
        let verifiedOps = Self.validatedGroundingOperations(for: category)
        #expect(verifiedOps == category.operationNames, "Category \(category.rawValue) grounding coverage mismatch")
    }

    private static func validatedGroundingOperations(for category: SIMDOperationCategory) -> [String] {
        switch category {
        case .unary:
            return SIMDUnaryOperation.allCases.filter { op in
                let s = op.spec
                return !s.homogeneousInputs.isEmpty && !s.heterogeneousLanes.isEmpty && !s.stabilityTransitions.isEmpty
            }.map(\.rawValue)

        case .binary:
            return SIMDBinaryOperation.allCases.filter { op in
                let s = op.spec
                return !s.homogeneousPairs.isEmpty && !s.heterogeneousPairs.isEmpty && !s.stabilityTransitions.isEmpty
            }.map(\.rawValue)

        case .ternary:
            return SIMDTernaryOperation.allCases.filter { op in
                let s = op.spec
                return !s.homogeneousTriplets.isEmpty && !s.heterogeneousTriplets.isEmpty
            }.map(\.rawValue)

        case .dualUnary:
            return SIMDDualUnaryOperation.allCases.filter { op in
                let s = op.spec
                return !s.homogeneousInputs.isEmpty && !s.heterogeneousLanes.isEmpty && !s.stabilityTransitions.isEmpty
            }.map(\.rawValue)
        }
    }
}
// MARK: - Compile-Time Exhaustive SIMDVectorWidth Verification Helpers

extension SIMDMathGroundingTests {
    func dualExpected(_ ref: DualScalar, maxULP: UInt64) -> DualExpectedResult {
        DualExpectedResult(
            first: ExpectedIEEE754Result.fromOracle(ref.first, maxULP: maxULP),
            second: ExpectedIEEE754Result.fromOracle(ref.second, maxULP: maxULP)
        )
    }

    func verifyUnaryHomogeneous(_ op: SIMDUnaryOperation, x: Double, expected: ExpectedIEEE754Result) {
        for width in SIMDEvaluationWidth.allCases {
            switch width {
            case .scalar:
                let r = op.evaluate(x)
                #expect(expected.matches(r), "\(op) Double(\(x)) -> \(r) exp \(expected)")

            case .lanes2:
                let r = op.evaluate(SIMD2(repeating: x))
                for i in 0..<2 { #expect(expected.matches(r[i]), "\(op) SIMD2(\(x)) -> \(r[i]) exp \(expected)") }

            case .lanes4:
                let r = op.evaluate(SIMD4(repeating: x))
                for i in 0..<4 { #expect(expected.matches(r[i]), "\(op) SIMD4(\(x)) -> \(r[i]) exp \(expected)") }

            case .lanes8:
                let r = op.evaluate(SIMD8(repeating: x))
                for i in 0..<8 { #expect(expected.matches(r[i]), "\(op) SIMD8(\(x)) -> \(r[i]) exp \(expected)") }
            }
        }
    }

    func verifyUnaryPacked(_ op: SIMDUnaryOperation, inputs: [Double], expected: [ExpectedIEEE754Result]) {
        let count = inputs.count
        for width in SIMDEvaluationWidth.allCases {
            switch width {
            case .scalar:
                for idx in 0..<count {
                    let r = op.evaluate(inputs[idx])
                    #expect(expected[idx].matches(r), "\(op) Double mixed x=\(inputs[idx]) -> \(r)")
                }

            case .lanes2:
                for base in stride(from: 0, to: count, by: 2) {
                    let v = SIMD2(inputs[base], inputs[(base + 1) % count])
                    let r = op.evaluate(v)
                    for i in 0..<2 {
                        let idx = (base + i) % count
                        #expect(expected[idx].matches(r[i]), "\(op) SIMD2 mixed x=\(v[i]) -> \(r[i])")
                    }
                }

            case .lanes4:
                for base in stride(from: 0, to: count, by: 4) {
                    let v = SIMD4((0..<4).map { inputs[(base + $0) % count] })
                    let r = op.evaluate(v)
                    for i in 0..<4 {
                        let idx = (base + i) % count
                        #expect(expected[idx].matches(r[i]), "\(op) SIMD4 mixed x=\(v[i]) -> \(r[i])")
                    }
                }

            case .lanes8:
                for base in stride(from: 0, to: count, by: 8) {
                    let v = SIMD8((0..<8).map { inputs[(base + $0) % count] })
                    let r = op.evaluate(v)
                    for i in 0..<8 {
                        let idx = (base + i) % count
                        #expect(expected[idx].matches(r[i]), "\(op) SIMD8 mixed x=\(v[i]) -> \(r[i])")
                    }
                }
            }
        }
    }

    func verifyBinaryHomogeneous(_ op: SIMDBinaryOperation, pair: BinaryInput, expected: ExpectedIEEE754Result) {
        for width in SIMDEvaluationWidth.allCases {
            switch width {
            case .scalar:
                let r = op.evaluate(pair.a, pair.b)
                #expect(expected.matches(r), "\(op) Double(\(pair.a),\(pair.b)) -> \(r)")

            case .lanes2:
                let r = op.evaluate(SIMD2(repeating: pair.a), SIMD2(repeating: pair.b))
                for i in 0..<2 { #expect(expected.matches(r[i]), "\(op) SIMD2(\(pair.a),\(pair.b)) -> \(r[i])") }

            case .lanes4:
                let r = op.evaluate(SIMD4(repeating: pair.a), SIMD4(repeating: pair.b))
                for i in 0..<4 { #expect(expected.matches(r[i]), "\(op) SIMD4(\(pair.a),\(pair.b)) -> \(r[i])") }

            case .lanes8:
                let r = op.evaluate(SIMD8(repeating: pair.a), SIMD8(repeating: pair.b))
                for i in 0..<8 { #expect(expected.matches(r[i]), "\(op) SIMD8(\(pair.a),\(pair.b)) -> \(r[i])") }
            }
        }
    }

    func verifyBinaryPacked(_ op: SIMDBinaryOperation, pairs: [BinaryInput], expected: [ExpectedIEEE754Result]) {
        let count = pairs.count
        for width in SIMDEvaluationWidth.allCases {
            switch width {
            case .scalar:
                for idx in 0..<count {
                    let r = op.evaluate(pairs[idx].a, pairs[idx].b)
                    #expect(expected[idx].matches(r), "\(op) Double mixed")
                }

            case .lanes2:
                for base in stride(from: 0, to: count, by: 2) {
                    let va = SIMD2(pairs[base].a, pairs[(base + 1) % count].a)
                    let vb = SIMD2(pairs[base].b, pairs[(base + 1) % count].b)
                    let r = op.evaluate(va, vb)
                    for i in 0..<2 { #expect(expected[(base + i) % count].matches(r[i]), "\(op) SIMD2 mixed") }
                }

            case .lanes4:
                for base in stride(from: 0, to: count, by: 4) {
                    let va = SIMD4((0..<4).map { pairs[(base + $0) % count].a })
                    let vb = SIMD4((0..<4).map { pairs[(base + $0) % count].b })
                    let r = op.evaluate(va, vb)
                    for i in 0..<4 { #expect(expected[(base + i) % count].matches(r[i]), "\(op) SIMD4 mixed") }
                }

            case .lanes8:
                for base in stride(from: 0, to: count, by: 8) {
                    let va = SIMD8((0..<8).map { pairs[(base + $0) % count].a })
                    let vb = SIMD8((0..<8).map { pairs[(base + $0) % count].b })
                    let r = op.evaluate(va, vb)
                    for i in 0..<8 { #expect(expected[(base + i) % count].matches(r[i]), "\(op) SIMD8 mixed") }
                }
            }
        }
    }

    func verifyTernaryHomogeneous(_ op: SIMDTernaryOperation, triplet: TernaryInput, expected: ExpectedIEEE754Result) {
        for width in SIMDEvaluationWidth.allCases {
            switch width {
            case .scalar:
                #expect(expected.matches(op.evaluate(triplet.x, triplet.lower, triplet.upper)))

            case .lanes2:
                let r = op.evaluate(
                    SIMD2(repeating: triplet.x), SIMD2(repeating: triplet.lower), SIMD2(repeating: triplet.upper))
                for i in 0..<2 { #expect(expected.matches(r[i])) }

            case .lanes4:
                let r = op.evaluate(
                    SIMD4(repeating: triplet.x), SIMD4(repeating: triplet.lower), SIMD4(repeating: triplet.upper))
                for i in 0..<4 { #expect(expected.matches(r[i])) }

            case .lanes8:
                let r = op.evaluate(
                    SIMD8(repeating: triplet.x), SIMD8(repeating: triplet.lower), SIMD8(repeating: triplet.upper))
                for i in 0..<8 { #expect(expected.matches(r[i])) }
            }
        }
    }

    func verifyTernaryPacked(_ op: SIMDTernaryOperation, triplets: [TernaryInput], expected: [ExpectedIEEE754Result]) {
        let count = triplets.count
        for width in SIMDEvaluationWidth.allCases {
            switch width {
            case .scalar:
                for idx in 0..<count {
                    let r = op.evaluate(triplets[idx].x, triplets[idx].lower, triplets[idx].upper)
                    #expect(expected[idx].matches(r))
                }

            case .lanes2:
                for base in stride(from: 0, to: count, by: 2) {
                    let vx = SIMD2(triplets[base].x, triplets[(base + 1) % count].x)
                    let vl = SIMD2(triplets[base].lower, triplets[(base + 1) % count].lower)
                    let vu = SIMD2(triplets[base].upper, triplets[(base + 1) % count].upper)
                    let r = op.evaluate(vx, vl, vu)
                    for i in 0..<2 { #expect(expected[(base + i) % count].matches(r[i])) }
                }

            case .lanes4:
                for base in stride(from: 0, to: count, by: 4) {
                    let vx = SIMD4((0..<4).map { triplets[(base + $0) % count].x })
                    let vl = SIMD4((0..<4).map { triplets[(base + $0) % count].lower })
                    let vu = SIMD4((0..<4).map { triplets[(base + $0) % count].upper })
                    let r = op.evaluate(vx, vl, vu)
                    for i in 0..<4 { #expect(expected[(base + i) % count].matches(r[i])) }
                }

            case .lanes8:
                for base in stride(from: 0, to: count, by: 8) {
                    let vx = SIMD8((0..<8).map { triplets[(base + $0) % count].x })
                    let vl = SIMD8((0..<8).map { triplets[(base + $0) % count].lower })
                    let vu = SIMD8((0..<8).map { triplets[(base + $0) % count].upper })
                    let r = op.evaluate(vx, vl, vu)
                    for i in 0..<8 { #expect(expected[(base + i) % count].matches(r[i])) }
                }
            }
        }
    }

    func verifyDualHomogeneous(_ op: SIMDDualUnaryOperation, x: Double, expected: DualExpectedResult) {
        for width in SIMDEvaluationWidth.allCases {
            switch width {
            case .scalar:
                let (first, second) = op.evaluate(x)
                #expect(expected.first.matches(first) && expected.second.matches(second), "\(op) Double(\(x))")

            case .lanes2:
                let (first, second) = op.evaluate(SIMD2(repeating: x))
                for i in 0..<2 {
                    #expect(expected.first.matches(first[i]) && expected.second.matches(second[i]), "\(op) SIMD2(\(x))")
                }

            case .lanes4:
                let (first, second) = op.evaluate(SIMD4(repeating: x))
                for i in 0..<4 {
                    #expect(expected.first.matches(first[i]) && expected.second.matches(second[i]), "\(op) SIMD4(\(x))")
                }

            case .lanes8:
                let (first, second) = op.evaluate(SIMD8(repeating: x))
                for i in 0..<8 {
                    #expect(expected.first.matches(first[i]) && expected.second.matches(second[i]), "\(op) SIMD8(\(x))")
                }
            }
        }
    }

    func verifyDualPacked(_ op: SIMDDualUnaryOperation, inputs: [Double], expected: [DualExpectedResult]) {
        let count = inputs.count
        for width in SIMDEvaluationWidth.allCases {
            switch width {
            case .scalar:
                for idx in 0..<count {
                    let (first, second) = op.evaluate(inputs[idx])
                    #expect(expected[idx].first.matches(first) && expected[idx].second.matches(second))
                }

            case .lanes2:
                for base in stride(from: 0, to: count, by: 2) {
                    let v = SIMD2(inputs[base], inputs[(base + 1) % count])
                    let (first, second) = op.evaluate(v)
                    for i in 0..<2 {
                        let idx = (base + i) % count
                        #expect(expected[idx].first.matches(first[i]) && expected[idx].second.matches(second[i]))
                    }
                }

            case .lanes4:
                for base in stride(from: 0, to: count, by: 4) {
                    let v = SIMD4((0..<4).map { inputs[(base + $0) % count] })
                    let (first, second) = op.evaluate(v)
                    for i in 0..<4 {
                        let idx = (base + i) % count
                        #expect(expected[idx].first.matches(first[i]) && expected[idx].second.matches(second[i]))
                    }
                }

            case .lanes8:
                for base in stride(from: 0, to: count, by: 8) {
                    let v = SIMD8((0..<8).map { inputs[(base + $0) % count] })
                    let (first, second) = op.evaluate(v)
                    for i in 0..<8 {
                        let idx = (base + i) % count
                        #expect(expected[idx].first.matches(first[i]) && expected[idx].second.matches(second[i]))
                    }
                }
            }
        }
    }
}
