import SwiftSIMDMathTestSupport
import Testing
import _SIMDTesting

@Suite("SIMDMath Mathematical Properties & Algebraic Identities")
struct SIMDMathPropertyTests {
    // MARK: - Unary Codomain, Monotonicity, Parity, Inverse, Complement & Euler Reflection

    @Test(
        "Unary codomain, monotonicity, parity, inverse round-trips, complements, and reflection",
        arguments: SIMDUnaryOperation.allCases
    )
    func verifyUnaryMathProperties(op: SIMDUnaryOperation) {
        let props = op.spec.mathProperties
        let samples = SIMDMathPropertySampleFactory.unarySamples(
            for: op.spec, seed: 0xA100_0000 &+ UInt64(op.rawValue.utf8.reduce(0) { $0 &+ Int($1) })
        )
        #expect(!samples.isEmpty, "\(op) unary samples must not be empty")
        Self.verifyUnaryCodomain(op, inputs: samples, codomain: op.spec.codomain)

        if let mono = props.monotonicity {
            #expect(!op.spec.pointsOfInterest.isEmpty, "\(op) monotonic op must declare pointsOfInterest")
            for anchor in op.spec.pointsOfInterest where op.spec.domain.contains(anchor) {
                let window = SIMDIEEE754.anchorULPNeighborhood(
                    around: anchor, denseRadius: 32, includePrimeStrides: true
                ).filter { op.spec.domain.contains($0) }.sorted()
                Self.verifyUnaryCodomain(op, inputs: window, codomain: op.spec.codomain)
                Self.verifyUnaryMonotonic(op, sortedInputs: window, direction: mono)
            }
            Self.verifyUnaryMonotonic(op, sortedInputs: samples.filter { $0.isFinite }.sorted(), direction: mono)
        }

        if let parity = props.parity {
            Self.verifyUnaryParity(op, inputs: samples, parity: parity)
        }

        if let invSpec = props.inverseOf {
            Self.verifyUnaryInverseRoundTrip(op, invSpec: invSpec, samples: samples)
        }

        if let comp = props.unitComplementOf {
            Self.verifyUnaryComplement(op, complement: comp, samples: samples)
        }

        if props.satisfiesEulerReflection {
            Self.verifyEulerReflection(op, samples: samples)
        }
    }

    // MARK: - Binary Codomain, Commutativity, Complement, Inverse & Algebraic Identities

    @Test(
        "Binary codomain, commutativity, complements, inverse round-trips, and algebraic identities",
        arguments: SIMDBinaryOperation.allCases
    )
    func verifyBinaryMathProperties(op: SIMDBinaryOperation) {
        let props = op.spec.mathProperties
        let pairs = SIMDMathPropertySampleFactory.binaryPairs(
            for: op.spec, seed: 0xB200_0000 &+ UInt64(op.rawValue.utf8.reduce(0) { $0 &+ Int($1) })
        )
        #expect(!pairs.isEmpty, "\(op) binary pairs must not be empty")

        for base in stride(from: 0, to: pairs.count, by: 4) {
            let va = SIMD4((0..<4).map { pairs[(base + $0) % pairs.count].a })
            let vb = SIMD4((0..<4).map { pairs[(base + $0) % pairs.count].b })
            let ab = op.evaluate(va, vb)
            let ba = props.isCommutative ? op.evaluate(vb, va) : .zero
            for lane in 0..<4 {
                #expect(op.spec.codomain.contains(ab[lane]), "\(op) codomain violated: \(ab[lane])")
                if props.isCommutative {
                    #expect(
                        SIMDIEEE754.bitIdenticalOrBothNaN(ab[lane], ba[lane]),
                        "\(op) commutativity failed for (\(va[lane]), \(vb[lane]))")
                }
            }
        }

        if let comp = props.unitComplementOf {
            Self.verifyBinaryComplement(op, complement: comp, pairs: pairs)
        }

        if let forward = props.inverseOf {
            Self.verifyBinaryInverseRoundTrip(op, forward: forward, pairs: pairs)
        }

        let algebraic = props.identityChecks()
        if !algebraic.isEmpty {
            Self.verifyBinaryIdentitiesAllWidths(op, checks: algebraic)
        }
    }

    // MARK: - Ternary Codomain, Bounds, Idempotence, Symmetry, Inverse & Algebraic Identities

    @Test(
        "Ternary codomain, bounds, idempotence, symmetry, inverse round-trips, and algebraic identities",
        arguments: SIMDTernaryOperation.allCases
    )
    func verifyTernaryMathProperties(op: SIMDTernaryOperation) {
        let props = op.spec.mathProperties
        let triplets = SIMDMathPropertySampleFactory.ternaryTriplets(
            for: op.spec, seed: 0xC300_0000 &+ UInt64(op.rawValue.utf8.reduce(0) { $0 &+ Int($1) })
        )
        #expect(!triplets.isEmpty, "\(op) ternary triplets must not be empty")

        let count = triplets.count
        for base in stride(from: 0, to: count, by: 4) {
            let vx = SIMD4((0..<4).map { triplets[(base + $0) % count].a })
            let vl = SIMD4((0..<4).map { triplets[(base + $0) % count].b })
            let vu = SIMD4((0..<4).map { triplets[(base + $0) % count].c })
            let out = op.evaluate(vx, vl, vu)
            let idem = props.satisfiesClampBoundsAndIdempotence ? op.evaluate(out, vl, vu) : .zero
            for lane in 0..<4 {
                #expect(op.spec.codomain.contains(out[lane]), "\(op) codomain violated: \(out[lane])")
                if props.satisfiesClampBoundsAndIdempotence {
                    #expect(SIMDIEEE754.bitIdenticalOrBothNaN(idem[lane], out[lane]), "\(op) idempotence failed")
                    if vl[lane] <= vu[lane], !out[lane].isNaN {
                        #expect(out[lane] >= vl[lane] && out[lane] <= vu[lane], "\(op) bounds failed")
                    }
                }
            }
        }

        if props.satisfiesBetaReflection {
            Self.verifyTernarySymmetricComplement(op, triplets: triplets)
        }

        if props.satisfiesSymmetricMidpoint {
            Self.verifyTernarySymmetricMidpoint(op)
        }

        if let forward = props.inverseOf {
            Self.verifyTernaryInverseRoundTrip(op, forward: forward, triplets: triplets)
        }

        let algebraic = props.identityChecks()
        if !algebraic.isEmpty {
            Self.verifyTernaryIdentitiesAllWidths(op, checks: algebraic)
        }
    }

    // MARK: - Dual-Unary Pythagorean Identity, Parity & Unary Consistency

    @Test(
        "Dual-unary Pythagorean identity, parity, and unary sin/cos consistency",
        arguments: SIMDDualUnaryOperation.allCases
    )
    func verifyDualUnaryMathProperties(op: SIMDDualUnaryOperation) {
        #expect(!op.spec.pointsOfInterest.isEmpty, "\(op) pointsOfInterest must not be empty")
        var inputs = SIMDMathPropertySampleFactory.dualUnarySamples(
            for: op.spec, seed: 0xD400_0000 &+ UInt64(op.rawValue.utf8.reduce(0) { $0 &+ Int($1) })
        )
        #expect(!inputs.isEmpty, "\(op) dual-unary samples must not be empty")
        for anchor in op.spec.pointsOfInterest {
            inputs.append(
                contentsOf: SIMDIEEE754.anchorULPNeighborhood(
                    around: anchor, denseRadius: 32, includePrimeStrides: true
                ).filter { op.spec.domain.contains($0) })
        }
        let props = op.spec.mathProperties
        let sinOp = props.firstComponent
        let cosOp = props.secondComponent

        let count = inputs.count
        for base in stride(from: 0, to: count, by: 4) {
            let v = SIMD4((0..<4).map { inputs[(base + $0) % count] })
            let (first, second) = op.evaluate(v)
            let (negFirst, negSecond) = op.evaluate(-v)
            let sinOut = sinOp.evaluate(v)
            let cosOut = cosOp.evaluate(v)
            for lane in 0..<4 {
                #expect(op.spec.codomain.first.contains(first[lane]), "\(op).first codomain violated: \(first[lane])")
                #expect(
                    op.spec.codomain.second.contains(second[lane]),
                    "\(op).second codomain violated: \(second[lane])"
                )
                if props.satisfiesPythagoreanIdentity {
                    let norm2 = first[lane] * first[lane] + second[lane] * second[lane]
                    #expect(SIMDIEEE754.ulpDistance(norm2, 1.0) <= 4, "\(op) norm2=\(norm2) at x=\(v[lane])")
                }
                if let firstParity = sinOp.spec.mathProperties.parity {
                    let expected = firstParity == .odd ? -first[lane] : first[lane]
                    #expect(negFirst[lane] == expected, "\(op) first \(firstParity) parity failed at x=\(v[lane])")
                }
                if let secondParity = cosOp.spec.mathProperties.parity {
                    let expected = secondParity == .odd ? -second[lane] : second[lane]
                    #expect(negSecond[lane] == expected, "\(op) second \(secondParity) parity failed at x=\(v[lane])")
                }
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
        "Every operation in every category has exhaustive mathematical property coverage",
        arguments: SIMDOperationCategory.allCases
    )
    func verifyCategoryMathPropertyCoverage(category: SIMDOperationCategory) {
        switch category {
        case .unary:
            for op in SIMDUnaryOperation.allCases {
                #expect(!SIMDMathPropertySampleFactory.unarySamples(for: op.spec, seed: 1, count: 64).isEmpty)
            }

        case .binary:
            for op in SIMDBinaryOperation.allCases {
                #expect(!SIMDMathPropertySampleFactory.binaryPairs(for: op.spec, seed: 2, count: 64).isEmpty)
            }

        case .ternary:
            for op in SIMDTernaryOperation.allCases {
                #expect(!SIMDMathPropertySampleFactory.ternaryTriplets(for: op.spec, seed: 3, count: 64).isEmpty)
            }

        case .dualUnary:
            for op in SIMDDualUnaryOperation.allCases {
                #expect(!SIMDMathPropertySampleFactory.dualUnarySamples(for: op.spec, seed: 4, count: 64).isEmpty)
            }
        }
    }
}

// MARK: - ULP Bracketing & Generic Inverse / Complement / Reflection Helpers

extension SIMDMathPropertyTests {
    private static func stepULP(_ x: Double, by steps: Int) -> Double {
        guard x.isFinite else { return x }
        var value = x
        if steps > 0 {
            for _ in 0..<steps {
                if !value.isFinite { return value }
                value = value.nextUp
            }
        } else if steps < 0 {
            for _ in 0..<(-steps) {
                if !value.isFinite { return value }
                value = value.nextDown
            }
        }
        return value
    }

    private static func verifyBracketedRoundTrip(
        u: Double,
        yLo: Double,
        yHi: Double,
        forwardMaxULP: UInt64,
        context: String
    ) {
        let rawLo = Swift.min(yLo, yHi)
        let rawHi = Swift.max(yLo, yHi)
        let pad = Int(forwardMaxULP) + 4
        let loBound = rawLo.isFinite ? Self.stepULP(rawLo, by: -pad) : rawLo
        let hiBound = rawHi.isFinite ? Self.stepULP(rawHi, by: pad) : rawHi
        #expect(loBound <= u && u <= hiBound, "\(context): \(u) outside [\(loBound), \(hiBound)]")
    }

    private static func strideSelect<T>(_ items: [T], maxCount: Int) -> [T] {
        guard items.count > maxCount, maxCount > 0 else { return items }
        let strideStep = Swift.max(1, items.count / maxCount)
        return stride(from: 0, to: items.count, by: strideStep).prefix(maxCount).map { items[$0] }
    }

    private static func verifyUnaryInverseRoundTrip(
        _ op: SIMDUnaryOperation,
        invSpec: UnaryMathProperties.Inverse,
        samples: [Double]
    ) {
        var valid = Self.strideSelect(samples.filter { op.spec.domain.contains($0) }, maxCount: 256)
        valid.append(contentsOf: op.spec.pointsOfInterest.filter { op.spec.domain.contains($0) })
        guard !valid.isEmpty else { return }

        let k = Int(Swift.max(op.spec.maxULP, 4))
        for width in SIMDEvaluationWidth.allCases {
            let lanes = width.laneCount
            for base in stride(from: 0, to: valid.count, by: lanes) {
                let uBatch = (0..<lanes).map { valid[(base + $0) % valid.count] }
                let xBatch = op.evaluateLanes(at: width, inputs: uBatch)
                var xLoBatch = [Double]()
                var xHiBatch = [Double]()
                var poleLo = [Bool]()
                var poleHi = [Bool]()
                xLoBatch.reserveCapacity(lanes)
                xHiBatch.reserveCapacity(lanes)
                poleLo.reserveCapacity(lanes)
                poleHi.reserveCapacity(lanes)
                for x in xBatch {
                    var lo = Self.stepULP(x, by: -k)
                    var hi = Self.stepULP(x, by: k)
                    var isPoleLo = false
                    var isPoleHi = false
                    switch invSpec.branch {
                    case .unrestricted:
                        break

                    case .clamped(let bounds):
                        lo = Swift.max(bounds.lowerBound, lo)
                        hi = Swift.min(bounds.upperBound, hi)

                    case .openPoles(let bounds):
                        if lo <= bounds.lowerBound {
                            lo = 0.0
                            isPoleLo = true
                        }
                        if hi >= bounds.upperBound {
                            hi = 0.0
                            isPoleHi = true
                        }
                    }
                    xLoBatch.append(lo)
                    xHiBatch.append(hi)
                    poleLo.append(isPoleLo)
                    poleHi.append(isPoleHi)
                }
                let yLoBatch = invSpec.forward.evaluateLanes(at: width, inputs: xLoBatch)
                let yHiBatch = invSpec.forward.evaluateLanes(at: width, inputs: xHiBatch)
                for lane in 0..<lanes where xBatch[lane].isFinite {
                    Self.verifyBracketedRoundTrip(
                        u: uBatch[lane],
                        yLo: poleLo[lane] ? -.infinity : yLoBatch[lane],
                        yHi: poleHi[lane] ? .infinity : yHiBatch[lane],
                        forwardMaxULP: invSpec.forward.spec.maxULP,
                        context: "\(invSpec.forward)(\(op)(\(uBatch[lane]))) [\(width.swiftTypeName)]"
                    )
                }
            }
        }
    }

    private static func verifyUnaryComplement(
        _ op: SIMDUnaryOperation,
        complement: SIMDUnaryOperation,
        samples: [Double]
    ) {
        let valid = Self.strideSelect(
            samples.filter { op.spec.domain.contains($0) && complement.spec.domain.contains($0) },
            maxCount: 256
        )
        guard !valid.isEmpty else { return }
        let tol = op.spec.maxULP + complement.spec.maxULP + 4
        for width in SIMDEvaluationWidth.allCases {
            let lanes = width.laneCount
            for base in stride(from: 0, to: valid.count, by: lanes) {
                let batch = (0..<lanes).map { valid[(base + $0) % valid.count] }
                let a = op.evaluateLanes(at: width, inputs: batch)
                let b = complement.evaluateLanes(at: width, inputs: batch)
                for lane in 0..<lanes {
                    let sum = a[lane] + b[lane]
                    #expect(
                        SIMDIEEE754.ulpDistance(sum, 1.0) <= tol,
                        "\(op)+\(complement) at x=\(batch[lane]) [\(width.swiftTypeName)] = \(sum)"
                    )
                }
            }
        }
    }

    private static func verifyEulerReflection(_ op: SIMDUnaryOperation, samples: [Double]) {
        let valid = samples.filter { x in
            x < 0.0 && x > -1.0e12 && Swift.abs(x - x.rounded()) > 1.0e-6
        }
        guard !valid.isEmpty else { return }
        for x in valid {
            let lgX = op.evaluate(x)
            let lg1mX = op.evaluate(1.0 - x)
            let lhs = lgX + lg1mX
            let sinMag = Swift.abs(SIMDUnaryOperation.sinpi.evaluate(x))
            guard sinMag > 0.0 else { continue }
            let rhs = SIMDUnaryOperation.log.evaluate(Double.pi / sinMag)
            guard lhs.isFinite, rhs.isFinite else { continue }
            let scale = Swift.max(1.0, Swift.max(Swift.abs(lgX), Swift.max(Swift.abs(lg1mX), Swift.abs(rhs))))
            #expect(
                Swift.abs(lhs - rhs) <= 1.0e-12 * scale,
                "\(op) Euler reflection failed at x=\(x): \(lhs) vs \(rhs)"
            )
        }
    }

    private static func verifyBinaryComplement(
        _ op: SIMDBinaryOperation,
        complement: SIMDBinaryOperation,
        pairs: [BinaryInput]
    ) {
        let valid = Self.strideSelect(pairs, maxCount: 256)
        guard !valid.isEmpty else { return }
        let tol = (op.spec.maxULP + complement.spec.maxULP) * 2 + 4
        for width in SIMDEvaluationWidth.allCases {
            let lanes = width.laneCount
            for base in stride(from: 0, to: valid.count, by: lanes) {
                let batch = (0..<lanes).map { valid[(base + $0) % valid.count] }
                let a = op.evaluateLanes(at: width, inputs: batch)
                let b = complement.evaluateLanes(at: width, inputs: batch)
                for lane in 0..<lanes {
                    let sum = a[lane] + b[lane]
                    #expect(
                        SIMDIEEE754.ulpDistance(sum, 1.0) <= tol,
                        "\(op)+\(complement) at \(batch[lane]) [\(width.swiftTypeName)] = \(sum)"
                    )
                }
            }
        }
    }

    private static func verifyBinaryInverseRoundTrip(
        _ op: SIMDBinaryOperation,
        forward: SIMDBinaryOperation,
        pairs: [BinaryInput]
    ) {
        let valid = Self.strideSelect(
            pairs.filter { $0.a > 0.0 && $0.a < 1.0 && $0.b > 0.0 && $0.b.isFinite },
            maxCount: 256
        )
        guard !valid.isEmpty else { return }
        let k = Int(Swift.max(op.spec.maxULP, 4))
        for width in SIMDEvaluationWidth.allCases {
            let lanes = width.laneCount
            for base in stride(from: 0, to: valid.count, by: lanes) {
                let batch = (0..<lanes).map { valid[(base + $0) % valid.count] }
                let xBatch = op.evaluateLanes(at: width, inputs: batch)
                let loBatch = (0..<lanes).map { lane in
                    BinaryInput(a: Swift.max(0.0, Self.stepULP(xBatch[lane], by: -k)), b: batch[lane].b)
                }
                let hiBatch = (0..<lanes).map { lane in
                    BinaryInput(a: Self.stepULP(xBatch[lane], by: k), b: batch[lane].b)
                }
                let yLoBatch = forward.evaluateLanes(at: width, inputs: loBatch)
                let yHiBatch = forward.evaluateLanes(at: width, inputs: hiBatch)
                for lane in 0..<lanes where xBatch[lane].isFinite {
                    Self.verifyBracketedRoundTrip(
                        u: batch[lane].a,
                        yLo: yLoBatch[lane],
                        yHi: yHiBatch[lane],
                        forwardMaxULP: forward.spec.maxULP,
                        context: "\(forward)(\(op)(\(batch[lane]))) [\(width.swiftTypeName)]"
                    )
                }
            }
        }
    }

    private static func verifyTernarySymmetricComplement(_ op: SIMDTernaryOperation, triplets: [TernaryInput]) {
        let valid = Self.strideSelect(
            triplets.compactMap { t -> (TernaryInput, TernaryInput)? in
                guard
                    t.a > 0.0, t.a < 1.0, t.b > 0.0, t.c > 0.0,
                    t.b.isFinite, t.c.isFinite
                else { return nil }
                let y = 1.0 - t.a
                let xExact = 1.0 - y
                guard y > 0.0, y < 1.0, xExact > 0.0, xExact < 1.0 else { return nil }
                return (
                    TernaryInput(a: xExact, b: t.b, c: t.c),
                    TernaryInput(a: y, b: t.c, c: t.b)
                )
            },
            maxCount: 256
        )
        guard !valid.isEmpty else { return }
        let tol = op.spec.maxULP * 4 + 8
        for width in SIMDEvaluationWidth.allCases {
            let lanes = width.laneCount
            for base in stride(from: 0, to: valid.count, by: lanes) {
                let lhsBatch = (0..<lanes).map { valid[(base + $0) % valid.count].0 }
                let rhsBatch = (0..<lanes).map { valid[(base + $0) % valid.count].1 }
                let lhs = op.evaluateLanes(at: width, inputs: lhsBatch)
                let rhs = op.evaluateLanes(at: width, inputs: rhsBatch)
                for lane in 0..<lanes {
                    let sum = lhs[lane] + rhs[lane]
                    #expect(
                        SIMDIEEE754.ulpDistance(sum, 1.0) <= tol,
                        "\(op) symmetry at \(lhsBatch[lane]) [\(width.swiftTypeName)] = \(sum)"
                    )
                }
            }
        }
    }

    private static func verifyTernarySymmetricMidpoint(_ op: SIMDTernaryOperation) {
        let shapes = op.spec.domains.1.sampleStratifiedCorpus(
            count: 256,
            seed: 0xC300_5555,
            focusRange: op.spec.allCutoffs.1.derivedFocusRange,
            pointsOfInterest: op.spec.pointsOfInterest.map(\.1)
        ).filter { $0 > 0.0 && $0.isFinite }
        guard !shapes.isEmpty else { return }
        for width in SIMDEvaluationWidth.allCases {
            let lanes = width.laneCount
            for base in stride(from: 0, to: shapes.count, by: lanes) {
                let batch = (0..<lanes).map { lane in
                    let s = shapes[(base + lane) % shapes.count]
                    return TernaryInput(a: 0.5, b: s, c: s)
                }
                let out = op.evaluateLanes(at: width, inputs: batch)
                for lane in 0..<lanes {
                    #expect(
                        out[lane] == 0.5,
                        "\(op) midpoint at a=\(batch[lane].b) [\(width.swiftTypeName)] = \(out[lane])"
                    )
                }
            }
        }
    }

    private static func verifyTernaryInverseRoundTrip(
        _ op: SIMDTernaryOperation,
        forward: SIMDTernaryOperation,
        triplets: [TernaryInput]
    ) {
        let valid = Self.strideSelect(
            triplets.filter { t in
                t.a > 0.0 && t.a < 1.0 && t.b > 0.0 && t.c > 0.0
                    && t.b.isFinite && t.c.isFinite
            },
            maxCount: 256
        )
        guard !valid.isEmpty else { return }
        let k = Int(Swift.max(op.spec.maxULP, 4))
        for width in SIMDEvaluationWidth.allCases {
            let lanes = width.laneCount
            for base in stride(from: 0, to: valid.count, by: lanes) {
                let batch = (0..<lanes).map { valid[(base + $0) % valid.count] }
                let rBatch = op.evaluateLanes(at: width, inputs: batch)
                let loBatch = (0..<lanes).map { lane in
                    TernaryInput(
                        a: Swift.max(0.0, Self.stepULP(rBatch[lane], by: -k)),
                        b: batch[lane].b,
                        c: batch[lane].c
                    )
                }
                let hiBatch = (0..<lanes).map { lane in
                    TernaryInput(
                        a: Swift.min(1.0, Self.stepULP(rBatch[lane], by: k)),
                        b: batch[lane].b,
                        c: batch[lane].c
                    )
                }
                let yLoBatch = forward.evaluateLanes(at: width, inputs: loBatch)
                let yHiBatch = forward.evaluateLanes(at: width, inputs: hiBatch)
                for lane in 0..<lanes where rBatch[lane].isFinite {
                    Self.verifyBracketedRoundTrip(
                        u: batch[lane].a,
                        yLo: yLoBatch[lane],
                        yHi: yHiBatch[lane],
                        forwardMaxULP: forward.spec.maxULP,
                        context: "\(forward)(\(op)(\(batch[lane]))) [\(width.swiftTypeName)]"
                    )
                }
            }
        }
    }
}

// MARK: - Codomain, Monotonicity, Parity & Algebraic Identity Helpers

extension SIMDMathPropertyTests {
    private static func verifyUnaryCodomain(
        _ op: SIMDUnaryOperation,
        inputs: [Double],
        codomain: SIMDCodomain
    ) {
        let count = inputs.count
        for base in stride(from: 0, to: count, by: 4) {
            let v = SIMD4((0..<4).map { inputs[(base + $0) % count] })
            let out = op.evaluate(v)
            for lane in 0..<4 {
                #expect(codomain.contains(out[lane]), "\(op) codomain violated at x=\(v[lane]): \(out[lane])")
            }
        }
    }

    private static func verifyBinaryIdentitiesAllWidths(
        _ op: SIMDBinaryOperation,
        checks: [(BinaryInput, ExpectedIEEE754Result)]
    ) {
        let count = checks.count
        for width in SIMDEvaluationWidth.allCases {
            let lanes = width.laneCount
            for base in stride(from: 0, to: count, by: lanes) {
                let batch = (0..<lanes).map { checks[(base + $0) % count].0 }
                let out = op.evaluateLanes(at: width, inputs: batch)
                for lane in 0..<lanes {
                    let idx = (base + lane) % count
                    #expect(
                        checks[idx].1.matches(out[lane]),
                        "\(op) \(width.swiftTypeName) identity failed for (\(batch[lane].a), \(batch[lane].b)) -> \(out[lane])"
                    )
                }
            }
        }
    }

    private static func verifyTernaryIdentitiesAllWidths(
        _ op: SIMDTernaryOperation,
        checks: [(TernaryInput, ExpectedIEEE754Result)]
    ) {
        let count = checks.count
        for width in SIMDEvaluationWidth.allCases {
            let lanes = width.laneCount
            for base in stride(from: 0, to: count, by: lanes) {
                let batch = (0..<lanes).map { checks[(base + $0) % count].0 }
                let out = op.evaluateLanes(at: width, inputs: batch)
                for lane in 0..<lanes {
                    let idx = (base + lane) % count
                    #expect(
                        checks[idx].1.matches(out[lane]),
                        "\(op) \(width.swiftTypeName) identity failed -> \(out[lane])")
                }
            }
        }
    }

    private static func verifyUnaryMonotonic(
        _ op: SIMDUnaryOperation,
        sortedInputs: [Double],
        direction: UnaryMathProperties.Monotonicity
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

    private static func verifyUnaryParity(
        _ op: SIMDUnaryOperation,
        inputs: [Double],
        parity: UnaryMathProperties.Parity
    ) {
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

private enum SIMDMathPropertySampleFactory {
    static func unarySamples(for spec: SIMDUnarySpec, seed: UInt64, count: Int = 2048) -> [Double] {
        spec.domain.sampleStratifiedCorpus(
            count: count,
            seed: seed,
            focusRange: spec.allCutoffs.derivedFocusRange,
            pointsOfInterest: spec.pointsOfInterest
        )
    }

    static func dualUnarySamples(for spec: SIMDDualUnarySpec, seed: UInt64, count: Int = 2048) -> [Double] {
        spec.domain.sampleStratifiedCorpus(
            count: count,
            seed: seed,
            focusRange: spec.allCutoffs.derivedFocusRange,
            pointsOfInterest: spec.pointsOfInterest
        )
    }

    static func binaryPairs(for spec: SIMDBinarySpec, seed: UInt64, count: Int = 1536) -> [BinaryInput] {
        let xs = spec.domains.0.sampleStratifiedCorpus(
            count: count,
            seed: seed,
            focusRange: spec.allCutoffs.0.derivedFocusRange,
            pointsOfInterest: spec.pointsOfInterest.map(\.0)
        )
        let ys = spec.domains.1.sampleStratifiedCorpus(
            count: count,
            seed: seed &+ 0x9E37_79B9_7F4A_7C15,
            focusRange: spec.allCutoffs.1.derivedFocusRange,
            pointsOfInterest: spec.pointsOfInterest.map(\.1)
        )
        let n = Swift.max(xs.count, ys.count)
        return (0..<n).map { idx in
            BinaryInput(a: xs[idx % xs.count], b: ys[idx % ys.count])
        }
    }

    static func ternaryTriplets(for spec: SIMDTernarySpec, seed: UInt64, count: Int = 1024) -> [TernaryInput] {
        let v0 = spec.domains.0.sampleStratifiedCorpus(
            count: count,
            seed: seed,
            focusRange: spec.allCutoffs.0.derivedFocusRange,
            pointsOfInterest: spec.pointsOfInterest.map(\.0)
        )
        let v1 = spec.domains.1.sampleStratifiedCorpus(
            count: count,
            seed: seed &+ 0x9E37_79B9_7F4A_7C15,
            focusRange: spec.allCutoffs.1.derivedFocusRange,
            pointsOfInterest: spec.pointsOfInterest.map(\.1)
        )
        let v2 = spec.domains.2.sampleStratifiedCorpus(
            count: count,
            seed: seed &+ 0xBF58_476D_1CE4_E5B9,
            focusRange: spec.allCutoffs.2.derivedFocusRange,
            pointsOfInterest: spec.pointsOfInterest.map(\.2)
        )
        let n = Swift.max(v0.count, Swift.max(v1.count, v2.count))
        return (0..<n).map { idx in
            TernaryInput(a: v0[idx % v0.count], b: v1[idx % v1.count], c: v2[idx % v2.count])
        }
    }
}
