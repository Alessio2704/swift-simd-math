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
            verifyUnaryAllWidths(op, inputs: window, oracle: spec.oracle)
            if let mono = adv.monotonicity {
                verifyUnaryMonotonic(op, sortedInputs: window.sorted(), direction: mono)
            }
        }

        let fuzz = adv.fuzzInputs()
        #expect(!fuzz.isEmpty, "\(op) fuzzInputs() must not be empty")
        verifyUnaryAllWidths(op, inputs: fuzz, oracle: spec.oracle)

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
        let expected =
            spec.oracle.map { oracle in
                pairs.map { ExpectedIEEE754Result.fromOracle(oracle($0.a, $0.b), maxULP: 0) }
            } ?? []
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

    func runTernaryAdversarial(_ op: SIMDTernaryOperation) -> Set<SIMDEvaluationWidth> {
        let spec = op.spec
        let adv = op.adversarialSpec
        let triplets = adv.fuzzTriplets()
        #expect(!triplets.isEmpty, "\(op) fuzzTriplets() must not be empty")
        guard let oracle = spec.oracle else {
            Issue.record("\(op) missing ternary oracle")
            return []
        }
        return verifyTernaryAllWidths(
            op,
            triplets: triplets,
            oracle: oracle,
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

    func runDualAdversarial(_ op: SIMDDualUnaryOperation) -> Set<SIMDEvaluationWidth> {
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
            coveredWidths == Set(SIMDEvaluationWidth.allCases),
            "Category \(category.rawValue) Layer 4 Adversarial only verified \(widthNames)"
        )
    }

    private static func validatedAdversarialCoverage(
        for category: SIMDOperationCategory
    ) -> (ops: [String], widths: Set<SIMDEvaluationWidth>) {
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
                        op, inputs: Array(op.adversarialSpec.fuzzInputs().prefix(8)), oracle: op.spec.oracle
                    )
                } ?? []
            return (ops, widths)

        case .binary:
            let ops = SIMDBinaryOperation.allCases.filter { !$0.adversarialSpec.fuzzPairs().isEmpty }.map(\.rawValue)
            let widths: Set<SIMDEvaluationWidth> =
                SIMDBinaryOperation.allCases.first.map { op in
                    let pairs = Array(op.adversarialSpec.fuzzPairs().prefix(8))
                    let exp =
                        op.spec.oracle.map { oracle in
                            pairs.map { ExpectedIEEE754Result.fromOracle(oracle($0.a, $0.b), maxULP: 0) }
                        } ?? []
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

extension SIMDMathAdversarialTests {
    @discardableResult
    func verifyUnaryAllWidths(
        _ op: SIMDUnaryOperation,
        inputs: [Double],
        oracle: (@Sendable (Double) -> Double)?
    ) -> Set<SIMDEvaluationWidth> {
        guard !inputs.isEmpty else { return [] }
        var coveredWidths: Set<SIMDEvaluationWidth> = []
        let count = inputs.count
        for base in stride(from: 0, to: count, by: 8) {
            let v8 = SIMD8((0..<8).map { inputs[(base + $0) % count] })
            let r8 = op.evaluate(v8)
            for width in SIMDEvaluationWidth.allCases {
                coveredWidths.insert(width)
                switch width {
                case .scalar:
                    for lane in 0..<8 {
                        let r1 = op.evaluate(v8[lane])
                        #expect(
                            Self.bitIdenticalOrBothNaN(r1, r8[lane]),
                            "\(op) Double/SIMD8 mismatch at \(v8[lane])")
                    }

                case .vector(.lanes2):
                    let r2 = SIMD8<Double>(
                        lowHalf: SIMD4(
                            lowHalf: op.evaluate(v8.lowHalf.lowHalf), highHalf: op.evaluate(v8.lowHalf.highHalf)),
                        highHalf: SIMD4(
                            lowHalf: op.evaluate(v8.highHalf.lowHalf), highHalf: op.evaluate(v8.highHalf.highHalf))
                    )
                    for lane in 0..<8 {
                        #expect(r2[lane].bitPattern == r8[lane].bitPattern, "\(op) SIMD2/SIMD8 mismatch at \(v8[lane])")
                    }

                case .vector(.lanes4):
                    let r4 = SIMD8<Double>(lowHalf: op.evaluate(v8.lowHalf), highHalf: op.evaluate(v8.highHalf))
                    for lane in 0..<8 {
                        #expect(r4[lane].bitPattern == r8[lane].bitPattern, "\(op) SIMD4/SIMD8 mismatch at \(v8[lane])")
                    }

                case .vector(.lanes8):
                    if let oracle {
                        for lane in 0..<8 {
                            let expected = ExpectedIEEE754Result.fromOracle(oracle(v8[lane]), maxULP: 0)
                            #expect(expected.matches(r8[lane]), "\(op) SIMD8(\(v8[lane])) -> \(r8[lane])")
                        }
                    }
                }
            }
        }
        return coveredWidths
    }

    func verifyUnaryMonotonic(
        _ op: SIMDUnaryOperation,
        sortedInputs: [Double],
        direction: MonotonicityInvariant
    ) {
        guard sortedInputs.count >= 2 else { return }
        var outputs: [Double] = []
        outputs.reserveCapacity(sortedInputs.count)
        let count = sortedInputs.count
        for base in stride(from: 0, to: count, by: 4) {
            let v4 = SIMD4((0..<4).map { sortedInputs[min(base + $0, count - 1)] })
            let r4 = op.evaluate(v4)
            for lane in 0..<4 where base + lane < count {
                outputs.append(r4[lane])
            }
        }
        for idx in 1..<outputs.count {
            let ok =
                direction == .nonDecreasing
                ? outputs[idx - 1] <= outputs[idx]
                : outputs[idx - 1] >= outputs[idx]
            #expect(
                ok,
                "\(op) monotonicity violated: f(\(sortedInputs[idx - 1]))=\(outputs[idx - 1]) vs f(\(sortedInputs[idx]))=\(outputs[idx])"
            )
        }
    }

    func verifyUnaryParity(_ op: SIMDUnaryOperation, inputs: [Double], parity: ParityInvariant) {
        let count = inputs.count
        for base in stride(from: 0, to: count, by: 4) {
            let v = SIMD4((0..<4).map { inputs[(base + $0) % count] })
            let pos = op.evaluate(v)
            let neg = op.evaluate(-v)
            for lane in 0..<4 {
                if parity == .odd {
                    #expect(neg[lane] == -pos[lane], "\(op) odd parity failed at x=\(v[lane])")
                } else if parity == .even {
                    #expect(neg[lane] == pos[lane], "\(op) even parity failed at x=\(v[lane])")
                }
            }
        }
    }

    @discardableResult
    func verifyBinaryAllWidths(
        _ op: SIMDBinaryOperation,
        pairs: [BinaryInput],
        expected: [ExpectedIEEE754Result]
    ) -> Set<SIMDEvaluationWidth> {
        guard !pairs.isEmpty else { return [] }
        var coveredWidths: Set<SIMDEvaluationWidth> = []
        let count = pairs.count
        for base in stride(from: 0, to: count, by: 8) {
            let va8 = SIMD8((0..<8).map { pairs[(base + $0) % count].a })
            let vb8 = SIMD8((0..<8).map { pairs[(base + $0) % count].b })
            let r8 = op.evaluate(va8, vb8)
            for width in SIMDEvaluationWidth.allCases {
                coveredWidths.insert(width)
                switch width {
                case .scalar:
                    for lane in 0..<8 {
                        let r1 = op.evaluate(va8[lane], vb8[lane])
                        #expect(Self.bitIdenticalOrBothNaN(r1, r8[lane]), "\(op) Double/SIMD8 mismatch")
                    }

                case .vector(.lanes2):
                    let r2 = SIMD8<Double>(
                        lowHalf: SIMD4(
                            lowHalf: op.evaluate(va8.lowHalf.lowHalf, vb8.lowHalf.lowHalf),
                            highHalf: op.evaluate(va8.lowHalf.highHalf, vb8.lowHalf.highHalf)),
                        highHalf: SIMD4(
                            lowHalf: op.evaluate(va8.highHalf.lowHalf, vb8.highHalf.lowHalf),
                            highHalf: op.evaluate(va8.highHalf.highHalf, vb8.highHalf.highHalf))
                    )
                    for lane in 0..<8 {
                        #expect(r2[lane].bitPattern == r8[lane].bitPattern, "\(op) SIMD2/SIMD8 mismatch")
                    }

                case .vector(.lanes4):
                    let r4 = SIMD8<Double>(
                        lowHalf: op.evaluate(va8.lowHalf, vb8.lowHalf),
                        highHalf: op.evaluate(va8.highHalf, vb8.highHalf)
                    )
                    for lane in 0..<8 {
                        #expect(r4[lane].bitPattern == r8[lane].bitPattern, "\(op) SIMD4/SIMD8 mismatch")
                    }

                case .vector(.lanes8):
                    if !expected.isEmpty {
                        for lane in 0..<8 {
                            let idx = (base + lane) % count
                            #expect(
                                expected[idx].matches(r8[lane]),
                                "\(op) SIMD8(\(va8[lane]), \(vb8[lane])) -> \(r8[lane])")
                        }
                    }
                }
            }
        }
        return coveredWidths
    }

    @discardableResult
    func verifyTernaryAllWidths(
        _ op: SIMDTernaryOperation,
        triplets: [TernaryInput],
        oracle: (Double, Double, Double) -> Double,
        checkIdempotenceAndBounds: Bool
    ) -> Set<SIMDEvaluationWidth> {
        guard !triplets.isEmpty else { return [] }
        var coveredWidths: Set<SIMDEvaluationWidth> = []
        let count = triplets.count
        for base in stride(from: 0, to: count, by: 8) {
            let vx8 = SIMD8((0..<8).map { triplets[(base + $0) % count].x })
            let vl8 = SIMD8((0..<8).map { triplets[(base + $0) % count].lower })
            let vu8 = SIMD8((0..<8).map { triplets[(base + $0) % count].upper })
            let out8 = op.evaluate(vx8, vl8, vu8)
            for width in SIMDEvaluationWidth.allCases {
                coveredWidths.insert(width)
                switch width {
                case .scalar:
                    for lane in 0..<8 {
                        let r1 = op.evaluate(vx8[lane], vl8[lane], vu8[lane])
                        #expect(
                            Self.bitIdenticalOrBothNaN(r1, out8[lane]),
                            "\(op) Double/SIMD8 mismatch at (\(vx8[lane]), \(vl8[lane]), \(vu8[lane]))")
                    }

                case .vector(.lanes2):
                    let r2 = SIMD8<Double>(
                        lowHalf: SIMD4(
                            lowHalf: op.evaluate(vx8.lowHalf.lowHalf, vl8.lowHalf.lowHalf, vu8.lowHalf.lowHalf),
                            highHalf: op.evaluate(vx8.lowHalf.highHalf, vl8.lowHalf.highHalf, vu8.lowHalf.highHalf)),
                        highHalf: SIMD4(
                            lowHalf: op.evaluate(vx8.highHalf.lowHalf, vl8.highHalf.lowHalf, vu8.highHalf.lowHalf),
                            highHalf: op.evaluate(vx8.highHalf.highHalf, vl8.highHalf.highHalf, vu8.highHalf.highHalf))
                    )
                    for lane in 0..<8 {
                        #expect(
                            Self.bitIdenticalOrBothNaN(r2[lane], out8[lane]),
                            "\(op) SIMD2/SIMD8 mismatch at (\(vx8[lane]), \(vl8[lane]), \(vu8[lane]))")
                    }

                case .vector(.lanes4):
                    let r4 = SIMD8<Double>(
                        lowHalf: op.evaluate(vx8.lowHalf, vl8.lowHalf, vu8.lowHalf),
                        highHalf: op.evaluate(vx8.highHalf, vl8.highHalf, vu8.highHalf)
                    )
                    for lane in 0..<8 {
                        #expect(
                            Self.bitIdenticalOrBothNaN(r4[lane], out8[lane]),
                            "\(op) SIMD4/SIMD8 mismatch at (\(vx8[lane]), \(vl8[lane]), \(vu8[lane]))")
                    }

                case .vector(.lanes8):
                    let idem8 = checkIdempotenceAndBounds ? op.evaluate(out8, vl8, vu8) : out8
                    for lane in 0..<8 {
                        let ref = oracle(vx8[lane], vl8[lane], vu8[lane])
                        #expect(ExpectedIEEE754Result.fromOracle(ref, maxULP: 0).matches(out8[lane]))
                        if checkIdempotenceAndBounds {
                            #expect(idem8[lane] == out8[lane], "\(op) idempotence failed")
                            if vl8[lane] <= vu8[lane] {
                                #expect(out8[lane] >= vl8[lane] && out8[lane] <= vu8[lane], "\(op) bounds failed")
                            }
                        }
                    }
                }
            }
        }
        return coveredWidths
    }

    @discardableResult
    func verifyDualAllWidths(
        _ op: SIMDDualUnaryOperation,
        inputs: [Double],
        checkPythagorean: Bool,
        checkParity: Bool
    ) -> Set<SIMDEvaluationWidth> {
        guard !inputs.isEmpty else { return [] }
        let (sinOp, cosOp): (SIMDUnaryOperation, SIMDUnaryOperation) =
            switch op {
            case .sincos: (.sin, .cos)
            case .sincospi: (.sinpi, .cospi)
            }
        var coveredWidths: Set<SIMDEvaluationWidth> = []
        let count = inputs.count
        for base in stride(from: 0, to: count, by: 8) {
            let v8 = SIMD8((0..<8).map { inputs[(base + $0) % count] })
            let (first8, second8) = op.evaluate(v8)
            for width in SIMDEvaluationWidth.allCases {
                coveredWidths.insert(width)
                switch width {
                case .scalar:
                    for lane in 0..<8 {
                        let r1 = op.evaluate(v8[lane])
                        #expect(Self.bitIdenticalOrBothNaN(r1.first, first8[lane]), "\(op).first Double/SIMD8 mismatch")
                        #expect(
                            Self.bitIdenticalOrBothNaN(r1.second, second8[lane]), "\(op).second Double/SIMD8 mismatch")
                    }

                case .vector(.lanes2):
                    let (f2, s2) = Self.assembleDual2(op, v8: v8)
                    for lane in 0..<8 {
                        #expect(Self.bitIdenticalOrBothNaN(f2[lane], first8[lane]), "\(op).first SIMD2/SIMD8 mismatch")
                        #expect(
                            Self.bitIdenticalOrBothNaN(s2[lane], second8[lane]), "\(op).second SIMD2/SIMD8 mismatch")
                    }

                case .vector(.lanes4):
                    let lo = op.evaluate(v8.lowHalf)
                    let hi = op.evaluate(v8.highHalf)
                    let f4 = SIMD8<Double>(lowHalf: lo.first, highHalf: hi.first)
                    let s4 = SIMD8<Double>(lowHalf: lo.second, highHalf: hi.second)
                    for lane in 0..<8 {
                        #expect(Self.bitIdenticalOrBothNaN(f4[lane], first8[lane]), "\(op).first SIMD4/SIMD8 mismatch")
                        #expect(
                            Self.bitIdenticalOrBothNaN(s4[lane], second8[lane]), "\(op).second SIMD4/SIMD8 mismatch")
                    }

                case .vector(.lanes8):
                    let (negFirst8, negSecond8) = checkParity ? op.evaluate(-v8) : (first8, second8)
                    let sin8 = sinOp.evaluate(v8)
                    let cos8 = cosOp.evaluate(v8)
                    for lane in 0..<8 {
                        #expect(
                            ExpectedIEEE754Result.fromOracle(sin8[lane], maxULP: 2).matches(first8[lane]),
                            "\(op).first != \(sinOp) at \(v8[lane])")
                        #expect(
                            ExpectedIEEE754Result.fromOracle(cos8[lane], maxULP: 2).matches(second8[lane]),
                            "\(op).second != \(cosOp) at \(v8[lane])")
                        if checkPythagorean {
                            let norm2 = first8[lane] * first8[lane] + second8[lane] * second8[lane]
                            #expect(ieee754ULPDistance(norm2, 1.0) <= 4, "\(op) norm2=\(norm2) at x=\(v8[lane])")
                        }
                        if checkParity {
                            #expect(negFirst8[lane] == -first8[lane], "\(op) first odd parity failed at x=\(v8[lane])")
                            #expect(
                                negSecond8[lane] == second8[lane], "\(op) second even parity failed at x=\(v8[lane])")
                        }
                    }
                }
            }
        }
        return coveredWidths
    }

    private static func assembleDual2(
        _ op: SIMDDualUnaryOperation,
        v8: SIMD8<Double>
    ) -> (first: SIMD8<Double>, second: SIMD8<Double>) {
        let ll = op.evaluate(v8.lowHalf.lowHalf)
        let lh = op.evaluate(v8.lowHalf.highHalf)
        let hl = op.evaluate(v8.highHalf.lowHalf)
        let hh = op.evaluate(v8.highHalf.highHalf)
        return (
            SIMD8(
                lowHalf: SIMD4(lowHalf: ll.first, highHalf: lh.first),
                highHalf: SIMD4(lowHalf: hl.first, highHalf: hh.first)),
            SIMD8(
                lowHalf: SIMD4(lowHalf: ll.second, highHalf: lh.second),
                highHalf: SIMD4(lowHalf: hl.second, highHalf: hh.second))
        )
    }

    private static func bitIdenticalOrBothNaN(_ lhs: Double, _ rhs: Double) -> Bool {
        (lhs.isNaN && rhs.isNaN) || lhs.bitPattern == rhs.bitPattern
    }
}
