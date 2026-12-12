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
                    u.spec.matchesGoldenVector(vector, actual: out)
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

    // MARK: - Compile-Time Exhaustive Category Coverage & Drift Guards (Zero default: Branches)

    @Test(
        "Golden corpus stays in sync with shared criticalAnchors and contractMaxULP",
        arguments: SIMDOperation.allCases
    )
    func verifyGoldenCorpusSyncWithContracts(op: SIMDOperation) {
        let regenHint =
            "Re-run `swift run -c release --package-path Tools/MPFRAudit MPFRAudit --exhaustive --emit-golden Tests/SwiftSIMDMathTests`"
        switch op {
        case .unary(let u):
            let vectors = u.mpfrGoldenVectors
            #expect(
                vectors.allSatisfy { $0.maxULP == u.spec.maxULP },
                "\(u) golden maxULP drifted from contractMaxULP (\(u.spec.maxULP)). \(regenHint)"
            )
            let emittedAnchors = Set(vectors.filter { $0.label.hasPrefix("anchor-") }.map(\.inputBits))
            let expectedAnchors = Set(u.spec.criticalAnchors.map(\.bitPattern))
            #expect(
                emittedAnchors == expectedAnchors,
                "\(u) golden anchors drifted from criticalAnchors. \(regenHint)"
            )

        case .binary(let b):
            let vectors = b.mpfrGoldenVectors
            #expect(
                vectors.allSatisfy { $0.maxULP == b.spec.maxULP },
                "\(b) golden maxULP drifted from contractMaxULP (\(b.spec.maxULP)). \(regenHint)"
            )
            let emittedAnchors = Set(
                vectors.filter { $0.label.hasPrefix("anchor-") }.map { "\($0.firstInputBits):\($0.secondInputBits)" }
            )
            let expectedAnchors = Set(b.spec.criticalAnchors.map { "\($0.0.bitPattern):\($0.1.bitPattern)" })
            #expect(
                emittedAnchors == expectedAnchors,
                "\(b) golden anchors drifted from criticalAnchors. \(regenHint)"
            )

        case .ternary(let t):
            let vectors = t.mpfrGoldenVectors
            #expect(
                vectors.allSatisfy { $0.maxULP == t.spec.maxULP },
                "\(t) golden maxULP drifted from contractMaxULP (\(t.spec.maxULP)). \(regenHint)"
            )
            let emittedAnchors = Set(
                vectors.filter { $0.label.hasPrefix("anchor-") }.map { v in
                    "\(v.firstInputBits):\(v.secondInputBits):\(v.thirdInputBits)"
                }
            )
            let expectedAnchors = Set(
                t.spec.criticalAnchors.map { "\($0.0.bitPattern):\($0.1.bitPattern):\($0.2.bitPattern)" }
            )
            #expect(
                emittedAnchors == expectedAnchors,
                "\(t) golden anchors drifted from criticalAnchors. \(regenHint)"
            )

        case .dualUnary(let d):
            let vectors = d.mpfrGoldenVectors
            #expect(
                vectors.allSatisfy { $0.maxULP == d.spec.maxULP },
                "\(d) golden maxULP drifted from contractMaxULP (\(d.spec.maxULP)). \(regenHint)"
            )
            let emittedAnchors = Set(vectors.filter { $0.label.hasPrefix("anchor-") }.map(\.inputBits))
            let expectedAnchors = Set(d.spec.criticalAnchors.map(\.bitPattern))
            #expect(
                emittedAnchors == expectedAnchors,
                "\(d) golden anchors drifted from criticalAnchors. \(regenHint)"
            )
        }
    }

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
