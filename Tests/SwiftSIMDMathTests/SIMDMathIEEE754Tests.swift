import SwiftSIMDMathTestSupport
import Testing
import _SIMDTesting

@Suite("SIMDMath IEEE-754 Special-Value Matrices & Cross-Lane Isolation")
struct SIMDMathIEEE754Tests {
    // MARK: - 1. IEEE-754 State Semantics & Homogeneous Width Bit-Identity

    @Test("IEEE-754 class matrix and pole semantics across all widths", arguments: SIMDOperation.allCases)
    func verifyIEEE754ClassMatrix(op: SIMDOperation) {
        let classCount = IEEE754Class.allCases.count
        switch op {
        case .unary(let u):
            let matrix = u.spec.ieee754Spec.classMatrixCases(for: u.spec.mathProperties.domain)
            #expect(matrix.count >= classCount, "\(u) unary classMatrixCases count mismatch")
            Self.verifyClassMatrixSemantics(name: u.rawValue, cases: matrix) { u.evaluateLanes(at: $0, inputs: $1) }

        case .binary(let b):
            let matrix = b.spec.ieee754Spec.classMatrixCases(for: b.spec.mathProperties.domain)
            #expect(matrix.count >= classCount * classCount, "\(b) binary classMatrixCases count mismatch")
            Self.verifyClassMatrixSemantics(name: b.rawValue, cases: matrix) { b.evaluateLanes(at: $0, inputs: $1) }

        case .ternary(let t):
            let matrix = t.spec.ieee754Spec.classMatrixCases(for: t.spec.mathProperties.domain)
            #expect(
                matrix.count >= classCount * classCount * classCount,
                "\(t) ternary classMatrixCases count mismatch"
            )
            Self.verifyClassMatrixSemantics(name: t.rawValue, cases: matrix) { t.evaluateLanes(at: $0, inputs: $1) }

        case .dualUnary(let d):
            let matrix = d.spec.ieee754Spec.classMatrixCases(for: d.spec.mathProperties.domain)
            #expect(matrix.count >= classCount, "\(d) dual-unary classMatrixCases count mismatch")
            Self.verifyClassMatrixSemantics(name: d.rawValue, cases: matrix) { d.evaluateLanes(at: $0, inputs: $1) }
        }
    }

    // MARK: - 2. Cross-Lane 0-ULP Isolation (Special x Special & Regime Anchors x Poison)

    @Test(
        "0-ULP cross-lane isolation across mixed special classes and regime anchors",
        arguments: SIMDOperation.allCases
    )
    func verifyCrossLaneIsolation(op: SIMDOperation) {
        switch op {
        case .unary(let u):
            Self.verifyCrossLaneBitIdentity(
                name: u.rawValue,
                matrixInputs: u.spec.mathProperties.domain.ieee754ProbeInputs,
                pointsOfInterest: u.spec.pointsOfInterest
            ) { u.evaluateLanes(at: $0, inputs: $1) }

        case .binary(let b):
            Self.verifyCrossLaneBitIdentity(
                name: b.rawValue,
                matrixInputs: b.spec.mathProperties.domain.ieee754ProbeInputs,
                pointsOfInterest: b.spec.pointsOfInterest.map { BinaryInput(a: $0.0, b: $0.1) }
            ) { b.evaluateLanes(at: $0, inputs: $1) }

        case .ternary(let t):
            Self.verifyCrossLaneBitIdentity(
                name: t.rawValue,
                matrixInputs: t.spec.mathProperties.domain.ieee754ProbeInputs,
                pointsOfInterest: t.spec.pointsOfInterest.map { anchor in
                    TernaryInput(a: anchor.0, b: anchor.1, c: anchor.2)
                }
            ) { t.evaluateLanes(at: $0, inputs: $1) }

        case .dualUnary(let d):
            Self.verifyCrossLaneBitIdentity(
                name: d.rawValue,
                matrixInputs: d.spec.mathProperties.domain.ieee754ProbeInputs,
                pointsOfInterest: d.spec.pointsOfInterest
            ) { d.evaluateLanes(at: $0, inputs: $1) }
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
        let classCount = IEEE754Class.allCases.count
        switch category {
        case .unary:
            return SIMDUnaryOperation.allCases
                .filter { $0.spec.ieee754Spec.classMatrixCases(for: $0.spec.mathProperties.domain).count >= classCount }
                .map(\.rawValue)

        case .binary:
            return SIMDBinaryOperation.allCases
                .filter { op in
                    op.spec.ieee754Spec.classMatrixCases(for: op.spec.mathProperties.domain).count
                        >= classCount * classCount
                }
                .map(\.rawValue)

        case .ternary:
            return SIMDTernaryOperation.allCases
                .filter { op in
                    op.spec.ieee754Spec.classMatrixCases(for: op.spec.mathProperties.domain).count
                        >= classCount * classCount * classCount
                }
                .map(\.rawValue)

        case .dualUnary:
            return SIMDDualUnaryOperation.allCases
                .filter { $0.spec.ieee754Spec.classMatrixCases(for: $0.spec.mathProperties.domain).count >= classCount }
                .map(\.rawValue)
        }
    }
}

// MARK: - Arity-Generic IEEE-754 Semantics & Cross-Lane Bit-Identity Helpers

extension SIMDMathIEEE754Tests {
    private static func verifyClassMatrixSemantics<Input, Expected: IEEE754Expectation>(
        name: String,
        cases: [(Input, Expected)],
        evaluateLanes: (SIMDEvaluationWidth, [Input]) -> [Expected.Output]
    ) {
        for (input, expected) in cases {
            let scalarOut = evaluateLanes(.scalar, [input])[0]
            #expect(expected.matches(scalarOut), "\(name) scalar IEEE-754 mismatch")

            for vectorWidth in SIMDVectorWidth.allCases {
                let width = SIMDEvaluationWidth.vector(vectorWidth)
                let out = evaluateLanes(width, Array(repeating: input, count: width.laneCount))
                for lane in 0..<width.laneCount {
                    #expect(
                        out[lane].isBitIdenticalOrBothNaN(to: scalarOut),
                        "\(name) \(width.swiftTypeName) homogeneous width drift")
                }
            }
        }
    }

    private static func verifyCrossLaneBitIdentity<Input, Output: IEEE754BitIdentical>(
        name: String,
        matrixInputs: [Input],
        pointsOfInterest: [Input],
        evaluateLanes: (SIMDEvaluationWidth, [Input]) -> [Output]
    ) {
        #expect(
            !matrixInputs.isEmpty && !pointsOfInterest.isEmpty,
            "\(name) cross-lane isolation inputs must be non-empty")

        let isolatedMatrix = matrixInputs.map { evaluateLanes(.scalar, [$0])[0] }
        let isolatedPointsOfInterest = pointsOfInterest.map { evaluateLanes(.scalar, [$0])[0] }

        for vectorWidth in SIMDVectorWidth.allCases {
            let width = SIMDEvaluationWidth.vector(vectorWidth)
            let lanes = width.laneCount

            // Phase A: special x special (100% of matrix cells packed into mixed batches)
            width.forEachWrappedBatch(of: matrixInputs) { batch, indices in
                let out = evaluateLanes(width, batch)
                for lane in 0..<lanes {
                    #expect(
                        out[lane].isBitIdenticalOrBothNaN(to: isolatedMatrix[indices[lane]]),
                        "\(name) \(width.swiftTypeName) mixed-matrix lane \(lane) drifted from scalar")
                }
            }

            // Phase B: matrix x pointsOfInterest cross product across rotating lane slots
            let siblingSlots = lanes - 1
            var step = 0
            for matrixIdx in 0..<matrixInputs.count {
                for poiBase in stride(from: 0, to: pointsOfInterest.count, by: siblingSlots) {
                    let matrixLane = step % lanes
                    step += 1
                    let batch: [Input] = (0..<lanes).map { lane in
                        if lane == matrixLane { return matrixInputs[matrixIdx] }
                        let siblingRank = lane < matrixLane ? lane : lane - 1
                        return pointsOfInterest[(poiBase + siblingRank) % pointsOfInterest.count]
                    }
                    let out = evaluateLanes(width, batch)
                    for lane in 0..<lanes {
                        if lane == matrixLane {
                            #expect(
                                out[lane].isBitIdenticalOrBothNaN(to: isolatedMatrix[matrixIdx]),
                                "\(name) \(width.swiftTypeName) matrix lane \(lane) drifted from scalar")
                        } else {
                            let siblingRank = lane < matrixLane ? lane : lane - 1
                            let poiIdx = (poiBase + siblingRank) % pointsOfInterest.count
                            #expect(
                                out[lane].isBitIdenticalOrBothNaN(to: isolatedPointsOfInterest[poiIdx]),
                                "\(name) \(width.swiftTypeName) regime lane \(lane) bled from sibling matrix lane")
                        }
                    }
                }
            }
        }
    }
}
