import SwiftSIMDMathTestSupport
import Testing

@Suite("SIMDMath Layer 5: GNU MPFR-Certified Exact Bit-Pattern Golden Corpus")
struct SIMDMathMPFRGoldenTests {
    @Test(
        "MPFR-certified exact bit-pattern golden vectors across all widths and packed batches",
        arguments: SIMDOperation.allCases
    )
    func verifyMPFRGoldenVectors(op: SIMDOperation) {
        switch op {
        case .unary(let u):
            Self.verifyGoldenVectors(
                name: u.rawValue,
                vectors: u.mpfrGoldenVectors,
                input: { $0.input },
                evaluateLanes: { u.evaluateLanes(at: $0, inputs: $1) },
                matches: { vector, out in
                    ieee754MatchesReference(out, expectedBits: vector.expectedBits, maxULP: vector.maxULP)
                }
            )

        case .binary(let b):
            Self.verifyGoldenVectors(
                name: b.rawValue,
                vectors: b.mpfrGoldenVectors,
                input: { BinaryInput(a: $0.firstInput, b: $0.secondInput) },
                evaluateLanes: { b.evaluateLanes(at: $0, inputs: $1) },
                matches: { vector, out in
                    ieee754MatchesReference(out, expectedBits: vector.expectedBits, maxULP: vector.maxULP)
                }
            )

        case .ternary(let t):
            Self.verifyGoldenVectors(
                name: t.rawValue,
                vectors: t.mpfrGoldenVectors,
                input: { TernaryInput(x: $0.firstInput, lower: $0.secondInput, upper: $0.thirdInput) },
                evaluateLanes: { t.evaluateLanes(at: $0, inputs: $1) },
                matches: { vector, out in
                    ieee754MatchesReference(out, expectedBits: vector.expectedBits, maxULP: vector.maxULP)
                }
            )

        case .dualUnary(let d):
            Self.verifyGoldenVectors(
                name: d.rawValue,
                vectors: d.mpfrGoldenVectors,
                input: { $0.input },
                evaluateLanes: { d.evaluateLanes(at: $0, inputs: $1) },
                matches: { vector, out in
                    ieee754MatchesReference(out.first, expectedBits: vector.expectedFirstBits, maxULP: vector.maxULP)
                        && ieee754MatchesReference(
                            out.second, expectedBits: vector.expectedSecondBits, maxULP: vector.maxULP)
                }
            )
        }
    }

    // MARK: - Compile-Time Exhaustive Category Coverage Gate (Zero default: Branches)

    @Test(
        "Every operation category declares non-empty Layer 5 MPFR golden vectors",
        arguments: SIMDOperationCategory.allCases)
    func verifyCategoryGoldenCoverage(category: SIMDOperationCategory) {
        let verifiedOps = Self.validatedGoldenOperations(for: category)
        #expect(verifiedOps == category.operationNames, "Category \(category.rawValue) golden coverage mismatch")
    }

    private static func validatedGoldenOperations(for category: SIMDOperationCategory) -> [String] {
        switch category {
        case .unary: SIMDUnaryOperation.allCases.filter { !$0.mpfrGoldenVectors.isEmpty }.map(\.rawValue)
        case .binary: SIMDBinaryOperation.allCases.filter { !$0.mpfrGoldenVectors.isEmpty }.map(\.rawValue)
        case .ternary: SIMDTernaryOperation.allCases.filter { !$0.mpfrGoldenVectors.isEmpty }.map(\.rawValue)
        case .dualUnary: SIMDDualUnaryOperation.allCases.filter { !$0.mpfrGoldenVectors.isEmpty }.map(\.rawValue)
        }
    }
}

// MARK: - Arity-Generic Golden Corpus Verification Helper

extension SIMDMathMPFRGoldenTests {
    private static func verifyGoldenVectors<Input, Output, Vector>(
        name: String,
        vectors: [Vector],
        input: (Vector) -> Input,
        evaluateLanes: (SIMDEvaluationWidth, [Input]) -> [Output],
        matches: (Vector, Output) -> Bool
    ) {
        #expect(!vectors.isEmpty, "Operation \(name) must declare MPFR-certified golden vectors")

        for vector in vectors {
            let x = input(vector)
            for width in SIMDEvaluationWidth.allCases {
                let out = evaluateLanes(width, Array(repeating: x, count: width.laneCount))
                #expect(matches(vector, out[0]), "\(name) \(width.swiftTypeName) failed golden vector")
            }
        }

        let inputs = vectors.map(input)
        let count = inputs.count
        for vectorWidth in SIMDVectorWidth.allCases {
            let width = SIMDEvaluationWidth.vector(vectorWidth)
            let lanes = width.laneCount
            for base in stride(from: 0, to: count, by: lanes) {
                let batch = (0..<lanes).map { inputs[(base + $0) % count] }
                let out = evaluateLanes(width, batch)
                for lane in 0..<lanes {
                    let idx = (base + lane) % count
                    #expect(matches(vectors[idx], out[lane]), "\(name) \(width.swiftTypeName) packed golden mismatch")
                }
            }
        }
    }
}
