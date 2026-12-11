import SwiftSIMDMathTestSupport
import Testing

@Suite("SIMDMath Global Mathematical & Algebraic Invariants")
struct SIMDMathInvariantTests {
    // MARK: - Unary Monotonicity & Exact Odd/Even Parity

    @Test(
        "Unary monotonicity across regime boundaries and exact odd/even parity",
        arguments: SIMDUnaryOperation.allCases
    )
    func verifyUnaryInvariants(op: SIMDUnaryOperation) {
        guard let inv = op.invariantSpec else { return }
        let samples = inv.sampleInputs()
        #expect(inv.monotonicity != nil || inv.parity != nil, "\(op) invariantSpec must enforce at least one invariant")
        #expect(!samples.isEmpty, "\(op) sampleInputs() must not be empty")

        if let mono = inv.monotonicity {
            #expect(!inv.monotonicityAnchors.isEmpty, "\(op) monotonic op must declare monotonicityAnchors")
            for anchor in inv.monotonicityAnchors {
                let window = denseULPNeighborhood(around: anchor, eligible: inv.domainEligible).sorted()
                verifyUnaryMonotonic(op, sortedInputs: window, direction: mono)
            }
            verifyUnaryMonotonic(op, sortedInputs: samples.filter { $0.isFinite }.sorted(), direction: mono)
        }

        if let parity = inv.parity {
            verifyUnaryParity(op, inputs: samples, parity: parity)
        }
    }

    // MARK: - Binary Commutativity & Exact Algebraic Identities

    @Test("Binary commutativity and exact algebraic identities", arguments: SIMDBinaryOperation.allCases)
    func verifyBinaryInvariants(op: SIMDBinaryOperation) {
        guard let inv = op.invariantSpec else { return }
        let algebraic = inv.algebraicChecks()
        #expect(inv.isCommutative || !algebraic.isEmpty, "\(op) invariantSpec must enforce commutativity or identities")

        if inv.isCommutative {
            let pairs = inv.commutativityPairs()
            #expect(!pairs.isEmpty, "\(op) commutativityPairs() must not be empty")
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

        if !algebraic.isEmpty {
            verifyBinaryIdentitiesAllWidths(op, checks: algebraic)
        }
    }

    // MARK: - Ternary Bounds & Idempotence Invariants

    @Test("Ternary clamp bounds and idempotence invariants", arguments: SIMDTernaryOperation.allCases)
    func verifyTernaryInvariants(op: SIMDTernaryOperation) {
        guard let inv = op.invariantSpec else { return }
        let triplets = inv.sampleTriplets()
        #expect(!triplets.isEmpty, "\(op) sampleTriplets() must not be empty")

        let count = triplets.count
        for base in stride(from: 0, to: count, by: 4) {
            let vx = SIMD4((0..<4).map { triplets[(base + $0) % count].x })
            let vl = SIMD4((0..<4).map { triplets[(base + $0) % count].lower })
            let vu = SIMD4((0..<4).map { triplets[(base + $0) % count].upper })
            let out = op.evaluate(vx, vl, vu)
            let idem = op.evaluate(out, vl, vu)
            for lane in 0..<4 {
                #expect(idem[lane] == out[lane], "\(op) idempotence failed")
                if vl[lane] <= vu[lane] {
                    #expect(out[lane] >= vl[lane] && out[lane] <= vu[lane], "\(op) bounds failed")
                }
            }
        }
    }

    // MARK: - Dual-Unary Pythagorean Identity, Parity & Unary Consistency

    @Test(
        "Dual-unary Pythagorean identity, parity, and unary sin/cos consistency",
        arguments: SIMDDualUnaryOperation.allCases
    )
    func verifyDualUnaryInvariants(op: SIMDDualUnaryOperation) {
        let inv = op.invariantSpec
        #expect(!inv.criticalAnchors.isEmpty, "\(op) criticalAnchors must not be empty")
        var inputs = inv.sampleInputs()
        #expect(!inputs.isEmpty, "\(op) sampleInputs() must not be empty")
        for anchor in inv.criticalAnchors {
            inputs.append(contentsOf: denseULPNeighborhood(around: anchor) { $0.isFinite })
        }
        let (sinOp, cosOp): (SIMDUnaryOperation, SIMDUnaryOperation) =
            switch op {
            case .sincos: (.sin, .cos)
            case .sincospi: (.sinpi, .cospi)
            }

        let count = inputs.count
        for base in stride(from: 0, to: count, by: 4) {
            let v = SIMD4((0..<4).map { inputs[(base + $0) % count] })
            let (first, second) = op.evaluate(v)
            let (negFirst, negSecond) = op.evaluate(-v)
            let sinOut = sinOp.evaluate(v)
            let cosOut = cosOp.evaluate(v)
            for lane in 0..<4 {
                let norm2 = first[lane] * first[lane] + second[lane] * second[lane]
                #expect(ieee754ULPDistance(norm2, 1.0) <= 4, "\(op) norm2=\(norm2) at x=\(v[lane])")
                #expect(negFirst[lane] == -first[lane], "\(op) first odd parity failed at x=\(v[lane])")
                #expect(negSecond[lane] == second[lane], "\(op) second even parity failed at x=\(v[lane])")
                #expect(
                    ExpectedIEEE754Result.fromOracle(sinOut[lane], maxULP: 2).matches(first[lane]),
                    "\(op).first != \(sinOp) at x=\(v[lane])")
                #expect(
                    ExpectedIEEE754Result.fromOracle(cosOut[lane], maxULP: 2).matches(second[lane]),
                    "\(op).second != \(cosOp) at x=\(v[lane])")
            }
        }
    }

    // MARK: - Compile-Time Exhaustive Category Coverage Gate (Zero default: Branches)

    @Test(
        "Every operation category has exhaustive compile-time invariant classification",
        arguments: SIMDOperationCategory.allCases
    )
    func verifyCategoryInvariantCoverage(category: SIMDOperationCategory) {
        switch category {
        case .unary:
            for op in SIMDUnaryOperation.allCases {
                guard let inv = op.invariantSpec else { continue }
                #expect(inv.monotonicity != nil || inv.parity != nil, "\(op) empty unary invariantSpec")
                #expect(!inv.sampleInputs().isEmpty, "\(op) empty sampleInputs")
            }

        case .binary:
            for op in SIMDBinaryOperation.allCases {
                guard let inv = op.invariantSpec else { continue }
                #expect(inv.isCommutative || !inv.algebraicChecks().isEmpty, "\(op) empty binary invariantSpec")
            }

        case .ternary:
            for op in SIMDTernaryOperation.allCases {
                guard let inv = op.invariantSpec else { continue }
                #expect(!inv.sampleTriplets().isEmpty, "\(op) empty sampleTriplets")
            }

        case .dualUnary:
            for op in SIMDDualUnaryOperation.allCases {
                #expect(!op.invariantSpec.sampleInputs().isEmpty, "\(op) empty dual-unary sampleInputs")
            }
        }
    }
}

// MARK: - Monotonicity & Parity Verification Helpers

extension SIMDMathInvariantTests {
    private func verifyBinaryIdentitiesAllWidths(
        _ op: SIMDBinaryOperation,
        checks: [(BinaryInput, ExpectedIEEE754Result)]
    ) {
        let count = checks.count
        for width in SIMDEvaluationWidth.allCases {
            switch width {
            case .scalar:
                for (pair, expected) in checks {
                    let out = op.evaluate(pair.a, pair.b)
                    #expect(expected.matches(out), "\(op) Double identity failed for (\(pair.a), \(pair.b)) -> \(out)")
                }

            case .vector(.lanes2):
                for base in stride(from: 0, to: count, by: 2) {
                    let va = SIMD2(checks[base].0.a, checks[(base + 1) % count].0.a)
                    let vb = SIMD2(checks[base].0.b, checks[(base + 1) % count].0.b)
                    let out = op.evaluate(va, vb)
                    for lane in 0..<2 {
                        let idx = (base + lane) % count
                        #expect(
                            checks[idx].1.matches(out[lane]),
                            "\(op) SIMD2 identity failed for (\(va[lane]), \(vb[lane])) -> \(out[lane])")
                    }
                }

            case .vector(.lanes4):
                for base in stride(from: 0, to: count, by: 4) {
                    let va = SIMD4((0..<4).map { checks[(base + $0) % count].0.a })
                    let vb = SIMD4((0..<4).map { checks[(base + $0) % count].0.b })
                    let out = op.evaluate(va, vb)
                    for lane in 0..<4 {
                        let idx = (base + lane) % count
                        #expect(
                            checks[idx].1.matches(out[lane]),
                            "\(op) SIMD4 identity failed for (\(va[lane]), \(vb[lane])) -> \(out[lane])")
                    }
                }

            case .vector(.lanes8):
                for base in stride(from: 0, to: count, by: 8) {
                    let va = SIMD8((0..<8).map { checks[(base + $0) % count].0.a })
                    let vb = SIMD8((0..<8).map { checks[(base + $0) % count].0.b })
                    let out = op.evaluate(va, vb)
                    for lane in 0..<8 {
                        let idx = (base + lane) % count
                        #expect(
                            checks[idx].1.matches(out[lane]),
                            "\(op) SIMD8 identity failed for (\(va[lane]), \(vb[lane])) -> \(out[lane])")
                    }
                }
            }
        }
    }

    private func verifyUnaryMonotonic(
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

    private func verifyUnaryParity(_ op: SIMDUnaryOperation, inputs: [Double], parity: ParityInvariant) {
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
}
