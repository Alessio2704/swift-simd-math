import SwiftSIMDMathTestSupport
import Testing
import _SIMDTesting

@Suite("SIMDMath Layer 5: Certified Exact Bit-Pattern Golden Corpus")
struct SIMDMathGoldenTests {
    @Test(
        "Certified exact bit-pattern golden vectors across all widths and packed batches",
        arguments: SIMDOperation.allCases
    )
    func verifyGoldenVectors(op: SIMDOperation) {
        switch op {
        case .unary(let u):
            Self.verifyGoldenVectors(
                name: u.rawValue,
                vectors: u.goldenVectors,
                input: { $0.input },
                evaluateLanes: { u.evaluateLanes(at: $0, inputs: $1) },
                matches: { vector, out in
                    u.spec.matchesGoldenVector(vector, actual: out)
                }
            )

        case .binary(let b):
            Self.verifyGoldenVectors(
                name: b.rawValue,
                vectors: b.goldenVectors,
                input: { BinaryInput(a: $0.firstInput, b: $0.secondInput) },
                evaluateLanes: { b.evaluateLanes(at: $0, inputs: $1) },
                matches: { vector, out in
                    b.spec.matchesGoldenVector(vector, actual: out)
                }
            )

        case .ternary(let t):
            Self.verifyGoldenVectors(
                name: t.rawValue,
                vectors: t.goldenVectors,
                input: { TernaryInput(a: $0.firstInput, b: $0.secondInput, c: $0.thirdInput) },
                evaluateLanes: { t.evaluateLanes(at: $0, inputs: $1) },
                matches: { vector, out in
                    t.spec.matchesGoldenVector(vector, actual: out)
                }
            )

        case .dualUnary(let d):
            Self.verifyGoldenVectors(
                name: d.rawValue,
                vectors: d.goldenVectors,
                input: { $0.input },
                evaluateLanes: { d.evaluateLanes(at: $0, inputs: $1) },
                matches: { vector, out in
                    d.spec.matchesGoldenVector(vector, actual: out)
                }
            )
        }
    }

    // MARK: - Compile-Time Exhaustive Category Coverage & Drift Guards (Zero default: Branches)

    @Test(
        "Golden corpus stays in sync with shared pointsOfInterest and contractMaxULP",
        arguments: SIMDOperation.allCases
    )
    func verifyGoldenCorpusSyncWithContracts(op: SIMDOperation) {
        switch op {
        case .unary(let u):
            Self.verifyGoldenSync(
                name: u.rawValue,
                vectors: u.goldenVectors,
                expectedMaxULP: u.spec.maxULP,
                pointsOfInterest: u.spec.pointsOfInterest,
                vectorKey: \.inputBits,
                pointKey: \.bitPattern
            )

        case .binary(let b):
            Self.verifyGoldenSync(
                name: b.rawValue,
                vectors: b.goldenVectors,
                expectedMaxULP: b.spec.maxULP,
                pointsOfInterest: b.spec.pointsOfInterest,
                vectorKey: { [$0.firstInputBits, $0.secondInputBits] },
                pointKey: { [$0.0.bitPattern, $0.1.bitPattern] }
            )

        case .ternary(let t):
            Self.verifyGoldenSync(
                name: t.rawValue,
                vectors: t.goldenVectors,
                expectedMaxULP: t.spec.maxULP,
                pointsOfInterest: t.spec.pointsOfInterest,
                vectorKey: { [$0.firstInputBits, $0.secondInputBits, $0.thirdInputBits] },
                pointKey: { [$0.0.bitPattern, $0.1.bitPattern, $0.2.bitPattern] }
            )

        case .dualUnary(let d):
            Self.verifyGoldenSync(
                name: d.rawValue,
                vectors: d.goldenVectors,
                expectedMaxULP: d.spec.maxULP,
                pointsOfInterest: d.spec.pointsOfInterest,
                vectorKey: \.inputBits,
                pointKey: \.bitPattern
            )
        }
    }

    @Test(
        "Every operation category declares non-empty Layer 5 golden vectors",
        arguments: SIMDOperationCategory.allCases)
    func verifyCategoryGoldenCoverage(category: SIMDOperationCategory) {
        let verifiedOps = Self.validatedGoldenOperations(for: category)
        #expect(verifiedOps == category.operationNames, "Category \(category.rawValue) golden coverage mismatch")
    }

    private static func validatedGoldenOperations(for category: SIMDOperationCategory) -> [String] {
        switch category {
        case .unary: SIMDUnaryOperation.allCases.filter { !$0.goldenVectors.isEmpty }.map(\.rawValue)
        case .binary: SIMDBinaryOperation.allCases.filter { !$0.goldenVectors.isEmpty }.map(\.rawValue)
        case .ternary: SIMDTernaryOperation.allCases.filter { !$0.goldenVectors.isEmpty }.map(\.rawValue)
        case .dualUnary: SIMDDualUnaryOperation.allCases.filter { !$0.goldenVectors.isEmpty }.map(\.rawValue)
        }
    }
}

// MARK: - Arity-Generic Golden Corpus Verification Helper

extension SIMDMathGoldenTests {
    private static func verifyGoldenSync<Vector: SIMDGoldenVector, Point, Key: Equatable>(
        name: String,
        vectors: [Vector],
        expectedMaxULP: UInt64,
        pointsOfInterest: [Point],
        vectorKey: (Vector) -> Key,
        pointKey: (Point) -> Key
    ) {
        let regenHint =
            "Re-run `swift run -c release --package-path Tools/SIMDAudit SIMDAudit --exhaustive --emit-golden Tests/SwiftSIMDMathTests`"
        #expect(
            vectors.allSatisfy { $0.maxULP == expectedMaxULP },
            "\(name) golden maxULP drifted from contractMaxULP (\(expectedMaxULP)). \(regenHint)"
        )
        let emittedAnchors = vectors.filter { $0.label.hasPrefix("anchor-") }.map(vectorKey)
        let expectedAnchors = pointsOfInterest.map(pointKey)
        #expect(
            emittedAnchors == expectedAnchors,
            "\(name) golden anchors drifted in value, count, or order from pointsOfInterest. \(regenHint)"
        )
    }

    private static func verifyGoldenVectors<Input, Output, Vector>(
        name: String,
        vectors: [Vector],
        input: (Vector) -> Input,
        evaluateLanes: (SIMDEvaluationWidth, [Input]) -> [Output],
        matches: (Vector, Output) -> Bool
    ) {
        #expect(!vectors.isEmpty, "Operation \(name) must declare certified golden vectors")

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
