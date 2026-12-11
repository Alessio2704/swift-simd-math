import SwiftSIMDMathTestSupport
import Testing

@Suite("SIMDMath IEEE-754 Special-Value Matrices & Mixed-Lane Isolation")
struct SIMDMathIEEE754Tests {
    // MARK: - Unified 45-Op IEEE-754 Class Matrix & 0-ULP Poison-Lane Isolation

    @Test("IEEE-754 class matrix, poles, and 0-ULP mixed-lane isolation", arguments: SIMDOperation.allCases)
    func verifyIEEE754(op: SIMDOperation) {
        switch op {
        case .unary(let u):
            let matrix = u.ieee754Spec.classMatrixCases
            #expect(matrix.count >= IEEE754Class.allCases.count, "\(u) unary classMatrixCases count mismatch")
            Self.verifyMatrix(
                name: u.rawValue,
                cases: matrix,
                checkHomogeneous: true,
                evaluateLanes: { u.evaluateLanes(at: $0, inputs: $1) },
                matches: { exp, out in exp.matches(out) },
                bitIdentical: { Self.bitIdenticalOrBothNaN($0, $1) }
            )

        case .binary(let b):
            let matrix = b.ieee754Spec.classMatrixCases
            #expect(!matrix.isEmpty, "\(b) binary classMatrixCases must not be empty")
            Self.verifyMatrix(
                name: b.rawValue,
                cases: matrix,
                checkHomogeneous: true,
                evaluateLanes: { b.evaluateLanes(at: $0, inputs: $1) },
                matches: { exp, out in exp.matches(out) },
                bitIdentical: { Self.bitIdenticalOrBothNaN($0, $1) }
            )

        case .ternary(let t):
            let matrix = t.ieee754Spec.classMatrixCases
            #expect(matrix.count == 1000, "\(t) ternary class matrix must contain all 1000 cells")
            Self.verifyMatrix(
                name: t.rawValue,
                cases: matrix,
                checkHomogeneous: false,
                evaluateLanes: { t.evaluateLanes(at: $0, inputs: $1) },
                matches: { exp, out in exp.matches(out) },
                bitIdentical: { Self.bitIdenticalOrBothNaN($0, $1) }
            )

        case .dualUnary(let d):
            let matrix = d.ieee754Spec.classMatrixCases
            #expect(matrix.count == IEEE754Class.allCases.count, "\(d) dual-unary classMatrixCases count mismatch")
            Self.verifyMatrix(
                name: d.rawValue,
                cases: matrix,
                checkHomogeneous: true,
                evaluateLanes: { d.evaluateLanes(at: $0, inputs: $1) },
                matches: { exp, out in exp.first.matches(out.first) && exp.second.matches(out.second) },
                bitIdentical: { lhs, rhs in
                    Self.bitIdenticalOrBothNaN(lhs.first, rhs.first)
                        && Self.bitIdenticalOrBothNaN(lhs.second, rhs.second)
                }
            )
        }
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

// MARK: - Arity-Generic Width & Poison-Lane Verification Helper

extension SIMDMathIEEE754Tests {
    private static func bitIdenticalOrBothNaN(_ lhs: Double, _ rhs: Double) -> Bool {
        (lhs.isNaN && rhs.isNaN) || lhs.bitPattern == rhs.bitPattern
    }

    private static func verifyMatrix<Input, Output, Expected>(
        name: String,
        cases: [(Input, Expected)],
        checkHomogeneous: Bool,
        evaluateLanes: (SIMDEvaluationWidth, [Input]) -> [Output],
        matches: (Expected, Output) -> Bool,
        bitIdentical: (Output, Output) -> Bool
    ) {
        if checkHomogeneous {
            for (input, expected) in cases {
                for width in SIMDEvaluationWidth.allCases {
                    let out = evaluateLanes(width, Array(repeating: input, count: width.laneCount))
                    for lane in 0..<width.laneCount {
                        #expect(matches(expected, out[lane]), "\(name) \(width.swiftTypeName) homogeneous mismatch")
                    }
                }
            }
        }

        let inputs = cases.map(\.0)
        let expected = cases.map(\.1)
        let count = inputs.count
        let isolated = inputs.map { evaluateLanes(.scalar, [$0])[0] }

        for width in SIMDEvaluationWidth.allCases {
            let lanes = width.laneCount
            for base in stride(from: 0, to: count, by: lanes) {
                let batch = (0..<lanes).map { inputs[(base + $0) % count] }
                let out = evaluateLanes(width, batch)
                for lane in 0..<lanes {
                    let idx = (base + lane) % count
                    #expect(matches(expected[idx], out[lane]), "\(name) \(width.swiftTypeName) mixed-lane mismatch")
                    #expect(
                        bitIdentical(out[lane], isolated[idx]),
                        "\(name) \(width.swiftTypeName) poison-lane drift")
                }
            }
        }
    }
}
