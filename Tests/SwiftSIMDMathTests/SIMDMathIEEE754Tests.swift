import SwiftSIMDMathTestSupport
import Testing

@Suite("SIMDMath IEEE-754 Special-Value Matrices & Mixed-Lane Isolation")
struct SIMDMathIEEE754Tests {
    // MARK: - Unary, Binary, Ternary & Dual-Unary Class Matrices + Poison-Lane Isolation

    @Test("Unary IEEE-754 class matrix, poles, and mixed-lane isolation", arguments: SIMDUnaryOperation.allCases)
    func verifyUnaryIEEE754(op: SIMDUnaryOperation) {
        let matrix = op.ieee754Spec.classMatrixCases
        #expect(matrix.count >= IEEE754Class.allCases.count, "\(op) unary classMatrixCases count mismatch")
        for (x, expected) in matrix {
            verifyUnaryHomogeneous(op, x: x, expected: expected)
        }
        verifyUnaryPacked(op, inputs: matrix.map(\.0), expected: matrix.map(\.1))
    }

    @Test("Binary IEEE-754 Cartesian class matrix and mixed-lane isolation", arguments: SIMDBinaryOperation.allCases)
    func verifyBinaryIEEE754(op: SIMDBinaryOperation) {
        let matrix = op.ieee754Spec.classMatrixCases
        #expect(!matrix.isEmpty, "\(op) binary classMatrixCases must not be empty")
        for (pair, expected) in matrix {
            verifyBinaryHomogeneous(op, pair: pair, expected: expected)
        }
        verifyBinaryPacked(op, pairs: matrix.map(\.0), expected: matrix.map(\.1))
    }

    @Test(
        "Ternary 1000-cell IEEE-754 Cartesian class matrix and mixed-lane isolation",
        arguments: SIMDTernaryOperation.allCases
    )
    func verifyTernaryIEEE754(op: SIMDTernaryOperation) {
        let matrix = op.ieee754Spec.classMatrixCases
        #expect(matrix.count == 1000, "\(op) ternary class matrix must contain all 1000 cells")
        verifyTernaryPacked(op, triplets: matrix.map(\.0), expected: matrix.map(\.1))
    }

    @Test(
        "Dual-unary IEEE-754 class matrix and mixed-lane isolation",
        arguments: SIMDDualUnaryOperation.allCases
    )
    func verifyDualUnaryIEEE754(op: SIMDDualUnaryOperation) {
        let matrix = op.ieee754Spec.classMatrixCases
        #expect(matrix.count == IEEE754Class.allCases.count, "\(op) dual-unary classMatrixCases count mismatch")
        for (x, expected) in matrix {
            verifyDualHomogeneous(op, x: x, expected: expected)
        }
        verifyDualPacked(op, inputs: matrix.map(\.0), expected: matrix.map(\.1))
    }

    // MARK: - Compile-Time Exhaustive Category Coverage Gate (Zero default: Branches)

    @Test(
        "Every operation category executes exhaustive IEEE-754 class matrices",
        arguments: SIMDOperationCategory.allCases
    )
    func verifyCategoryIEEE754Coverage(category: SIMDOperationCategory) {
        let verifiedOps = Self.validatedIEEE754Operations(for: category)
        #expect(verifiedOps == category.operationNames, "Category \(category.rawValue) IEEE-754 coverage mismatch")
    }

    private static func validatedIEEE754Operations(for category: SIMDOperationCategory) -> [String] {
        switch category {
        case .unary:
            SIMDUnaryOperation.allCases.filter { !$0.ieee754Spec.classMatrixCases.isEmpty }.map(\.rawValue)

        case .binary:
            SIMDBinaryOperation.allCases.filter { !$0.ieee754Spec.classMatrixCases.isEmpty }.map(\.rawValue)

        case .ternary:
            SIMDTernaryOperation.allCases.filter { $0.ieee754Spec.classMatrixCases.count == 1000 }.map(\.rawValue)

        case .dualUnary:
            SIMDDualUnaryOperation.allCases.filter { !$0.ieee754Spec.classMatrixCases.isEmpty }.map(\.rawValue)
        }
    }
}

// MARK: - Compile-Time Exhaustive SIMDEvaluationWidth Verification Helpers

extension SIMDMathIEEE754Tests {
    private static func bitIdenticalOrBothNaN(_ lhs: Double, _ rhs: Double) -> Bool {
        (lhs.isNaN && rhs.isNaN) || lhs.bitPattern == rhs.bitPattern
    }

    func verifyUnaryHomogeneous(_ op: SIMDUnaryOperation, x: Double, expected: ExpectedIEEE754Result) {
        for width in SIMDEvaluationWidth.allCases {
            switch width {
            case .scalar:
                let r = op.evaluate(x)
                #expect(expected.matches(r), "\(op) Double(\(x)) -> \(r) exp \(expected)")

            case .vector(.lanes2):
                let r = op.evaluate(SIMD2(repeating: x))
                for i in 0..<2 { #expect(expected.matches(r[i]), "\(op) SIMD2(\(x)) -> \(r[i]) exp \(expected)") }

            case .vector(.lanes4):
                let r = op.evaluate(SIMD4(repeating: x))
                for i in 0..<4 { #expect(expected.matches(r[i]), "\(op) SIMD4(\(x)) -> \(r[i]) exp \(expected)") }

            case .vector(.lanes8):
                let r = op.evaluate(SIMD8(repeating: x))
                for i in 0..<8 { #expect(expected.matches(r[i]), "\(op) SIMD8(\(x)) -> \(r[i]) exp \(expected)") }
            }
        }
    }

    func verifyUnaryPacked(_ op: SIMDUnaryOperation, inputs: [Double], expected: [ExpectedIEEE754Result]) {
        let count = inputs.count
        let isolated = inputs.map { op.evaluate($0) }
        for width in SIMDEvaluationWidth.allCases {
            switch width {
            case .scalar:
                for idx in 0..<count {
                    #expect(expected[idx].matches(isolated[idx]), "\(op) Double mixed x=\(inputs[idx])")
                }

            case .vector(.lanes2):
                for base in stride(from: 0, to: count, by: 2) {
                    let v = SIMD2(inputs[base], inputs[(base + 1) % count])
                    let r = op.evaluate(v)
                    for i in 0..<2 {
                        let idx = (base + i) % count
                        #expect(expected[idx].matches(r[i]), "\(op) SIMD2 mixed x=\(v[i]) -> \(r[i])")
                        #expect(
                            Self.bitIdenticalOrBothNaN(r[i], isolated[idx]),
                            "\(op) SIMD2 poison-lane drift at x=\(v[i])")
                    }
                }

            case .vector(.lanes4):
                for base in stride(from: 0, to: count, by: 4) {
                    let v = SIMD4((0..<4).map { inputs[(base + $0) % count] })
                    let r = op.evaluate(v)
                    for i in 0..<4 {
                        let idx = (base + i) % count
                        #expect(expected[idx].matches(r[i]), "\(op) SIMD4 mixed x=\(v[i]) -> \(r[i])")
                        #expect(
                            Self.bitIdenticalOrBothNaN(r[i], isolated[idx]),
                            "\(op) SIMD4 poison-lane drift at x=\(v[i])")
                    }
                }

            case .vector(.lanes8):
                for base in stride(from: 0, to: count, by: 8) {
                    let v = SIMD8((0..<8).map { inputs[(base + $0) % count] })
                    let r = op.evaluate(v)
                    for i in 0..<8 {
                        let idx = (base + i) % count
                        #expect(expected[idx].matches(r[i]), "\(op) SIMD8 mixed x=\(v[i]) -> \(r[i])")
                        #expect(
                            Self.bitIdenticalOrBothNaN(r[i], isolated[idx]),
                            "\(op) SIMD8 poison-lane drift at x=\(v[i])")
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

            case .vector(.lanes2):
                let r = op.evaluate(SIMD2(repeating: pair.a), SIMD2(repeating: pair.b))
                for i in 0..<2 { #expect(expected.matches(r[i]), "\(op) SIMD2(\(pair.a),\(pair.b)) -> \(r[i])") }

            case .vector(.lanes4):
                let r = op.evaluate(SIMD4(repeating: pair.a), SIMD4(repeating: pair.b))
                for i in 0..<4 { #expect(expected.matches(r[i]), "\(op) SIMD4(\(pair.a),\(pair.b)) -> \(r[i])") }

            case .vector(.lanes8):
                let r = op.evaluate(SIMD8(repeating: pair.a), SIMD8(repeating: pair.b))
                for i in 0..<8 { #expect(expected.matches(r[i]), "\(op) SIMD8(\(pair.a),\(pair.b)) -> \(r[i])") }
            }
        }
    }

    func verifyBinaryPacked(_ op: SIMDBinaryOperation, pairs: [BinaryInput], expected: [ExpectedIEEE754Result]) {
        let count = pairs.count
        let isolated = pairs.map { op.evaluate($0.a, $0.b) }
        for width in SIMDEvaluationWidth.allCases {
            switch width {
            case .scalar:
                for idx in 0..<count {
                    #expect(expected[idx].matches(isolated[idx]), "\(op) Double mixed")
                }

            case .vector(.lanes2):
                for base in stride(from: 0, to: count, by: 2) {
                    let va = SIMD2(pairs[base].a, pairs[(base + 1) % count].a)
                    let vb = SIMD2(pairs[base].b, pairs[(base + 1) % count].b)
                    let r = op.evaluate(va, vb)
                    for i in 0..<2 {
                        let idx = (base + i) % count
                        #expect(expected[idx].matches(r[i]), "\(op) SIMD2 mixed")
                        #expect(Self.bitIdenticalOrBothNaN(r[i], isolated[idx]), "\(op) SIMD2 poison-lane drift")
                    }
                }

            case .vector(.lanes4):
                for base in stride(from: 0, to: count, by: 4) {
                    let va = SIMD4((0..<4).map { pairs[(base + $0) % count].a })
                    let vb = SIMD4((0..<4).map { pairs[(base + $0) % count].b })
                    let r = op.evaluate(va, vb)
                    for i in 0..<4 {
                        let idx = (base + i) % count
                        #expect(expected[idx].matches(r[i]), "\(op) SIMD4 mixed")
                        #expect(Self.bitIdenticalOrBothNaN(r[i], isolated[idx]), "\(op) SIMD4 poison-lane drift")
                    }
                }

            case .vector(.lanes8):
                for base in stride(from: 0, to: count, by: 8) {
                    let va = SIMD8((0..<8).map { pairs[(base + $0) % count].a })
                    let vb = SIMD8((0..<8).map { pairs[(base + $0) % count].b })
                    let r = op.evaluate(va, vb)
                    for i in 0..<8 {
                        let idx = (base + i) % count
                        #expect(expected[idx].matches(r[i]), "\(op) SIMD8 mixed")
                        #expect(Self.bitIdenticalOrBothNaN(r[i], isolated[idx]), "\(op) SIMD8 poison-lane drift")
                    }
                }
            }
        }
    }

    func verifyTernaryPacked(_ op: SIMDTernaryOperation, triplets: [TernaryInput], expected: [ExpectedIEEE754Result]) {
        let count = triplets.count
        let isolated = triplets.map { op.evaluate($0.x, $0.lower, $0.upper) }
        for width in SIMDEvaluationWidth.allCases {
            switch width {
            case .scalar:
                for idx in 0..<count {
                    #expect(expected[idx].matches(isolated[idx]))
                }

            case .vector(.lanes2):
                for base in stride(from: 0, to: count, by: 2) {
                    let vx = SIMD2(triplets[base].x, triplets[(base + 1) % count].x)
                    let vl = SIMD2(triplets[base].lower, triplets[(base + 1) % count].lower)
                    let vu = SIMD2(triplets[base].upper, triplets[(base + 1) % count].upper)
                    let r = op.evaluate(vx, vl, vu)
                    for i in 0..<2 {
                        let idx = (base + i) % count
                        #expect(expected[idx].matches(r[i]))
                        #expect(Self.bitIdenticalOrBothNaN(r[i], isolated[idx]), "\(op) SIMD2 poison-lane drift")
                    }
                }

            case .vector(.lanes4):
                for base in stride(from: 0, to: count, by: 4) {
                    let vx = SIMD4((0..<4).map { triplets[(base + $0) % count].x })
                    let vl = SIMD4((0..<4).map { triplets[(base + $0) % count].lower })
                    let vu = SIMD4((0..<4).map { triplets[(base + $0) % count].upper })
                    let r = op.evaluate(vx, vl, vu)
                    for i in 0..<4 {
                        let idx = (base + i) % count
                        #expect(expected[idx].matches(r[i]))
                        #expect(Self.bitIdenticalOrBothNaN(r[i], isolated[idx]), "\(op) SIMD4 poison-lane drift")
                    }
                }

            case .vector(.lanes8):
                for base in stride(from: 0, to: count, by: 8) {
                    let vx = SIMD8((0..<8).map { triplets[(base + $0) % count].x })
                    let vl = SIMD8((0..<8).map { triplets[(base + $0) % count].lower })
                    let vu = SIMD8((0..<8).map { triplets[(base + $0) % count].upper })
                    let r = op.evaluate(vx, vl, vu)
                    for i in 0..<8 {
                        let idx = (base + i) % count
                        #expect(expected[idx].matches(r[i]))
                        #expect(Self.bitIdenticalOrBothNaN(r[i], isolated[idx]), "\(op) SIMD8 poison-lane drift")
                    }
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

            case .vector(.lanes2):
                let (first, second) = op.evaluate(SIMD2(repeating: x))
                for i in 0..<2 {
                    #expect(expected.first.matches(first[i]) && expected.second.matches(second[i]), "\(op) SIMD2(\(x))")
                }

            case .vector(.lanes4):
                let (first, second) = op.evaluate(SIMD4(repeating: x))
                for i in 0..<4 {
                    #expect(expected.first.matches(first[i]) && expected.second.matches(second[i]), "\(op) SIMD4(\(x))")
                }

            case .vector(.lanes8):
                let (first, second) = op.evaluate(SIMD8(repeating: x))
                for i in 0..<8 {
                    #expect(expected.first.matches(first[i]) && expected.second.matches(second[i]), "\(op) SIMD8(\(x))")
                }
            }
        }
    }

    func verifyDualPacked(_ op: SIMDDualUnaryOperation, inputs: [Double], expected: [DualExpectedResult]) {
        let count = inputs.count
        let isolated = inputs.map { op.evaluate($0) }
        for width in SIMDEvaluationWidth.allCases {
            switch width {
            case .scalar:
                for idx in 0..<count {
                    #expect(expected[idx].first.matches(isolated[idx].first))
                    #expect(expected[idx].second.matches(isolated[idx].second))
                }

            case .vector(.lanes2):
                for base in stride(from: 0, to: count, by: 2) {
                    let v = SIMD2(inputs[base], inputs[(base + 1) % count])
                    let (first, second) = op.evaluate(v)
                    for i in 0..<2 {
                        let idx = (base + i) % count
                        #expect(expected[idx].first.matches(first[i]) && expected[idx].second.matches(second[i]))
                        #expect(
                            Self.bitIdenticalOrBothNaN(first[i], isolated[idx].first)
                                && Self.bitIdenticalOrBothNaN(second[i], isolated[idx].second),
                            "\(op) SIMD2 poison-lane drift")
                    }
                }

            case .vector(.lanes4):
                for base in stride(from: 0, to: count, by: 4) {
                    let v = SIMD4((0..<4).map { inputs[(base + $0) % count] })
                    let (first, second) = op.evaluate(v)
                    for i in 0..<4 {
                        let idx = (base + i) % count
                        #expect(expected[idx].first.matches(first[i]) && expected[idx].second.matches(second[i]))
                        #expect(
                            Self.bitIdenticalOrBothNaN(first[i], isolated[idx].first)
                                && Self.bitIdenticalOrBothNaN(second[i], isolated[idx].second),
                            "\(op) SIMD4 poison-lane drift")
                    }
                }

            case .vector(.lanes8):
                for base in stride(from: 0, to: count, by: 8) {
                    let v = SIMD8((0..<8).map { inputs[(base + $0) % count] })
                    let (first, second) = op.evaluate(v)
                    for i in 0..<8 {
                        let idx = (base + i) % count
                        #expect(expected[idx].first.matches(first[i]) && expected[idx].second.matches(second[i]))
                        #expect(
                            Self.bitIdenticalOrBothNaN(first[i], isolated[idx].first)
                                && Self.bitIdenticalOrBothNaN(second[i], isolated[idx].second),
                            "\(op) SIMD8 poison-lane drift")
                    }
                }
            }
        }
    }
}
