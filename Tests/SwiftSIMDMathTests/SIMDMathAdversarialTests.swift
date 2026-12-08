import Foundation
import SwiftSIMDMathTestSupport
import Testing

@Suite("SIMDMath Layer 4: Parametric Adversarial Stress & Algebraic Invariants")
struct SIMDMathAdversarialTests {
    // MARK: - Unary Dense Regime Neighborhoods, Seeded Fuzz, Monotonicity & Parity

    @Test(
        "Unary dense regime neighborhoods, seeded fuzz, monotonicity, and parity",
        arguments: SIMDUnaryOperation.allCases
    )
    func verifyUnaryAdversarial(op: SIMDUnaryOperation) {
        let spec = op.spec
        let adv = op.adversarialSpec
        #expect(!adv.regimeAnchors.isEmpty, "\(op) must declare regimeAnchors")

        for anchor in adv.regimeAnchors {
            let window = denseULPNeighborhood(around: anchor, eligible: spec.exponentSweepEligible)
            verifyUnaryAllWidths(op, inputs: window, oracle: spec.oracle, maxULP: spec.maxULP)
            if let mono = adv.monotonicity {
                verifyUnaryMonotonic(op, sortedInputs: window.sorted(), direction: mono)
            }
        }

        let fuzz = adv.fuzzInputs()
        #expect(!fuzz.isEmpty, "\(op) fuzzInputs() must not be empty")
        verifyUnaryAllWidths(op, inputs: fuzz, oracle: spec.oracle, maxULP: spec.maxULP)

        if let mono = adv.monotonicity {
            verifyUnaryMonotonic(op, sortedInputs: fuzz.filter { $0.isFinite }.sorted(), direction: mono)
        }
        if let parity = adv.parity {
            verifyUnaryParity(op, inputs: fuzz, parity: parity)
        }
    }

    // MARK: - Binary 2D Exponent Fuzz, Table Midpoints, Commutativity & Algebraic Identities

    @Test(
        "Binary 2D adversarial fuzz, commutativity, and algebraic identities",
        arguments: SIMDBinaryOperation.allCases
    )
    func verifyBinaryAdversarial(op: SIMDBinaryOperation) {
        let spec = op.spec
        let adv = op.adversarialSpec

        let pairs = adv.fuzzPairs()
        #expect(!pairs.isEmpty, "\(op) fuzzPairs() must not be empty")
        let expected = pairs.map { ExpectedIEEE754Result.fromOracle(spec.oracle($0.a, $0.b), maxULP: spec.maxULP) }
        verifyBinaryAllWidths(op, pairs: pairs, expected: expected)

        let algebraic = adv.algebraicChecks()
        if !algebraic.isEmpty {
            verifyBinaryAllWidths(op, pairs: algebraic.map(\.0), expected: algebraic.map(\.1))
        }

        if adv.isCommutative {
            for base in stride(from: 0, to: pairs.count, by: 4) {
                let va = SIMD4((0..<4).map { pairs[(base + $0) % pairs.count].a })
                let vb = SIMD4((0..<4).map { pairs[(base + $0) % pairs.count].b })
                let ab = op.evaluate(va, vb)
                let ba = op.evaluate(vb, va)
                for lane in 0..<4 {
                    #expect(ab[lane] == ba[lane], "\(op) commutativity failed for (\(va[lane]), \(vb[lane]))")
                }
            }
        }
    }

    // MARK: - Ternary Bounds & Idempotence Invariants

    @Test(
        "Ternary adversarial fuzz, bounds invariant, and idempotence",
        arguments: SIMDTernaryOperation.allCases
    )
    func verifyTernaryAdversarial(op: SIMDTernaryOperation) {
        _ = runTernaryAdversarial(op)
    }

    func runTernaryAdversarial(_ op: SIMDTernaryOperation) -> Set<SIMDVectorWidth> {
        let spec = op.spec
        let adv = op.adversarialSpec
        let triplets = adv.fuzzTriplets()
        #expect(!triplets.isEmpty, "\(op) fuzzTriplets() must not be empty")
        return verifyTernaryAllWidths(
            op,
            triplets: triplets,
            oracle: spec.oracle,
            maxULP: spec.maxULP,
            checkIdempotenceAndBounds: adv.checkIdempotenceAndBounds
        )
    }

    // MARK: - Dual-Unary Dense Windows, Pythagorean Identity & Parity

    @Test(
        "Dual-unary dense windows, seeded fuzz, Pythagorean identity, and parity",
        arguments: SIMDDualUnaryOperation.allCases
    )
    func verifyDualAdversarial(op: SIMDDualUnaryOperation) {
        _ = runDualAdversarial(op)
    }

    func runDualAdversarial(_ op: SIMDDualUnaryOperation) -> Set<SIMDVectorWidth> {
        let spec = op.spec
        let adv = op.adversarialSpec
        #expect(!adv.regimeAnchors.isEmpty, "\(op) must declare regimeAnchors")

        var inputs = adv.fuzzInputs()
        #expect(!inputs.isEmpty, "\(op) fuzzInputs() must not be empty")
        for anchor in adv.regimeAnchors {
            inputs.append(contentsOf: denseULPNeighborhood(around: anchor) { $0.isFinite })
        }

        return verifyDualAllWidths(
            op,
            inputs: inputs,
            oracle: spec.oracle,
            maxULP: spec.maxULP,
            checkPythagorean: adv.checkPythagorean,
            checkParity: adv.checkParity
        )
    }

    // MARK: - Compile-Time Exhaustive Category Coverage Gate (Zero default: Branches)

    @Test(
        "Every operation category executes non-empty Layer 4 Adversarial specs",
        arguments: SIMDOperationCategory.allCases)
    func verifyCategoryAdversarialCoverage(category: SIMDOperationCategory) {
        let (verifiedOps, coveredWidths) = Self.validatedAdversarialCoverage(for: category)
        #expect(verifiedOps == category.operationNames, "Category \(category.rawValue) adversarial coverage mismatch")
        let widthNames = coveredWidths.sorted { lhs, rhs in lhs.laneCount < rhs.laneCount }.map(\.swiftTypeName)
        #expect(
            coveredWidths == Set(SIMDVectorWidth.allCases),
            "Category \(category.rawValue) Layer 4 Adversarial only verified \(widthNames)"
        )
    }

    private static func validatedAdversarialCoverage(
        for category: SIMDOperationCategory
    ) -> (ops: [String], widths: Set<SIMDVectorWidth>) {
        let suite = Self()
        switch category {
        case .unary:
            let ops = SIMDUnaryOperation.allCases.filter { op in
                let adv = op.adversarialSpec
                return !adv.regimeAnchors.isEmpty && !adv.fuzzInputs().isEmpty
            }.map(\.rawValue)
            let widths =
                SIMDUnaryOperation.allCases.first.map { op in
                    suite.verifyUnaryAllWidths(
                        op, inputs: Array(op.adversarialSpec.fuzzInputs().prefix(8)),
                        oracle: op.spec.oracle, maxULP: op.spec.maxULP
                    )
                } ?? []
            return (ops, widths)

        case .binary:
            let ops = SIMDBinaryOperation.allCases.filter { !$0.adversarialSpec.fuzzPairs().isEmpty }.map(\.rawValue)
            let widths: Set<SIMDVectorWidth> =
                SIMDBinaryOperation.allCases.first.map { op in
                    let pairs = Array(op.adversarialSpec.fuzzPairs().prefix(8))
                    let exp = pairs.map { pair in
                        ExpectedIEEE754Result.fromOracle(op.spec.oracle(pair.a, pair.b), maxULP: op.spec.maxULP)
                    }
                    return suite.verifyBinaryAllWidths(op, pairs: pairs, expected: exp)
                } ?? []
            return (ops, widths)

        case .ternary:
            let ops = SIMDTernaryOperation.allCases.filter { !$0.adversarialSpec.fuzzTriplets().isEmpty }.map(
                \.rawValue)
            let widths = SIMDTernaryOperation.allCases.first.map { suite.runTernaryAdversarial($0) } ?? []
            return (ops, widths)

        case .dualUnary:
            let ops = SIMDDualUnaryOperation.allCases.filter { op in
                let adv = op.adversarialSpec
                return !adv.regimeAnchors.isEmpty && !adv.fuzzInputs().isEmpty
            }.map(\.rawValue)
            let widths = SIMDDualUnaryOperation.allCases.first.map { suite.runDualAdversarial($0) } ?? []
            return (ops, widths)
        }
    }
}
