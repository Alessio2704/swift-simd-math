import SwiftSIMDMathTestSupport
import Testing
import _SIMDIEEE754Testing

@Suite("SIMDMath IEEE-754 Special-Value Matrices & Cross-Lane Isolation")
struct SIMDMathIEEE754Tests {
    // MARK: - 1. IEEE-754 State Semantics & Homogeneous Width Bit-Identity

    @Test("IEEE-754 class matrix and pole semantics across all widths", arguments: SIMDOperation.allCases)
    func verifyIEEE754ClassMatrix(op: SIMDOperation) {
        let classCount = IEEE754Class.allCases.count
        switch op {
        case .unary(let u):
            let matrix = u.spec.ieee754Spec.classMatrixCases
            #expect(matrix.count >= classCount, "\(u) unary classMatrixCases count mismatch")
            Self.verifyClassMatrixSemantics(
                name: u.rawValue,
                cases: matrix,
                evaluateLanes: { u.evaluateLanes(at: $0, inputs: $1) },
                matches: { exp, out in exp.matches(out) },
                bitIdentical: { SIMDIEEE754.bitIdenticalOrBothNaN($0, $1) }
            )

        case .binary(let b):
            let matrix = b.spec.ieee754Spec.classMatrixCases
            #expect(matrix.count >= classCount * classCount, "\(b) binary classMatrixCases count mismatch")
            Self.verifyClassMatrixSemantics(
                name: b.rawValue,
                cases: matrix,
                evaluateLanes: { b.evaluateLanes(at: $0, inputs: $1) },
                matches: { exp, out in exp.matches(out) },
                bitIdentical: { SIMDIEEE754.bitIdenticalOrBothNaN($0, $1) }
            )

        case .ternary(let t):
            let matrix = t.spec.ieee754Spec.classMatrixCases
            #expect(
                matrix.count >= classCount * classCount * classCount,
                "\(t) ternary classMatrixCases count mismatch"
            )
            Self.verifyClassMatrixSemantics(
                name: t.rawValue,
                cases: matrix,
                evaluateLanes: { t.evaluateLanes(at: $0, inputs: $1) },
                matches: { exp, out in exp.matches(out) },
                bitIdentical: { SIMDIEEE754.bitIdenticalOrBothNaN($0, $1) }
            )

        case .dualUnary(let d):
            let matrix = d.spec.ieee754Spec.classMatrixCases
            #expect(matrix.count >= classCount, "\(d) dual-unary classMatrixCases count mismatch")
            Self.verifyClassMatrixSemantics(
                name: d.rawValue,
                cases: matrix,
                evaluateLanes: { d.evaluateLanes(at: $0, inputs: $1) },
                matches: { exp, out in exp.first.matches(out.first) && exp.second.matches(out.second) },
                bitIdentical: { lhs, rhs in
                    SIMDIEEE754.bitIdenticalOrBothNaN(lhs.first, rhs.first)
                        && SIMDIEEE754.bitIdenticalOrBothNaN(lhs.second, rhs.second)
                }
            )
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
                matrixInputs: u.spec.ieee754Spec.classMatrixCases.map(\.0),
                regimeAnchors: u.spec.criticalAnchors,
                evaluateLanes: { u.evaluateLanes(at: $0, inputs: $1) },
                bitIdentical: { SIMDIEEE754.bitIdenticalOrBothNaN($0, $1) }
            )

        case .binary(let b):
            Self.verifyCrossLaneBitIdentity(
                name: b.rawValue,
                matrixInputs: b.spec.ieee754Spec.classMatrixCases.map(\.0),
                regimeAnchors: b.spec.criticalAnchors.map { BinaryInput(a: $0.0, b: $0.1) },
                evaluateLanes: { b.evaluateLanes(at: $0, inputs: $1) },
                bitIdentical: { SIMDIEEE754.bitIdenticalOrBothNaN($0, $1) }
            )

        case .ternary(let t):
            Self.verifyCrossLaneBitIdentity(
                name: t.rawValue,
                matrixInputs: t.spec.ieee754Spec.classMatrixCases.map(\.0),
                regimeAnchors: t.spec.criticalAnchors.map { anchor in
                    TernaryInput(x: anchor.0, lower: anchor.1, upper: anchor.2)
                },
                evaluateLanes: { t.evaluateLanes(at: $0, inputs: $1) },
                bitIdentical: { SIMDIEEE754.bitIdenticalOrBothNaN($0, $1) }
            )

        case .dualUnary(let d):
            Self.verifyCrossLaneBitIdentity(
                name: d.rawValue,
                matrixInputs: d.spec.ieee754Spec.classMatrixCases.map(\.0),
                regimeAnchors: d.spec.criticalAnchors,
                evaluateLanes: { d.evaluateLanes(at: $0, inputs: $1) },
                bitIdentical: { lhs, rhs in
                    SIMDIEEE754.bitIdenticalOrBothNaN(lhs.first, rhs.first)
                        && SIMDIEEE754.bitIdenticalOrBothNaN(lhs.second, rhs.second)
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
        let classCount = IEEE754Class.allCases.count
        switch category {
        case .unary:
            return SIMDUnaryOperation.allCases
                .filter { $0.spec.ieee754Spec.classMatrixCases.count >= classCount }
                .map(\.rawValue)

        case .binary:
            return SIMDBinaryOperation.allCases
                .filter { $0.spec.ieee754Spec.classMatrixCases.count >= classCount * classCount }
                .map(\.rawValue)

        case .ternary:
            return SIMDTernaryOperation.allCases
                .filter { $0.spec.ieee754Spec.classMatrixCases.count >= classCount * classCount * classCount }
                .map(\.rawValue)

        case .dualUnary:
            return SIMDDualUnaryOperation.allCases
                .filter { $0.spec.ieee754Spec.classMatrixCases.count >= classCount }
                .map(\.rawValue)
        }
    }
}

// MARK: - Arity-Generic IEEE-754 Semantics & Cross-Lane Bit-Identity Helpers

extension SIMDMathIEEE754Tests {
    private static func verifyClassMatrixSemantics<Input, Output, Expected>(
        name: String,
        cases: [(Input, Expected)],
        evaluateLanes: (SIMDEvaluationWidth, [Input]) -> [Output],
        matches: (Expected, Output) -> Bool,
        bitIdentical: (Output, Output) -> Bool
    ) {
        for (input, expected) in cases {
            let scalarOut = evaluateLanes(.scalar, [input])[0]
            #expect(matches(expected, scalarOut), "\(name) scalar IEEE-754 mismatch")

            for vectorWidth in SIMDVectorWidth.allCases {
                let width = SIMDEvaluationWidth.vector(vectorWidth)
                let out = evaluateLanes(width, Array(repeating: input, count: width.laneCount))
                for lane in 0..<width.laneCount {
                    #expect(
                        bitIdentical(out[lane], scalarOut),
                        "\(name) \(width.swiftTypeName) homogeneous width drift")
                }
            }
        }
    }

    private static func verifyCrossLaneBitIdentity<Input, Output>(
        name: String,
        matrixInputs: [Input],
        regimeAnchors: [Input],
        evaluateLanes: (SIMDEvaluationWidth, [Input]) -> [Output],
        bitIdentical: (Output, Output) -> Bool
    ) {
        #expect(
            !matrixInputs.isEmpty && !regimeAnchors.isEmpty,
            "\(name) cross-lane isolation inputs must be non-empty")

        let isolatedMatrix = matrixInputs.map { evaluateLanes(.scalar, [$0])[0] }
        let isolatedAnchors = regimeAnchors.map { evaluateLanes(.scalar, [$0])[0] }

        for vectorWidth in SIMDVectorWidth.allCases {
            let width = SIMDEvaluationWidth.vector(vectorWidth)
            let lanes = width.laneCount

            // Phase A: special x special (100% of matrix cells packed into mixed batches)
            for base in stride(from: 0, to: matrixInputs.count, by: lanes) {
                let batch = (0..<lanes).map { matrixInputs[(base + $0) % matrixInputs.count] }
                let out = evaluateLanes(width, batch)
                for lane in 0..<lanes {
                    let idx = (base + lane) % matrixInputs.count
                    #expect(
                        bitIdentical(out[lane], isolatedMatrix[idx]),
                        "\(name) \(width.swiftTypeName) mixed-matrix lane \(lane) drifted from scalar")
                }
            }

            // Phase B: matrix x regimeAnchor cross product across rotating lane slots
            let siblingSlots = lanes - 1
            var step = 0
            for matrixIdx in 0..<matrixInputs.count {
                for anchorBase in stride(from: 0, to: regimeAnchors.count, by: siblingSlots) {
                    let matrixLane = step % lanes
                    step += 1
                    let batch: [Input] = (0..<lanes).map { lane in
                        if lane == matrixLane { return matrixInputs[matrixIdx] }
                        let siblingRank = lane < matrixLane ? lane : lane - 1
                        return regimeAnchors[(anchorBase + siblingRank) % regimeAnchors.count]
                    }
                    let out = evaluateLanes(width, batch)
                    for lane in 0..<lanes {
                        if lane == matrixLane {
                            #expect(
                                bitIdentical(out[lane], isolatedMatrix[matrixIdx]),
                                "\(name) \(width.swiftTypeName) matrix lane \(lane) drifted from scalar")
                        } else {
                            let siblingRank = lane < matrixLane ? lane : lane - 1
                            let anchorIdx = (anchorBase + siblingRank) % regimeAnchors.count
                            #expect(
                                bitIdentical(out[lane], isolatedAnchors[anchorIdx]),
                                "\(name) \(width.swiftTypeName) regime lane \(lane) bled from sibling matrix lane")
                        }
                    }
                }
            }
        }
    }
}
