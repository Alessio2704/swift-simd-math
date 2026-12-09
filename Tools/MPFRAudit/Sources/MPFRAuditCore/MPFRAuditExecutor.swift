public import SwiftSIMDMathTestSupport

// MARK: - Parallel Multi-Width SIMD2 / SIMD4 / SIMD8 MPFR Audit Executor (Unary & Binary)

public enum MPFRAuditExecutor: Sendable {
    public static var totalCatalogOperationCount: Int {
        SIMDOperationCategory.totalOperationCount
    }

    public static func auditUnary(_ operation: SIMDUnaryOperation, samplesPerOp: Int) -> MPFRAuditOperationScorecard {
        let profile = operation.mpfrAuditProfile
        let samples = profile.sampleGenerator(samplesPerOp)
        guard !profile.goldenAnchors.isEmpty, samples.count >= samplesPerOp else {
            return Self.invalidProfileScorecard(operationName: operation.rawValue, contractMaxULP: profile.maxULP)
        }
        return Self.auditUnaryWithEvaluators(
            operationName: operation.rawValue,
            inputs: profile.goldenAnchors + samples,
            profile: profile,
            eval2: { operation.evaluate($0) },
            eval4: { operation.evaluate($0) },
            eval8: { operation.evaluate($0) }
        )
    }

    public static func auditUnaryAsync(
        _ operation: SIMDUnaryOperation,
        samplesPerOp: Int
    ) async -> MPFRAuditOperationScorecard {
        let profile = operation.mpfrAuditProfile
        let samples = profile.sampleGenerator(samplesPerOp)
        guard !profile.goldenAnchors.isEmpty, samples.count >= samplesPerOp else {
            return Self.invalidProfileScorecard(operationName: operation.rawValue, contractMaxULP: profile.maxULP)
        }
        let allInputs = profile.goldenAnchors + samples
        return await Self.runChunked(
            operationName: operation.rawValue, contractMaxULP: profile.maxULP, arity: 1, items: allInputs
        ) { slice in
            Self.auditUnarySlice(
                inputs: slice,
                profile: profile,
                eval2: { operation.evaluate($0) },
                eval4: { operation.evaluate($0) },
                eval8: { operation.evaluate($0) }
            )
        }
    }

    package static func auditUnaryWithEvaluators(
        operationName: String,
        inputs: [Double],
        profile: MPFRUnaryAuditProfile,
        eval2: (SIMD2<Double>) -> SIMD2<Double>,
        eval4: (SIMD4<Double>) -> SIMD4<Double>,
        eval8: (SIMD8<Double>) -> SIMD8<Double>
    ) -> MPFRAuditOperationScorecard {
        guard !inputs.isEmpty else {
            return Self.buildScorecard(
                operationName: operationName, contractMaxULP: profile.maxULP, chunks: [], arity: 1)
        }
        let chunk = Self.auditUnarySlice(
            inputs: inputs[...], profile: profile, eval2: eval2, eval4: eval4, eval8: eval8)
        return Self.buildScorecard(
            operationName: operationName, contractMaxULP: profile.maxULP, chunks: [chunk], arity: 1
        )
    }

    package static func auditUnarySlice(
        inputs: ArraySlice<Double>,
        profile: MPFRUnaryAuditProfile,
        eval2: (SIMD2<Double>) -> SIMD2<Double>,
        eval4: (SIMD4<Double>) -> SIMD4<Double>,
        eval8: (SIMD8<Double>) -> SIMD8<Double>
    ) -> MPFRAuditChunkResult {
        var maxULP: UInt64 = 0
        var exactCount = 0
        var crossWidthErrors = 0
        var specialErrors = 0
        var worstDesc = "-"
        var worstBits: [UInt64] = []
        var regimeTracker = MPFRRegimeWorstTracker(arity: 1)

        for base in stride(from: inputs.startIndex, to: inputs.endIndex, by: 8) {
            let v8 = Self.loadSIMD8(inputs, at: base)
            let out8 = eval8(v8)
            let lanes = Swift.min(8, inputs.endIndex - base)
            crossWidthErrors += Self.countUnaryCrossWidthErrors(
                v8: v8, out8: out8, lanes: lanes, eval2: eval2, eval4: eval4
            )
            for lane in 0..<lanes {
                let x = v8[lane]
                let actual = out8[lane]
                let expected = profile.referenceEvaluator(x)
                let check = matchesIEEE754SpecialOrFinite(actual: actual, expected: expected)
                if check.isSpecialMismatch {
                    specialErrors += 1
                    if worstBits.isEmpty {
                        worstDesc = "SPECIAL x=\(x) (\(formatHexBits(x.bitPattern))) got=\(actual) exp=\(expected)"
                        worstBits = [x.bitPattern]
                    }
                } else if let absThreshold = profile.nearZeroAbsThreshold,
                    let absTol = profile.nearZeroAbsTolerance,
                    x < 0.0, expected.isFinite, Swift.abs(expected) < absThreshold
                {
                    if Swift.abs(actual - expected) > absTol {
                        specialErrors += 1
                        worstDesc = "ABSERR x=\(x) absErr=\(Swift.abs(actual - expected))"
                        worstBits = [x.bitPattern]
                    } else if check.ulp == 0 {
                        exactCount += 1
                    }
                } else {
                    if check.ulp == 0 { exactCount += 1 }
                    if check.ulp >= regimeTracker.minThreshold {
                        let bits = x.bitPattern
                        regimeTracker.record(
                            ulp: check.ulp, regimeKey: MPFRRegimeWorstTracker.unaryRegimeKey(bits), b0: bits
                        )
                    }
                    if check.ulp > maxULP || worstBits.isEmpty {
                        maxULP = Swift.max(maxULP, check.ulp)
                        worstDesc = "x=\(x) (\(formatHexBits(x.bitPattern)))"
                        worstBits = [x.bitPattern]
                    }
                }
            }
        }
        return MPFRAuditChunkResult(
            evaluations: inputs.count,
            exactZeroULPCount: exactCount,
            crossWidthMismatchCount: crossWidthErrors,
            specialValueMismatchCount: specialErrors,
            observedMaxULP: maxULP,
            worstInputDescription: worstDesc,
            worstInputBitPatterns: worstBits,
            regimeTracker: regimeTracker
        )
    }
}
// MARK: - Intra-Op Chunked Parallelism

package struct MPFRAuditChunkResult: Sendable {
    let evaluations: Int
    let exactZeroULPCount: Int
    let crossWidthMismatchCount: Int
    let specialValueMismatchCount: Int
    let observedMaxULP: UInt64
    let worstInputDescription: String
    let worstInputBitPatterns: [UInt64]
    let regimeTracker: MPFRRegimeWorstTracker
}
// MARK: - Compile-Time Exhaustive Category-Level Dispatch & Cross-Width Helpers

extension MPFRAuditExecutor {
    /// Runs parallel MPFR certification across every operation in `category` (zero `default:` branches).
    public static func auditCategory(
        _ category: SIMDOperationCategory,
        samplesPerOp: Int
    ) async -> [MPFRAuditOperationScorecard] {
        let useIntraOpParallel = samplesPerOp > Self.parallelChunkSize
        switch category {
        case .unary:
            if useIntraOpParallel {
                var cards: [MPFRAuditOperationScorecard] = []
                cards.reserveCapacity(SIMDUnaryOperation.allCases.count)
                for op in SIMDUnaryOperation.allCases {
                    cards.append(await Self.auditUnaryAsync(op, samplesPerOp: samplesPerOp))
                }
                return cards
            }
            return await Self.auditParallel(SIMDUnaryOperation.allCases) { op in
                Self.auditUnary(op, samplesPerOp: samplesPerOp)
            }

        case .binary:
            if useIntraOpParallel {
                var cards: [MPFRAuditOperationScorecard] = []
                cards.reserveCapacity(SIMDBinaryOperation.allCases.count)
                for op in SIMDBinaryOperation.allCases {
                    cards.append(await Self.auditBinaryAsync(op, samplesPerOp: samplesPerOp))
                }
                return cards
            }
            return await Self.auditParallel(SIMDBinaryOperation.allCases) { op in
                Self.auditBinary(op, samplesPerOp: samplesPerOp)
            }

        case .ternary:
            if useIntraOpParallel {
                var cards: [MPFRAuditOperationScorecard] = []
                cards.reserveCapacity(SIMDTernaryOperation.allCases.count)
                for op in SIMDTernaryOperation.allCases {
                    cards.append(await Self.auditTernaryAsync(op, samplesPerOp: samplesPerOp))
                }
                return cards
            }
            return await Self.auditParallel(SIMDTernaryOperation.allCases) { op in
                Self.auditTernary(op, samplesPerOp: samplesPerOp)
            }

        case .dualUnary:
            if useIntraOpParallel {
                var cards: [MPFRAuditOperationScorecard] = []
                cards.reserveCapacity(SIMDDualUnaryOperation.allCases.count)
                for op in SIMDDualUnaryOperation.allCases {
                    cards.append(await Self.auditDualUnaryAsync(op, samplesPerOp: samplesPerOp))
                }
                return cards
            }
            return await Self.auditParallel(SIMDDualUnaryOperation.allCases) { op in
                Self.auditDualUnary(op, samplesPerOp: samplesPerOp)
            }
        }
    }

    private static func auditParallel<Op: Hashable & Sendable>(
        _ operations: [Op],
        worker: @escaping @Sendable (Op) -> MPFRAuditOperationScorecard
    ) async -> [MPFRAuditOperationScorecard] {
        let map = await withTaskGroup(of: (Op, MPFRAuditOperationScorecard).self) { group in
            for op in operations {
                group.addTask { (op, worker(op)) }
            }
            var collected: [Op: MPFRAuditOperationScorecard] = [:]
            for await (op, card) in group { collected[op] = card }
            return collected
        }
        return operations.compactMap { map[$0] }
    }

    package static func invalidProfileScorecard(operationName: String, contractMaxULP: UInt64)
        -> MPFRAuditOperationScorecard
    {
        MPFRAuditOperationScorecard(
            operationName: operationName,
            contractMaxULP: contractMaxULP,
            totalEvaluations: 0,
            observedMaxULP: 0,
            exactZeroULPCount: 0,
            crossWidthMismatchCount: 0,
            specialValueMismatchCount: 1,
            worstInputDescription: "INVALID_PROFILE empty goldenAnchors or insufficient samples",
            worstInputBitPatterns: [],
            topWorstInputBitPatterns: []
        )
    }

    private static func bitIdenticalOrBothNaN(_ lhs: Double, _ rhs: Double) -> Bool {
        if lhs.isNaN, rhs.isNaN { return true }
        return lhs.bitPattern == rhs.bitPattern
    }

    private static let parallelChunkSize = 131_072

    package static func runChunked<Element: Sendable>(
        operationName: String,
        contractMaxULP: UInt64,
        arity: Int,
        items: [Element],
        chunkSize: Int = Self.parallelChunkSize,
        evaluateChunk: @escaping @Sendable (ArraySlice<Element>) -> MPFRAuditChunkResult
    ) async -> MPFRAuditOperationScorecard {
        guard !items.isEmpty else {
            return buildScorecard(
                operationName: operationName, contractMaxULP: contractMaxULP, chunks: [], arity: arity)
        }
        let alignedSize = Swift.max(8, (chunkSize / 8) * 8)
        if items.count <= alignedSize {
            let chunk = evaluateChunk(items[...])
            return buildScorecard(
                operationName: operationName, contractMaxULP: contractMaxULP, chunks: [chunk], arity: arity
            )
        }
        var slices: [ArraySlice<Element>] = []
        slices.reserveCapacity((items.count + alignedSize - 1) / alignedSize)
        var offset = 0
        while offset < items.count {
            let end = Swift.min(offset + alignedSize, items.count)
            slices.append(items[offset..<end])
            offset = end
        }
        let indexed = await withTaskGroup(of: (Int, MPFRAuditChunkResult).self) { group in
            for (idx, slice) in slices.enumerated() {
                group.addTask { (idx, evaluateChunk(slice)) }
            }
            var ordered = [MPFRAuditChunkResult?](repeating: nil, count: slices.count)
            for await (idx, result) in group {
                ordered[idx] = result
            }
            return ordered.compactMap { $0 }
        }
        return buildScorecard(
            operationName: operationName, contractMaxULP: contractMaxULP, chunks: indexed, arity: arity
        )
    }

    private static func buildScorecard(
        operationName: String,
        contractMaxULP: UInt64,
        chunks: [MPFRAuditChunkResult],
        arity: Int
    ) -> MPFRAuditOperationScorecard {
        var totalEvaluations = 0
        var exactCount = 0
        var crossWidthErrors = 0
        var specialErrors = 0
        var maxULP: UInt64 = 0
        var worstDesc = "-"
        var worstBits: [UInt64] = []
        var hasSpecialWorst = false
        var mergedTracker = MPFRRegimeWorstTracker(arity: arity)

        for chunk in chunks {
            totalEvaluations += chunk.evaluations
            exactCount += chunk.exactZeroULPCount
            crossWidthErrors += chunk.crossWidthMismatchCount
            specialErrors += chunk.specialValueMismatchCount
            mergedTracker.merge(chunk.regimeTracker)

            let chunkHasSpecial = chunk.specialValueMismatchCount > 0 && !chunk.worstInputBitPatterns.isEmpty
            if chunkHasSpecial {
                if !hasSpecialWorst {
                    hasSpecialWorst = true
                    worstDesc = chunk.worstInputDescription
                    worstBits = chunk.worstInputBitPatterns
                }
            } else if !hasSpecialWorst, chunk.observedMaxULP > maxULP || worstBits.isEmpty {
                maxULP = Swift.max(maxULP, chunk.observedMaxULP)
                if !chunk.worstInputBitPatterns.isEmpty {
                    worstDesc = chunk.worstInputDescription
                    worstBits = chunk.worstInputBitPatterns
                }
            }
            maxULP = Swift.max(maxULP, chunk.observedMaxULP)
        }

        return MPFRAuditOperationScorecard(
            operationName: operationName,
            contractMaxULP: contractMaxULP,
            totalEvaluations: totalEvaluations,
            observedMaxULP: maxULP,
            exactZeroULPCount: exactCount,
            crossWidthMismatchCount: crossWidthErrors,
            specialValueMismatchCount: specialErrors,
            worstInputDescription: worstDesc,
            worstInputBitPatterns: worstBits,
            topWorstInputBitPatterns: mergedTracker.topBitPatterns(includingPrimary: worstBits)
        )
    }

    private static func countUnaryCrossWidthErrors(
        v8: SIMD8<Double>,
        out8: SIMD8<Double>,
        lanes: Int,
        eval2: (SIMD2<Double>) -> SIMD2<Double>,
        eval4: (SIMD4<Double>) -> SIMD4<Double>
    ) -> Int {
        var errors = 0
        for width in SIMDVectorWidth.allCases {
            let candidate: SIMD8<Double> =
                switch width {
                case .lanes2:
                    SIMD8<Double>(
                        lowHalf: SIMD4(lowHalf: eval2(v8.lowHalf.lowHalf), highHalf: eval2(v8.lowHalf.highHalf)),
                        highHalf: SIMD4(lowHalf: eval2(v8.highHalf.lowHalf), highHalf: eval2(v8.highHalf.highHalf))
                    )

                case .lanes4:
                    SIMD8<Double>(lowHalf: eval4(v8.lowHalf), highHalf: eval4(v8.highHalf))

                case .lanes8:
                    out8
                }
            for lane in 0..<lanes where !Self.bitIdenticalOrBothNaN(out8[lane], candidate[lane]) {
                errors += 1
            }
        }
        return errors
    }

    private static func countBinaryCrossWidthErrors(
        va8: SIMD8<Double>,
        vb8: SIMD8<Double>,
        out8: SIMD8<Double>,
        lanes: Int,
        eval2: (SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>,
        eval4: (SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>
    ) -> Int {
        var errors = 0
        for width in SIMDVectorWidth.allCases {
            let candidate: SIMD8<Double> =
                switch width {
                case .lanes2:
                    SIMD8<Double>(
                        lowHalf: SIMD4(
                            lowHalf: eval2(va8.lowHalf.lowHalf, vb8.lowHalf.lowHalf),
                            highHalf: eval2(va8.lowHalf.highHalf, vb8.lowHalf.highHalf)),
                        highHalf: SIMD4(
                            lowHalf: eval2(va8.highHalf.lowHalf, vb8.highHalf.lowHalf),
                            highHalf: eval2(va8.highHalf.highHalf, vb8.highHalf.highHalf))
                    )

                case .lanes4:
                    SIMD8<Double>(
                        lowHalf: eval4(va8.lowHalf, vb8.lowHalf),
                        highHalf: eval4(va8.highHalf, vb8.highHalf)
                    )

                case .lanes8:
                    out8
                }
            for lane in 0..<lanes where !Self.bitIdenticalOrBothNaN(out8[lane], candidate[lane]) {
                errors += 1
            }
        }
        return errors
    }

    private static func countTernaryCrossWidthErrors(
        vx8: SIMD8<Double>,
        vl8: SIMD8<Double>,
        vu8: SIMD8<Double>,
        out8: SIMD8<Double>,
        lanes: Int,
        eval2: (SIMD2<Double>, SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>,
        eval4: (SIMD4<Double>, SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>
    ) -> Int {
        var errors = 0
        for width in SIMDVectorWidth.allCases {
            let candidate: SIMD8<Double> =
                switch width {
                case .lanes2:
                    SIMD8<Double>(
                        lowHalf: SIMD4(
                            lowHalf: eval2(vx8.lowHalf.lowHalf, vl8.lowHalf.lowHalf, vu8.lowHalf.lowHalf),
                            highHalf: eval2(vx8.lowHalf.highHalf, vl8.lowHalf.highHalf, vu8.lowHalf.highHalf)),
                        highHalf: SIMD4(
                            lowHalf: eval2(vx8.highHalf.lowHalf, vl8.highHalf.lowHalf, vu8.highHalf.lowHalf),
                            highHalf: eval2(vx8.highHalf.highHalf, vl8.highHalf.highHalf, vu8.highHalf.highHalf))
                    )

                case .lanes4:
                    SIMD8<Double>(
                        lowHalf: eval4(vx8.lowHalf, vl8.lowHalf, vu8.lowHalf),
                        highHalf: eval4(vx8.highHalf, vl8.highHalf, vu8.highHalf)
                    )

                case .lanes8:
                    out8
                }
            for lane in 0..<lanes where !Self.bitIdenticalOrBothNaN(out8[lane], candidate[lane]) {
                errors += 1
            }
        }
        return errors
    }

    private static func countDualCrossWidthErrors(
        v8: SIMD8<Double>,
        f8: SIMD8<Double>,
        s8: SIMD8<Double>,
        lanes: Int,
        eval2: (SIMD2<Double>) -> (first: SIMD2<Double>, second: SIMD2<Double>),
        eval4: (SIMD4<Double>) -> (first: SIMD4<Double>, second: SIMD4<Double>)
    ) -> Int {
        var errors = 0
        for width in SIMDVectorWidth.allCases {
            let candidate: (first: SIMD8<Double>, second: SIMD8<Double>) =
                switch width {
                case .lanes2:
                    Self.assembleDualFromLanes2(v8, eval2: eval2)

                case .lanes4:
                    Self.assembleDualFromLanes4(v8, eval4: eval4)

                case .lanes8:
                    (f8, s8)
                }
            for lane in 0..<lanes {
                let ok =
                    Self.bitIdenticalOrBothNaN(f8[lane], candidate.first[lane])
                    && Self.bitIdenticalOrBothNaN(s8[lane], candidate.second[lane])
                if !ok { errors += 1 }
            }
        }
        return errors
    }

    private static func assembleDualFromLanes2(
        _ v8: SIMD8<Double>,
        eval2: (SIMD2<Double>) -> (first: SIMD2<Double>, second: SIMD2<Double>)
    ) -> (first: SIMD8<Double>, second: SIMD8<Double>) {
        let ll = eval2(v8.lowHalf.lowHalf)
        let lh = eval2(v8.lowHalf.highHalf)
        let hl = eval2(v8.highHalf.lowHalf)
        let hh = eval2(v8.highHalf.highHalf)
        return (
            SIMD8(
                lowHalf: SIMD4(lowHalf: ll.first, highHalf: lh.first),
                highHalf: SIMD4(lowHalf: hl.first, highHalf: hh.first)),
            SIMD8(
                lowHalf: SIMD4(lowHalf: ll.second, highHalf: lh.second),
                highHalf: SIMD4(lowHalf: hl.second, highHalf: hh.second))
        )
    }

    private static func assembleDualFromLanes4(
        _ v8: SIMD8<Double>,
        eval4: (SIMD4<Double>) -> (first: SIMD4<Double>, second: SIMD4<Double>)
    ) -> (first: SIMD8<Double>, second: SIMD8<Double>) {
        let lo = eval4(v8.lowHalf)
        let hi = eval4(v8.highHalf)
        return (SIMD8(lowHalf: lo.first, highHalf: hi.first), SIMD8(lowHalf: lo.second, highHalf: hi.second))
    }

    @inline(__always)
    private static func loadSIMD8(_ inputs: ArraySlice<Double>, at base: Int) -> SIMD8<Double> {
        if base + 8 <= inputs.endIndex {
            return SIMD8(
                inputs[base], inputs[base + 1], inputs[base + 2], inputs[base + 3],
                inputs[base + 4], inputs[base + 5], inputs[base + 6], inputs[base + 7]
            )
        }
        let start = inputs.startIndex
        let count = inputs.count
        let rel = base - start
        return SIMD8(
            inputs[start + rel % count], inputs[start + (rel + 1) % count],
            inputs[start + (rel + 2) % count], inputs[start + (rel + 3) % count],
            inputs[start + (rel + 4) % count], inputs[start + (rel + 5) % count],
            inputs[start + (rel + 6) % count], inputs[start + (rel + 7) % count]
        )
    }

    @inline(__always)
    private static func loadBinarySIMD8(
        _ pairs: ArraySlice<(Double, Double)>,
        at base: Int
    ) -> (SIMD8<Double>, SIMD8<Double>) {
        if base + 8 <= pairs.endIndex {
            let va = SIMD8(
                pairs[base].0, pairs[base + 1].0, pairs[base + 2].0, pairs[base + 3].0,
                pairs[base + 4].0, pairs[base + 5].0, pairs[base + 6].0, pairs[base + 7].0
            )
            let vb = SIMD8(
                pairs[base].1, pairs[base + 1].1, pairs[base + 2].1, pairs[base + 3].1,
                pairs[base + 4].1, pairs[base + 5].1, pairs[base + 6].1, pairs[base + 7].1
            )
            return (va, vb)
        }
        let start = pairs.startIndex
        let count = pairs.count
        let rel = base - start
        let va = SIMD8(
            pairs[start + rel % count].0, pairs[start + (rel + 1) % count].0,
            pairs[start + (rel + 2) % count].0, pairs[start + (rel + 3) % count].0,
            pairs[start + (rel + 4) % count].0, pairs[start + (rel + 5) % count].0,
            pairs[start + (rel + 6) % count].0, pairs[start + (rel + 7) % count].0
        )
        let vb = SIMD8(
            pairs[start + rel % count].1, pairs[start + (rel + 1) % count].1,
            pairs[start + (rel + 2) % count].1, pairs[start + (rel + 3) % count].1,
            pairs[start + (rel + 4) % count].1, pairs[start + (rel + 5) % count].1,
            pairs[start + (rel + 6) % count].1, pairs[start + (rel + 7) % count].1
        )
        return (va, vb)
    }

    @inline(__always)
    private static func loadTernarySIMD8(
        _ triplets: ArraySlice<(Double, Double, Double)>,
        at base: Int
    ) -> (SIMD8<Double>, SIMD8<Double>, SIMD8<Double>) {
        if base + 8 <= triplets.endIndex {
            let vx = SIMD8(
                triplets[base].0, triplets[base + 1].0, triplets[base + 2].0, triplets[base + 3].0,
                triplets[base + 4].0, triplets[base + 5].0, triplets[base + 6].0, triplets[base + 7].0
            )
            let vl = SIMD8(
                triplets[base].1, triplets[base + 1].1, triplets[base + 2].1, triplets[base + 3].1,
                triplets[base + 4].1, triplets[base + 5].1, triplets[base + 6].1, triplets[base + 7].1
            )
            let vu = SIMD8(
                triplets[base].2, triplets[base + 1].2, triplets[base + 2].2, triplets[base + 3].2,
                triplets[base + 4].2, triplets[base + 5].2, triplets[base + 6].2, triplets[base + 7].2
            )
            return (vx, vl, vu)
        }
        let start = triplets.startIndex
        let count = triplets.count
        let rel = base - start
        let vx = SIMD8(
            triplets[start + rel % count].0, triplets[start + (rel + 1) % count].0,
            triplets[start + (rel + 2) % count].0, triplets[start + (rel + 3) % count].0,
            triplets[start + (rel + 4) % count].0, triplets[start + (rel + 5) % count].0,
            triplets[start + (rel + 6) % count].0, triplets[start + (rel + 7) % count].0
        )
        let vl = SIMD8(
            triplets[start + rel % count].1, triplets[start + (rel + 1) % count].1,
            triplets[start + (rel + 2) % count].1, triplets[start + (rel + 3) % count].1,
            triplets[start + (rel + 4) % count].1, triplets[start + (rel + 5) % count].1,
            triplets[start + (rel + 6) % count].1, triplets[start + (rel + 7) % count].1
        )
        let vu = SIMD8(
            triplets[start + rel % count].2, triplets[start + (rel + 1) % count].2,
            triplets[start + (rel + 2) % count].2, triplets[start + (rel + 3) % count].2,
            triplets[start + (rel + 4) % count].2, triplets[start + (rel + 5) % count].2,
            triplets[start + (rel + 6) % count].2, triplets[start + (rel + 7) % count].2
        )
        return (vx, vl, vu)
    }
}

// MARK: - Parallel Multi-Width SIMD2 / SIMD4 / SIMD8 MPFR Audit Executor (Binary, Ternary & Dual-Unary)

extension MPFRAuditExecutor {
    public static func auditBinary(_ operation: SIMDBinaryOperation, samplesPerOp: Int) -> MPFRAuditOperationScorecard {
        let profile = operation.mpfrAuditProfile
        let samples = profile.sampleGenerator(samplesPerOp)
        guard !profile.goldenAnchors.isEmpty, samples.count >= samplesPerOp else {
            return Self.invalidProfileScorecard(operationName: operation.rawValue, contractMaxULP: profile.maxULP)
        }
        return Self.auditBinaryWithEvaluators(
            operationName: operation.rawValue,
            pairs: profile.goldenAnchors + samples,
            profile: profile,
            eval2: { operation.evaluate($0, $1) },
            eval4: { operation.evaluate($0, $1) },
            eval8: { operation.evaluate($0, $1) }
        )
    }

    public static func auditBinaryAsync(
        _ operation: SIMDBinaryOperation,
        samplesPerOp: Int
    ) async -> MPFRAuditOperationScorecard {
        let profile = operation.mpfrAuditProfile
        let samples = profile.sampleGenerator(samplesPerOp)
        guard !profile.goldenAnchors.isEmpty, samples.count >= samplesPerOp else {
            return Self.invalidProfileScorecard(operationName: operation.rawValue, contractMaxULP: profile.maxULP)
        }
        let allPairs = profile.goldenAnchors + samples
        return await Self.runChunked(
            operationName: operation.rawValue, contractMaxULP: profile.maxULP, arity: 2, items: allPairs
        ) { slice in
            Self.auditBinarySlice(
                pairs: slice,
                profile: profile,
                eval2: { operation.evaluate($0, $1) },
                eval4: { operation.evaluate($0, $1) },
                eval8: { operation.evaluate($0, $1) }
            )
        }
    }

    package static func auditBinaryWithEvaluators(
        operationName: String,
        pairs: [(Double, Double)],
        profile: MPFRBinaryAuditProfile,
        eval2: (SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>,
        eval4: (SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>,
        eval8: (SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>
    ) -> MPFRAuditOperationScorecard {
        guard !pairs.isEmpty else {
            return Self.buildScorecard(
                operationName: operationName, contractMaxULP: profile.maxULP, chunks: [], arity: 2)
        }
        let chunk = Self.auditBinarySlice(pairs: pairs[...], profile: profile, eval2: eval2, eval4: eval4, eval8: eval8)
        return Self.buildScorecard(
            operationName: operationName, contractMaxULP: profile.maxULP, chunks: [chunk], arity: 2
        )
    }

    private static func auditBinarySlice(
        pairs: ArraySlice<(Double, Double)>,
        profile: MPFRBinaryAuditProfile,
        eval2: (SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>,
        eval4: (SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>,
        eval8: (SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>
    ) -> MPFRAuditChunkResult {
        var maxULP: UInt64 = 0
        var exactCount = 0
        var crossWidthErrors = 0
        var specialErrors = 0
        var worstDesc = "-"
        var worstBits: [UInt64] = []
        var regimeTracker = MPFRRegimeWorstTracker(arity: 2)

        for base in stride(from: pairs.startIndex, to: pairs.endIndex, by: 8) {
            let (va8, vb8) = Self.loadBinarySIMD8(pairs, at: base)
            let out8 = eval8(va8, vb8)
            let lanes = Swift.min(8, pairs.endIndex - base)
            crossWidthErrors += Self.countBinaryCrossWidthErrors(
                va8: va8, vb8: vb8, out8: out8, lanes: lanes, eval2: eval2, eval4: eval4
            )
            for lane in 0..<lanes {
                let a = va8[lane]
                let b = vb8[lane]
                let expected = profile.referenceEvaluator(a, b)
                let check = matchesIEEE754SpecialOrFinite(actual: out8[lane], expected: expected)
                if check.isSpecialMismatch {
                    specialErrors += 1
                    if worstBits.isEmpty {
                        worstDesc = "SPECIAL (\(a), \(b)) got=\(out8[lane]) exp=\(expected)"
                        worstBits = [a.bitPattern, b.bitPattern]
                    }
                } else {
                    if check.ulp == 0 { exactCount += 1 }
                    if check.ulp >= regimeTracker.minThreshold {
                        let aBits = a.bitPattern
                        let bBits = b.bitPattern
                        regimeTracker.record(
                            ulp: check.ulp,
                            regimeKey: MPFRRegimeWorstTracker.binaryRegimeKey(aBits, bBits),
                            b0: aBits, b1: bBits
                        )
                    }
                    if check.ulp > maxULP || worstBits.isEmpty {
                        maxULP = Swift.max(maxULP, check.ulp)
                        worstDesc = "(\(formatHexBits(a.bitPattern)), \(formatHexBits(b.bitPattern)))"
                        worstBits = [a.bitPattern, b.bitPattern]
                    }
                }
            }
        }
        return MPFRAuditChunkResult(
            evaluations: pairs.count,
            exactZeroULPCount: exactCount,
            crossWidthMismatchCount: crossWidthErrors,
            specialValueMismatchCount: specialErrors,
            observedMaxULP: maxULP,
            worstInputDescription: worstDesc,
            worstInputBitPatterns: worstBits,
            regimeTracker: regimeTracker
        )
    }

    public static func auditDualUnary(
        _ operation: SIMDDualUnaryOperation,
        samplesPerOp: Int
    ) -> MPFRAuditOperationScorecard {
        let profile = operation.mpfrAuditProfile
        let samples = profile.sampleGenerator(samplesPerOp)
        guard !profile.goldenAnchors.isEmpty, samples.count >= samplesPerOp else {
            return Self.invalidProfileScorecard(operationName: operation.rawValue, contractMaxULP: profile.maxULP)
        }
        return Self.auditDualUnaryWithEvaluators(
            operationName: operation.rawValue,
            inputs: profile.goldenAnchors + samples,
            profile: profile,
            eval2: { operation.evaluate($0) },
            eval4: { operation.evaluate($0) },
            eval8: { operation.evaluate($0) }
        )
    }

    public static func auditDualUnaryAsync(
        _ operation: SIMDDualUnaryOperation,
        samplesPerOp: Int
    ) async -> MPFRAuditOperationScorecard {
        let profile = operation.mpfrAuditProfile
        let samples = profile.sampleGenerator(samplesPerOp)
        guard !profile.goldenAnchors.isEmpty, samples.count >= samplesPerOp else {
            return Self.invalidProfileScorecard(operationName: operation.rawValue, contractMaxULP: profile.maxULP)
        }
        let allInputs = profile.goldenAnchors + samples
        return await Self.runChunked(
            operationName: operation.rawValue, contractMaxULP: profile.maxULP, arity: 1, items: allInputs
        ) { slice in
            Self.auditDualUnarySlice(
                inputs: slice,
                profile: profile,
                eval2: { operation.evaluate($0) },
                eval4: { operation.evaluate($0) },
                eval8: { operation.evaluate($0) }
            )
        }
    }

    package static func auditDualUnaryWithEvaluators(
        operationName: String,
        inputs: [Double],
        profile: MPFRDualUnaryAuditProfile,
        eval2: (SIMD2<Double>) -> (first: SIMD2<Double>, second: SIMD2<Double>),
        eval4: (SIMD4<Double>) -> (first: SIMD4<Double>, second: SIMD4<Double>),
        eval8: (SIMD8<Double>) -> (first: SIMD8<Double>, second: SIMD8<Double>)
    ) -> MPFRAuditOperationScorecard {
        guard !inputs.isEmpty else {
            return Self.buildScorecard(
                operationName: operationName, contractMaxULP: profile.maxULP, chunks: [], arity: 1)
        }
        let chunk = Self.auditDualUnarySlice(
            inputs: inputs[...], profile: profile, eval2: eval2, eval4: eval4, eval8: eval8
        )
        return Self.buildScorecard(
            operationName: operationName, contractMaxULP: profile.maxULP, chunks: [chunk], arity: 1
        )
    }

    private static func auditDualUnarySlice(
        inputs: ArraySlice<Double>,
        profile: MPFRDualUnaryAuditProfile,
        eval2: (SIMD2<Double>) -> (first: SIMD2<Double>, second: SIMD2<Double>),
        eval4: (SIMD4<Double>) -> (first: SIMD4<Double>, second: SIMD4<Double>),
        eval8: (SIMD8<Double>) -> (first: SIMD8<Double>, second: SIMD8<Double>)
    ) -> MPFRAuditChunkResult {
        var maxULP: UInt64 = 0
        var exactCount = 0
        var crossWidthErrors = 0
        var specialErrors = 0
        var worstDesc = "-"
        var worstBits: [UInt64] = []
        var regimeTracker = MPFRRegimeWorstTracker(arity: 1)

        for base in stride(from: inputs.startIndex, to: inputs.endIndex, by: 8) {
            let v8 = Self.loadSIMD8(inputs, at: base)
            let (f8, s8) = eval8(v8)
            let lanes = Swift.min(8, inputs.endIndex - base)
            crossWidthErrors += Self.countDualCrossWidthErrors(
                v8: v8, f8: f8, s8: s8, lanes: lanes, eval2: eval2, eval4: eval4
            )
            for lane in 0..<lanes {
                let x = v8[lane]
                let expected = profile.referenceEvaluator(x)
                let checkFirst = matchesIEEE754SpecialOrFinite(actual: f8[lane], expected: expected.first)
                let checkSecond = matchesIEEE754SpecialOrFinite(actual: s8[lane], expected: expected.second)
                if checkFirst.isSpecialMismatch || checkSecond.isSpecialMismatch {
                    specialErrors += 1
                    if worstBits.isEmpty {
                        worstDesc = "SPECIAL x=\(x) (\(formatHexBits(x.bitPattern)))"
                        worstBits = [x.bitPattern]
                    }
                } else {
                    let worstPair = Swift.max(checkFirst.ulp, checkSecond.ulp)
                    if worstPair == 0 { exactCount += 1 }
                    if worstPair >= regimeTracker.minThreshold {
                        let bits = x.bitPattern
                        regimeTracker.record(
                            ulp: worstPair, regimeKey: MPFRRegimeWorstTracker.unaryRegimeKey(bits), b0: bits
                        )
                    }
                    if worstPair > maxULP || worstBits.isEmpty {
                        maxULP = Swift.max(maxULP, worstPair)
                        worstDesc = "x=\(x) (\(formatHexBits(x.bitPattern)))"
                        worstBits = [x.bitPattern]
                    }
                }
            }
        }
        return MPFRAuditChunkResult(
            evaluations: inputs.count,
            exactZeroULPCount: exactCount,
            crossWidthMismatchCount: crossWidthErrors,
            specialValueMismatchCount: specialErrors,
            observedMaxULP: maxULP,
            worstInputDescription: worstDesc,
            worstInputBitPatterns: worstBits,
            regimeTracker: regimeTracker
        )
    }

    public static func auditTernary(
        _ operation: SIMDTernaryOperation,
        samplesPerOp: Int
    ) -> MPFRAuditOperationScorecard {
        let profile = operation.mpfrAuditProfile
        let samples = profile.sampleGenerator(samplesPerOp)
        guard !profile.goldenAnchors.isEmpty, samples.count >= samplesPerOp else {
            return Self.invalidProfileScorecard(operationName: operation.rawValue, contractMaxULP: profile.maxULP)
        }
        return Self.auditTernaryWithEvaluators(
            operationName: operation.rawValue,
            triplets: profile.goldenAnchors + samples,
            profile: profile,
            eval2: { operation.evaluate($0, $1, $2) },
            eval4: { operation.evaluate($0, $1, $2) },
            eval8: { operation.evaluate($0, $1, $2) }
        )
    }

    public static func auditTernaryAsync(
        _ operation: SIMDTernaryOperation,
        samplesPerOp: Int
    ) async -> MPFRAuditOperationScorecard {
        let profile = operation.mpfrAuditProfile
        let samples = profile.sampleGenerator(samplesPerOp)
        guard !profile.goldenAnchors.isEmpty, samples.count >= samplesPerOp else {
            return Self.invalidProfileScorecard(operationName: operation.rawValue, contractMaxULP: profile.maxULP)
        }
        let allTriplets = profile.goldenAnchors + samples
        return await Self.runChunked(
            operationName: operation.rawValue, contractMaxULP: profile.maxULP, arity: 3, items: allTriplets
        ) { slice in
            Self.auditTernarySlice(
                triplets: slice,
                profile: profile,
                eval2: { operation.evaluate($0, $1, $2) },
                eval4: { operation.evaluate($0, $1, $2) },
                eval8: { operation.evaluate($0, $1, $2) }
            )
        }
    }

    package static func auditTernaryWithEvaluators(
        operationName: String,
        triplets: [(Double, Double, Double)],
        profile: MPFRTernaryAuditProfile,
        eval2: (SIMD2<Double>, SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>,
        eval4: (SIMD4<Double>, SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>,
        eval8: (SIMD8<Double>, SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>
    ) -> MPFRAuditOperationScorecard {
        guard !triplets.isEmpty else {
            return Self.buildScorecard(
                operationName: operationName, contractMaxULP: profile.maxULP, chunks: [], arity: 3)
        }
        let chunk = Self.auditTernarySlice(
            triplets: triplets[...], profile: profile, eval2: eval2, eval4: eval4, eval8: eval8
        )
        return Self.buildScorecard(
            operationName: operationName, contractMaxULP: profile.maxULP, chunks: [chunk], arity: 3
        )
    }

    private static func auditTernarySlice(
        triplets: ArraySlice<(Double, Double, Double)>,
        profile: MPFRTernaryAuditProfile,
        eval2: (SIMD2<Double>, SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>,
        eval4: (SIMD4<Double>, SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>,
        eval8: (SIMD8<Double>, SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>
    ) -> MPFRAuditChunkResult {
        var maxULP: UInt64 = 0
        var exactCount = 0
        var crossWidthErrors = 0
        var specialErrors = 0
        var worstDesc = "-"
        var worstBits: [UInt64] = []
        var regimeTracker = MPFRRegimeWorstTracker(arity: 3)

        for base in stride(from: triplets.startIndex, to: triplets.endIndex, by: 8) {
            let (vx8, vl8, vu8) = Self.loadTernarySIMD8(triplets, at: base)
            let out8 = eval8(vx8, vl8, vu8)
            let lanes = Swift.min(8, triplets.endIndex - base)
            crossWidthErrors += Self.countTernaryCrossWidthErrors(
                vx8: vx8, vl8: vl8, vu8: vu8, out8: out8, lanes: lanes, eval2: eval2, eval4: eval4
            )
            for lane in 0..<lanes {
                let x = vx8[lane]
                let lo = vl8[lane]
                let hi = vu8[lane]
                let expected = profile.referenceEvaluator(x, lo, hi)
                let check = matchesIEEE754SpecialOrFinite(actual: out8[lane], expected: expected)
                if check.isSpecialMismatch {
                    specialErrors += 1
                    if worstBits.isEmpty {
                        worstDesc = "SPECIAL (\(x), \(lo), \(hi)) got=\(out8[lane]) exp=\(expected)"
                        worstBits = [x.bitPattern, lo.bitPattern, hi.bitPattern]
                    }
                } else {
                    if check.ulp == 0 { exactCount += 1 }
                    if check.ulp >= regimeTracker.minThreshold {
                        let b0 = x.bitPattern
                        let b1 = lo.bitPattern
                        let b2 = hi.bitPattern
                        regimeTracker.record(
                            ulp: check.ulp,
                            regimeKey: MPFRRegimeWorstTracker.ternaryRegimeKey(b0, b1, b2),
                            b0: b0, b1: b1, b2: b2
                        )
                    }
                    if check.ulp > maxULP || worstBits.isEmpty {
                        maxULP = Swift.max(maxULP, check.ulp)
                        worstDesc = "(\(x), \(lo), \(hi))"
                        worstBits = [x.bitPattern, lo.bitPattern, hi.bitPattern]
                    }
                }
            }
        }
        return MPFRAuditChunkResult(
            evaluations: triplets.count,
            exactZeroULPCount: exactCount,
            crossWidthMismatchCount: crossWidthErrors,
            specialValueMismatchCount: specialErrors,
            observedMaxULP: maxULP,
            worstInputDescription: worstDesc,
            worstInputBitPatterns: worstBits,
            regimeTracker: regimeTracker
        )
    }
}
