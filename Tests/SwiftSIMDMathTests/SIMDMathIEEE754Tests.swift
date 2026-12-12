import SwiftSIMDMathTestSupport
import Testing

@Suite("SIMDMath IEEE-754 Special-Value Matrices & Mixed-Lane Isolation")
struct SIMDMathIEEE754Tests {
    // MARK: - Unified 45-Op IEEE-754 Class Matrix & 0-ULP Poison-Lane Isolation

    @Test("IEEE-754 class matrix, poles, and 0-ULP mixed-lane isolation", arguments: SIMDOperation.allCases)
    func verifyIEEE754(op: SIMDOperation) {
        switch op {
        case .unary(let u):
            let matrix = u.spec.ieee754Spec.classMatrixCases
            #expect(matrix.count >= IEEE754Class.allCases.count, "\(u) unary classMatrixCases count mismatch")
            Self.verifyMatrix(
                name: u.rawValue,
                cases: matrix,
                checkHomogeneous: true,
                evaluateLanes: { u.evaluateLanes(at: $0, inputs: $1) },
                matches: { exp, out in exp.matches(out) },
                bitIdentical: { ieee754BitIdenticalOrBothNaN($0, $1) }
            )

        case .binary(let b):
            let matrix = b.spec.ieee754Spec.classMatrixCases
            #expect(!matrix.isEmpty, "\(b) binary classMatrixCases must not be empty")
            Self.verifyMatrix(
                name: b.rawValue,
                cases: matrix,
                checkHomogeneous: true,
                evaluateLanes: { b.evaluateLanes(at: $0, inputs: $1) },
                matches: { exp, out in exp.matches(out) },
                bitIdentical: { ieee754BitIdenticalOrBothNaN($0, $1) }
            )

        case .ternary(let t):
            let matrix = t.spec.ieee754Spec.classMatrixCases
            #expect(matrix.count == 1000, "\(t) ternary class matrix must contain all 1000 cells")
            Self.verifyMatrix(
                name: t.rawValue,
                cases: matrix,
                checkHomogeneous: false,
                evaluateLanes: { t.evaluateLanes(at: $0, inputs: $1) },
                matches: { exp, out in exp.matches(out) },
                bitIdentical: { ieee754BitIdenticalOrBothNaN($0, $1) }
            )

        case .dualUnary(let d):
            let matrix = d.spec.ieee754Spec.classMatrixCases
            #expect(matrix.count == IEEE754Class.allCases.count, "\(d) dual-unary classMatrixCases count mismatch")
            Self.verifyMatrix(
                name: d.rawValue,
                cases: matrix,
                checkHomogeneous: true,
                evaluateLanes: { d.evaluateLanes(at: $0, inputs: $1) },
                matches: { exp, out in exp.first.matches(out.first) && exp.second.matches(out.second) },
                bitIdentical: { lhs, rhs in
                    ieee754BitIdenticalOrBothNaN(lhs.first, rhs.first)
                        && ieee754BitIdenticalOrBothNaN(lhs.second, rhs.second)
                }
            )
        }
    }

    // MARK: - Unified 45-Op Mixed Fast/Slow-Path POI + IEEE-754 Poison-Lane 0-ULP Isolation

    @Test("Mixed fast-path, slow-path POI, and IEEE-754 poison-lane 0-ULP isolation", arguments: SIMDOperation.allCases)
    func verifyMixedRegimePoisonIsolation(op: SIMDOperation) {
        switch op {
        case .unary(let u):
            Self.verifyMixedRegimePoison(
                name: u.rawValue,
                vectors: u.mpfrGoldenVectors,
                poisonCases: u.spec.ieee754Spec.classMatrixCases,
                adapter: MixedPoisonAdapter(
                    vectorInput: { $0.input },
                    evaluateLanes: { u.evaluateLanes(at: $0, inputs: $1) },
                    matchesVector: { u.spec.matchesGoldenVector($0, actual: $1) },
                    matchesPoison: { $0.matches($1) },
                    bitIdentical: { ieee754BitIdenticalOrBothNaN($0, $1) }
                )
            )

        case .binary(let b):
            Self.verifyMixedRegimePoison(
                name: b.rawValue,
                vectors: b.mpfrGoldenVectors,
                poisonCases: Self.sampleBinaryPoisonCases(from: b.spec.ieee754Spec.classMatrixCases),
                adapter: MixedPoisonAdapter(
                    vectorInput: { BinaryInput(a: $0.firstInput, b: $0.secondInput) },
                    evaluateLanes: { b.evaluateLanes(at: $0, inputs: $1) },
                    matchesVector: { ieee754MatchesReference($1, expectedBits: $0.expectedBits, maxULP: $0.maxULP) },
                    matchesPoison: { $0.matches($1) },
                    bitIdentical: { ieee754BitIdenticalOrBothNaN($0, $1) }
                )
            )

        case .ternary(let t):
            Self.verifyMixedRegimePoison(
                name: t.rawValue,
                vectors: t.mpfrGoldenVectors,
                poisonCases: Self.sampleTernaryPoisonCases(from: t.spec.ieee754Spec.classMatrixCases),
                adapter: MixedPoisonAdapter(
                    vectorInput: { TernaryInput(x: $0.firstInput, lower: $0.secondInput, upper: $0.thirdInput) },
                    evaluateLanes: { t.evaluateLanes(at: $0, inputs: $1) },
                    matchesVector: { ieee754MatchesReference($1, expectedBits: $0.expectedBits, maxULP: $0.maxULP) },
                    matchesPoison: { $0.matches($1) },
                    bitIdentical: { ieee754BitIdenticalOrBothNaN($0, $1) }
                )
            )

        case .dualUnary(let d):
            Self.verifyMixedRegimePoison(
                name: d.rawValue,
                vectors: d.mpfrGoldenVectors,
                poisonCases: d.spec.ieee754Spec.classMatrixCases,
                adapter: MixedPoisonAdapter(
                    vectorInput: { $0.input },
                    evaluateLanes: { d.evaluateLanes(at: $0, inputs: $1) },
                    matchesVector: { vector, out in
                        ieee754MatchesReference(
                            out.first, expectedBits: vector.expectedFirstBits, maxULP: vector.maxULP)
                            && ieee754MatchesReference(
                                out.second, expectedBits: vector.expectedSecondBits, maxULP: vector.maxULP)
                    },
                    matchesPoison: { $0.first.matches($1.first) && $0.second.matches($1.second) },
                    bitIdentical: { lhs, rhs in
                        ieee754BitIdenticalOrBothNaN(lhs.first, rhs.first)
                            && ieee754BitIdenticalOrBothNaN(lhs.second, rhs.second)
                    }
                )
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
            SIMDUnaryOperation.allCases.filter { !$0.spec.ieee754Spec.classMatrixCases.isEmpty }.map(\.rawValue)

        case .binary:
            SIMDBinaryOperation.allCases.filter { !$0.spec.ieee754Spec.classMatrixCases.isEmpty }.map(\.rawValue)

        case .ternary:
            SIMDTernaryOperation.allCases.filter { $0.spec.ieee754Spec.classMatrixCases.count == 1000 }.map(\.rawValue)

        case .dualUnary:
            SIMDDualUnaryOperation.allCases.filter { !$0.spec.ieee754Spec.classMatrixCases.isEmpty }.map(\.rawValue)
        }
    }
}

// MARK: - Arity-Generic Width & Poison-Lane Verification Helper

extension SIMDMathIEEE754Tests {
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

    private struct MixedPoisonAdapter<Input, Output, Vector, Expected> {
        let vectorInput: (Vector) -> Input
        let evaluateLanes: (SIMDEvaluationWidth, [Input]) -> [Output]
        let matchesVector: (Vector, Output) -> Bool
        let matchesPoison: (Expected, Output) -> Bool
        let bitIdentical: (Output, Output) -> Bool
    }

    private static func verifyMixedRegimePoison<Input, Output, Vector, Expected>(
        name: String,
        vectors: [Vector],
        poisonCases: [(Input, Expected)],
        adapter: MixedPoisonAdapter<Input, Output, Vector, Expected>
    ) {
        #expect(!vectors.isEmpty && !poisonCases.isEmpty, "\(name) mixed-regime poison inputs must be non-empty")
        let isolatedVectors = vectors.map { adapter.evaluateLanes(.scalar, [adapter.vectorInput($0)])[0] }
        let isolatedPoison = poisonCases.map { adapter.evaluateLanes(.scalar, [$0.0])[0] }
        let stepCount = Swift.max(vectors.count, poisonCases.count)

        for vectorWidth in SIMDVectorWidth.allCases {
            let width = SIMDEvaluationWidth.vector(vectorWidth)
            let lanes = width.laneCount
            for step in 0..<stepCount {
                let poisonIdx = step % poisonCases.count
                let poisonLane = step % lanes
                let batch: [Input] = (0..<lanes).map { lane in
                    if lane == poisonLane { return poisonCases[poisonIdx].0 }
                    return adapter.vectorInput(vectors[(step + lane) % vectors.count])
                }
                let out = adapter.evaluateLanes(width, batch)
                for lane in 0..<lanes {
                    if lane == poisonLane {
                        #expect(
                            adapter.bitIdentical(out[lane], isolatedPoison[poisonIdx]),
                            "\(name) \(width.swiftTypeName) poison lane \(lane) drifted from scalar")
                        #expect(
                            adapter.matchesPoison(poisonCases[poisonIdx].1, out[lane]),
                            "\(name) \(width.swiftTypeName) poison lane \(lane) special-value mismatch")
                    } else {
                        let vIdx = (step + lane) % vectors.count
                        #expect(
                            adapter.bitIdentical(out[lane], isolatedVectors[vIdx]),
                            "\(name) \(width.swiftTypeName) regime lane \(lane) bled from sibling poison lane")
                        #expect(
                            adapter.matchesVector(vectors[vIdx], out[lane]),
                            "\(name) \(width.swiftTypeName) regime lane \(lane) golden mismatch under poison sibling")
                    }
                }
            }
        }
    }

    private static func sampleBinaryPoisonCases(
        from matrix: [(BinaryInput, ExpectedIEEE754Result)]
    ) -> [(BinaryInput, ExpectedIEEE754Result)] {
        let nonNormal = matrix.filter { !$0.0.a.isNormal || !$0.0.b.isNormal }
        let strideStep = Swift.max(1, nonNormal.count / 24)
        return stride(from: 0, to: nonNormal.count, by: strideStep).map { nonNormal[$0] }
    }

    private static func sampleTernaryPoisonCases(
        from matrix: [(TernaryInput, ExpectedIEEE754Result)]
    ) -> [(TernaryInput, ExpectedIEEE754Result)] {
        let nonNormal = matrix.filter { !$0.0.x.isNormal || !$0.0.lower.isNormal || !$0.0.upper.isNormal }
        let strideStep = Swift.max(1, nonNormal.count / 27)
        return stride(from: 0, to: nonNormal.count, by: strideStep).map { nonNormal[$0] }
    }
}
