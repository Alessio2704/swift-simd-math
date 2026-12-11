public import SwiftSIMDMathTestSupport

// MARK: - Parallel Multi-Width SIMD2 / SIMD4 / SIMD8 MPFR Audit Executor

public enum MPFRAuditExecutor: Sendable {
    public static var totalCatalogOperationCount: Int {
        SIMDOperationCategory.totalOperationCount
    }

    /// Runs parallel MPFR certification across every operation in `category` (zero `default:` branches).
    public static func auditCategory(
        _ category: SIMDOperationCategory,
        samplesPerOp: Int
    ) async -> [MPFRAuditOperationScorecard] {
        switch category {
        case .unary:
            await Self.auditCategoryOperations(SIMDUnaryOperation.allCases, samplesPerOp: samplesPerOp) { op, chunked in
                await Self.auditUnary(op, samplesPerOp: samplesPerOp, chunked: chunked)
            }

        case .binary:
            await Self.auditCategoryOperations(
                SIMDBinaryOperation.allCases, samplesPerOp: samplesPerOp
            ) { op, chunked in
                await Self.auditBinary(op, samplesPerOp: samplesPerOp, chunked: chunked)
            }

        case .ternary:
            await Self.auditCategoryOperations(
                SIMDTernaryOperation.allCases, samplesPerOp: samplesPerOp
            ) { op, chunked in
                await Self.auditTernary(op, samplesPerOp: samplesPerOp, chunked: chunked)
            }

        case .dualUnary:
            await Self.auditCategoryOperations(
                SIMDDualUnaryOperation.allCases, samplesPerOp: samplesPerOp
            ) { op, chunked in
                await Self.auditDualUnary(op, samplesPerOp: samplesPerOp, chunked: chunked)
            }
        }
    }

    public static func auditUnary(
        _ operation: SIMDUnaryOperation,
        samplesPerOp: Int,
        chunked: Bool = true
    ) async -> MPFRAuditOperationScorecard {
        let profile = operation.mpfrAuditProfile
        return await Self.runAudit(
            operationName: operation.rawValue,
            contractMaxULP: profile.maxULP,
            arity: 1,
            anchors: profile.goldenAnchors,
            samples: profile.sampleGenerator(samplesPerOp),
            samplesPerOp: samplesPerOp,
            chunked: chunked
        ) { slice in
            Self.auditUnarySlice(
                inputs: slice,
                profile: profile,
                evaluators: UnaryEvaluators(
                    eval1: { operation.evaluate($0) },
                    eval2: { operation.evaluate($0) },
                    eval4: { operation.evaluate($0) },
                    eval8: { operation.evaluate($0) }
                )
            )
        }
    }

    public static func auditBinary(
        _ operation: SIMDBinaryOperation,
        samplesPerOp: Int,
        chunked: Bool = true
    ) async -> MPFRAuditOperationScorecard {
        let profile = operation.mpfrAuditProfile
        return await Self.runAudit(
            operationName: operation.rawValue,
            contractMaxULP: profile.maxULP,
            arity: 2,
            anchors: profile.goldenAnchors,
            samples: profile.sampleGenerator(samplesPerOp),
            samplesPerOp: samplesPerOp,
            chunked: chunked
        ) { slice in
            Self.auditBinarySlice(
                pairs: slice,
                profile: profile,
                evaluators: BinaryEvaluators(
                    eval1: { operation.evaluate($0, $1) },
                    eval2: { operation.evaluate($0, $1) },
                    eval4: { operation.evaluate($0, $1) },
                    eval8: { operation.evaluate($0, $1) }
                )
            )
        }
    }

    public static func auditTernary(
        _ operation: SIMDTernaryOperation,
        samplesPerOp: Int,
        chunked: Bool = true
    ) async -> MPFRAuditOperationScorecard {
        let profile = operation.mpfrAuditProfile
        return await Self.runAudit(
            operationName: operation.rawValue,
            contractMaxULP: profile.maxULP,
            arity: 3,
            anchors: profile.goldenAnchors,
            samples: profile.sampleGenerator(samplesPerOp),
            samplesPerOp: samplesPerOp,
            chunked: chunked
        ) { slice in
            Self.auditTernarySlice(
                triplets: slice,
                profile: profile,
                evaluators: TernaryEvaluators(
                    eval1: { operation.evaluate($0, $1, $2) },
                    eval2: { operation.evaluate($0, $1, $2) },
                    eval4: { operation.evaluate($0, $1, $2) },
                    eval8: { operation.evaluate($0, $1, $2) }
                )
            )
        }
    }

    public static func auditDualUnary(
        _ operation: SIMDDualUnaryOperation,
        samplesPerOp: Int,
        chunked: Bool = true
    ) async -> MPFRAuditOperationScorecard {
        let profile = operation.mpfrAuditProfile
        return await Self.runAudit(
            operationName: operation.rawValue,
            contractMaxULP: profile.maxULP,
            arity: 1,
            anchors: profile.goldenAnchors,
            samples: profile.sampleGenerator(samplesPerOp),
            samplesPerOp: samplesPerOp,
            chunked: chunked
        ) { slice in
            Self.auditDualUnarySlice(
                inputs: slice,
                profile: profile,
                evaluators: DualEvaluators(
                    eval1: { operation.evaluate($0) },
                    eval2: { operation.evaluate($0) },
                    eval4: { operation.evaluate($0) },
                    eval8: { operation.evaluate($0) }
                )
            )
        }
    }
}

// MARK: - Fault-Injection Test Entry Points

extension MPFRAuditExecutor {
    package static func auditUnaryWithEvaluators(
        operationName: String,
        inputs: [Double],
        profile: MPFRUnaryAuditProfile,
        eval1: @escaping (Double) -> Double,
        eval2: @escaping (SIMD2<Double>) -> SIMD2<Double>,
        eval4: @escaping (SIMD4<Double>) -> SIMD4<Double>,
        eval8: @escaping (SIMD8<Double>) -> SIMD8<Double>
    ) -> MPFRAuditOperationScorecard {
        Self.runSingleChunkAudit(
            operationName: operationName,
            contractMaxULP: profile.maxULP,
            arity: 1,
            items: inputs
        ) { slice in
            Self.auditUnarySlice(
                inputs: slice,
                profile: profile,
                evaluators: UnaryEvaluators(eval1: eval1, eval2: eval2, eval4: eval4, eval8: eval8)
            )
        }
    }

    package static func auditBinaryWithEvaluators(
        operationName: String,
        pairs: [(Double, Double)],
        profile: MPFRBinaryAuditProfile,
        eval1: @escaping (Double, Double) -> Double,
        eval2: @escaping (SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>,
        eval4: @escaping (SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>,
        eval8: @escaping (SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>
    ) -> MPFRAuditOperationScorecard {
        Self.runSingleChunkAudit(
            operationName: operationName,
            contractMaxULP: profile.maxULP,
            arity: 2,
            items: pairs
        ) { slice in
            Self.auditBinarySlice(
                pairs: slice,
                profile: profile,
                evaluators: BinaryEvaluators(eval1: eval1, eval2: eval2, eval4: eval4, eval8: eval8)
            )
        }
    }

    package static func auditTernaryWithEvaluators(
        operationName: String,
        triplets: [(Double, Double, Double)],
        profile: MPFRTernaryAuditProfile,
        eval1: @escaping (Double, Double, Double) -> Double,
        eval2: @escaping (SIMD2<Double>, SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>,
        eval4: @escaping (SIMD4<Double>, SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>,
        eval8: @escaping (SIMD8<Double>, SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>
    ) -> MPFRAuditOperationScorecard {
        Self.runSingleChunkAudit(
            operationName: operationName,
            contractMaxULP: profile.maxULP,
            arity: 3,
            items: triplets
        ) { slice in
            Self.auditTernarySlice(
                triplets: slice,
                profile: profile,
                evaluators: TernaryEvaluators(eval1: eval1, eval2: eval2, eval4: eval4, eval8: eval8)
            )
        }
    }

    package static func auditDualUnaryWithEvaluators(
        operationName: String,
        inputs: [Double],
        profile: MPFRDualUnaryAuditProfile,
        eval1: @escaping (Double) -> (first: Double, second: Double),
        eval2: @escaping (SIMD2<Double>) -> (first: SIMD2<Double>, second: SIMD2<Double>),
        eval4: @escaping (SIMD4<Double>) -> (first: SIMD4<Double>, second: SIMD4<Double>),
        eval8: @escaping (SIMD8<Double>) -> (first: SIMD8<Double>, second: SIMD8<Double>)
    ) -> MPFRAuditOperationScorecard {
        Self.runSingleChunkAudit(
            operationName: operationName,
            contractMaxULP: profile.maxULP,
            arity: 1,
            items: inputs
        ) { slice in
            Self.auditDualUnarySlice(
                inputs: slice,
                profile: profile,
                evaluators: DualEvaluators(eval1: eval1, eval2: eval2, eval4: eval4, eval8: eval8)
            )
        }
    }
}

// MARK: - Intra-Op Chunked Parallelism & Generic Execution Pipeline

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

extension MPFRAuditExecutor {
    private static let parallelChunkSize = 131_072

    private static func auditCategoryOperations<Op: Hashable & Sendable>(
        _ operations: [Op],
        samplesPerOp: Int,
        run: @escaping @Sendable (Op, _ chunked: Bool) async -> MPFRAuditOperationScorecard
    ) async -> [MPFRAuditOperationScorecard] {
        if samplesPerOp > Self.parallelChunkSize {
            var cards: [MPFRAuditOperationScorecard] = []
            cards.reserveCapacity(operations.count)
            for op in operations {
                cards.append(await run(op, true))
            }
            return cards
        }
        return await Self.auditParallel(operations) { op in
            await run(op, false)
        }
    }

    private static func runAudit<Element: Sendable>(
        operationName: String,
        contractMaxULP: UInt64,
        arity: Int,
        anchors: [Element],
        samples: [Element],
        samplesPerOp: Int,
        chunked: Bool,
        runSlice: @escaping @Sendable (ArraySlice<Element>) -> MPFRAuditChunkResult
    ) async -> MPFRAuditOperationScorecard {
        guard !anchors.isEmpty, samples.count >= samplesPerOp else {
            return Self.invalidProfileScorecard(operationName: operationName, contractMaxULP: contractMaxULP)
        }
        let items = anchors + samples
        if !chunked {
            return Self.runSingleChunkAudit(
                operationName: operationName, contractMaxULP: contractMaxULP, arity: arity, items: items,
                runSlice: runSlice
            )
        }
        return await Self.runChunked(
            operationName: operationName, contractMaxULP: contractMaxULP, arity: arity, items: items,
            evaluateChunk: runSlice
        )
    }

    private static func runSingleChunkAudit<Element>(
        operationName: String,
        contractMaxULP: UInt64,
        arity: Int,
        items: [Element],
        runSlice: (ArraySlice<Element>) -> MPFRAuditChunkResult
    ) -> MPFRAuditOperationScorecard {
        guard !items.isEmpty else {
            return Self.buildScorecard(
                operationName: operationName, contractMaxULP: contractMaxULP, chunks: [], arity: arity)
        }
        let chunk = runSlice(items[...])
        return Self.buildScorecard(
            operationName: operationName, contractMaxULP: contractMaxULP, chunks: [chunk], arity: arity
        )
    }

    private static func auditParallel<Op: Hashable & Sendable>(
        _ operations: [Op],
        worker: @escaping @Sendable (Op) async -> MPFRAuditOperationScorecard
    ) async -> [MPFRAuditOperationScorecard] {
        let map = await withTaskGroup(of: (Op, MPFRAuditOperationScorecard).self) { group in
            for op in operations {
                group.addTask { (op, await worker(op)) }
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
}

// MARK: - Shared SIMD8 Loader & Slice Loops

extension MPFRAuditExecutor {
    private struct ChunkAccumulator {
        var maxULP: UInt64 = 0
        var exactCount = 0
        var crossWidthErrors = 0
        var specialErrors = 0
        var worstDesc = "-"
        var worstBits: [UInt64] = []
        var hasSpecialWorst = false
        var regimeTracker: MPFRRegimeWorstTracker

        init(arity: Int) {
            self.regimeTracker = MPFRRegimeWorstTracker(arity: arity)
        }

        @inline(__always)
        mutating func recordSpecial(
            description: @autoclosure () -> String,
            bits: @autoclosure () -> [UInt64]
        ) {
            specialErrors += 1
            if !hasSpecialWorst {
                hasSpecialWorst = true
                worstDesc = description()
                worstBits = bits()
            }
        }

        @inline(__always)
        mutating func recordExactZeroULP() {
            exactCount += 1
        }

        @inline(__always)
        mutating func recordULP(
            _ ulp: UInt64,
            regimeKey: Int,
            b0: UInt64,
            b1: UInt64 = 0,
            b2: UInt64 = 0,
            description: @autoclosure () -> String,
            bits: @autoclosure () -> [UInt64]
        ) {
            if ulp == 0 { exactCount += 1 }
            if ulp >= regimeTracker.minThreshold {
                regimeTracker.record(ulp: ulp, regimeKey: regimeKey, b0: b0, b1: b1, b2: b2)
            }
            let improved = ulp > maxULP
            if improved { maxULP = ulp }
            if !hasSpecialWorst, improved || worstBits.isEmpty {
                worstDesc = description()
                worstBits = bits()
            }
        }

        func finish(evaluations: Int) -> MPFRAuditChunkResult {
            MPFRAuditChunkResult(
                evaluations: evaluations,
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

    @inline(__always)
    private static func loadLaneSIMD8<Element>(
        _ items: ArraySlice<Element>,
        at base: Int,
        extract: (Element) -> Double
    ) -> SIMD8<Double> {
        if base + 8 <= items.endIndex {
            return SIMD8(
                extract(items[base]), extract(items[base + 1]),
                extract(items[base + 2]), extract(items[base + 3]),
                extract(items[base + 4]), extract(items[base + 5]),
                extract(items[base + 6]), extract(items[base + 7])
            )
        }
        let start = items.startIndex
        let count = items.count
        let rel = base - start
        return SIMD8(
            extract(items[start + rel % count]), extract(items[start + (rel + 1) % count]),
            extract(items[start + (rel + 2) % count]), extract(items[start + (rel + 3) % count]),
            extract(items[start + (rel + 4) % count]), extract(items[start + (rel + 5) % count]),
            extract(items[start + (rel + 6) % count]), extract(items[start + (rel + 7) % count])
        )
    }

    package static func auditUnarySlice(
        inputs: ArraySlice<Double>,
        profile: MPFRUnaryAuditProfile,
        evaluators: UnaryEvaluators
    ) -> MPFRAuditChunkResult {
        var acc = ChunkAccumulator(arity: 1)
        for base in stride(from: inputs.startIndex, to: inputs.endIndex, by: 8) {
            let v8 = Self.loadLaneSIMD8(inputs, at: base) { $0 }
            let out8 = evaluators.eval8(v8)
            let lanes = Swift.min(8, inputs.endIndex - base)
            acc.crossWidthErrors += Self.countUnaryCrossWidthErrors(
                v8: v8, out8: out8, lanes: lanes, evaluators: evaluators
            )
            for lane in 0..<lanes {
                let x = v8[lane]
                let actual = out8[lane]
                let expected = profile.referenceEvaluator(x)
                let check = matchesIEEE754SpecialOrFinite(actual: actual, expected: expected)
                if check.isSpecialMismatch {
                    acc.recordSpecial(
                        description: "SPECIAL x=\(x) (\(formatHexBits(x.bitPattern))) got=\(actual) exp=\(expected)",
                        bits: [x.bitPattern]
                    )
                } else if let nearZero = profile.nearZeroNegativeAbsTolerance,
                    x < 0.0, expected.isFinite, Swift.abs(expected) < nearZero.absThreshold
                {
                    if Swift.abs(actual - expected) > nearZero.absTolerance {
                        acc.recordSpecial(
                            description: "ABSERR x=\(x) absErr=\(Swift.abs(actual - expected))",
                            bits: [x.bitPattern]
                        )
                    } else if check.ulp == 0 {
                        acc.recordExactZeroULP()
                    }
                } else {
                    let bits = x.bitPattern
                    acc.recordULP(
                        check.ulp,
                        regimeKey: MPFRRegimeWorstTracker.unaryRegimeKey(bits),
                        b0: bits,
                        description: "x=\(x) (\(formatHexBits(bits)))",
                        bits: [bits]
                    )
                }
            }
        }
        return acc.finish(evaluations: inputs.count)
    }

    private static func auditBinarySlice(
        pairs: ArraySlice<(Double, Double)>,
        profile: MPFRBinaryAuditProfile,
        evaluators: BinaryEvaluators
    ) -> MPFRAuditChunkResult {
        var acc = ChunkAccumulator(arity: 2)
        for base in stride(from: pairs.startIndex, to: pairs.endIndex, by: 8) {
            let va8 = Self.loadLaneSIMD8(pairs, at: base) { $0.0 }
            let vb8 = Self.loadLaneSIMD8(pairs, at: base) { $0.1 }
            let out8 = evaluators.eval8(va8, vb8)
            let lanes = Swift.min(8, pairs.endIndex - base)
            acc.crossWidthErrors += Self.countBinaryCrossWidthErrors(
                va8: va8, vb8: vb8, out8: out8, lanes: lanes, evaluators: evaluators
            )
            for lane in 0..<lanes {
                let a = va8[lane]
                let b = vb8[lane]
                let expected = profile.referenceEvaluator(a, b)
                let check = matchesIEEE754SpecialOrFinite(actual: out8[lane], expected: expected)
                if check.isSpecialMismatch {
                    acc.recordSpecial(
                        description: "SPECIAL (\(a), \(b)) got=\(out8[lane]) exp=\(expected)",
                        bits: [a.bitPattern, b.bitPattern]
                    )
                } else {
                    let aBits = a.bitPattern
                    let bBits = b.bitPattern
                    acc.recordULP(
                        check.ulp,
                        regimeKey: MPFRRegimeWorstTracker.binaryRegimeKey(aBits, bBits),
                        b0: aBits, b1: bBits,
                        description: "(\(formatHexBits(aBits)), \(formatHexBits(bBits)))",
                        bits: [aBits, bBits]
                    )
                }
            }
        }
        return acc.finish(evaluations: pairs.count)
    }

    private static func auditDualUnarySlice(
        inputs: ArraySlice<Double>,
        profile: MPFRDualUnaryAuditProfile,
        evaluators: DualEvaluators
    ) -> MPFRAuditChunkResult {
        var acc = ChunkAccumulator(arity: 1)
        for base in stride(from: inputs.startIndex, to: inputs.endIndex, by: 8) {
            let v8 = Self.loadLaneSIMD8(inputs, at: base) { $0 }
            let (f8, s8) = evaluators.eval8(v8)
            let lanes = Swift.min(8, inputs.endIndex - base)
            acc.crossWidthErrors += Self.countDualCrossWidthErrors(
                v8: v8, f8: f8, s8: s8, lanes: lanes, evaluators: evaluators
            )
            for lane in 0..<lanes {
                let x = v8[lane]
                let expected = profile.referenceEvaluator(x)
                let checkFirst = matchesIEEE754SpecialOrFinite(actual: f8[lane], expected: expected.first)
                let checkSecond = matchesIEEE754SpecialOrFinite(actual: s8[lane], expected: expected.second)
                if checkFirst.isSpecialMismatch || checkSecond.isSpecialMismatch {
                    acc.recordSpecial(
                        description: "SPECIAL x=\(x) (\(formatHexBits(x.bitPattern)))",
                        bits: [x.bitPattern]
                    )
                } else {
                    let bits = x.bitPattern
                    acc.recordULP(
                        Swift.max(checkFirst.ulp, checkSecond.ulp),
                        regimeKey: MPFRRegimeWorstTracker.unaryRegimeKey(bits),
                        b0: bits,
                        description: "x=\(x) (\(formatHexBits(bits)))",
                        bits: [bits]
                    )
                }
            }
        }
        return acc.finish(evaluations: inputs.count)
    }

    private static func auditTernarySlice(
        triplets: ArraySlice<(Double, Double, Double)>,
        profile: MPFRTernaryAuditProfile,
        evaluators: TernaryEvaluators
    ) -> MPFRAuditChunkResult {
        var acc = ChunkAccumulator(arity: 3)
        for base in stride(from: triplets.startIndex, to: triplets.endIndex, by: 8) {
            let vx8 = Self.loadLaneSIMD8(triplets, at: base) { $0.0 }
            let vl8 = Self.loadLaneSIMD8(triplets, at: base) { $0.1 }
            let vu8 = Self.loadLaneSIMD8(triplets, at: base) { $0.2 }
            let out8 = evaluators.eval8(vx8, vl8, vu8)
            let lanes = Swift.min(8, triplets.endIndex - base)
            acc.crossWidthErrors += Self.countTernaryCrossWidthErrors(
                vx8: vx8, vl8: vl8, vu8: vu8, out8: out8, lanes: lanes, evaluators: evaluators
            )
            for lane in 0..<lanes {
                let x = vx8[lane]
                let lo = vl8[lane]
                let hi = vu8[lane]
                let expected = profile.referenceEvaluator(x, lo, hi)
                let check = matchesIEEE754SpecialOrFinite(actual: out8[lane], expected: expected)
                if check.isSpecialMismatch {
                    acc.recordSpecial(
                        description: "SPECIAL (\(x), \(lo), \(hi)) got=\(out8[lane]) exp=\(expected)",
                        bits: [x.bitPattern, lo.bitPattern, hi.bitPattern]
                    )
                } else {
                    let b0 = x.bitPattern
                    let b1 = lo.bitPattern
                    let b2 = hi.bitPattern
                    acc.recordULP(
                        check.ulp,
                        regimeKey: MPFRRegimeWorstTracker.ternaryRegimeKey(b0, b1, b2),
                        b0: b0, b1: b1, b2: b2,
                        description: "(\(x), \(lo), \(hi))",
                        bits: [b0, b1, b2]
                    )
                }
            }
        }
        return acc.finish(evaluations: triplets.count)
    }
}

// MARK: - Exhaustive Cross-Width Parity Helpers (Scalar Double + SIMD2 / SIMD4 / SIMD8)

extension MPFRAuditExecutor {
    package struct UnaryEvaluators {
        package let eval1: (Double) -> Double
        package let eval2: (SIMD2<Double>) -> SIMD2<Double>
        package let eval4: (SIMD4<Double>) -> SIMD4<Double>
        package let eval8: (SIMD8<Double>) -> SIMD8<Double>

        package init(
            eval1: @escaping (Double) -> Double,
            eval2: @escaping (SIMD2<Double>) -> SIMD2<Double>,
            eval4: @escaping (SIMD4<Double>) -> SIMD4<Double>,
            eval8: @escaping (SIMD8<Double>) -> SIMD8<Double>
        ) {
            self.eval1 = eval1
            self.eval2 = eval2
            self.eval4 = eval4
            self.eval8 = eval8
        }
    }

    private struct BinaryEvaluators {
        let eval1: (Double, Double) -> Double
        let eval2: (SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>
        let eval4: (SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>
        let eval8: (SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>
    }

    private struct TernaryEvaluators {
        let eval1: (Double, Double, Double) -> Double
        let eval2: (SIMD2<Double>, SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>
        let eval4: (SIMD4<Double>, SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>
        let eval8: (SIMD8<Double>, SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>
    }

    private struct DualEvaluators {
        let eval1: (Double) -> (first: Double, second: Double)
        let eval2: (SIMD2<Double>) -> (first: SIMD2<Double>, second: SIMD2<Double>)
        let eval4: (SIMD4<Double>) -> (first: SIMD4<Double>, second: SIMD4<Double>)
        let eval8: (SIMD8<Double>) -> (first: SIMD8<Double>, second: SIMD8<Double>)
    }

    @inline(__always)
    private static func packLanes2(
        _ ll: SIMD2<Double>,
        _ lh: SIMD2<Double>,
        _ hl: SIMD2<Double>,
        _ hh: SIMD2<Double>
    ) -> SIMD8<Double> {
        SIMD8(
            lowHalf: SIMD4(lowHalf: ll, highHalf: lh),
            highHalf: SIMD4(lowHalf: hl, highHalf: hh)
        )
    }

    @inline(__always)
    private static func countLaneMismatches(_ lhs: SIMD8<Double>, _ rhs: SIMD8<Double>, lanes: Int) -> Int {
        var errors = 0
        for lane in 0..<lanes where !ieee754BitIdenticalOrBothNaN(lhs[lane], rhs[lane]) {
            errors += 1
        }
        return errors
    }

    @inline(__always)
    private static func countDualLaneMismatches(
        f8: SIMD8<Double>,
        s8: SIMD8<Double>,
        candFirst: SIMD8<Double>,
        candSecond: SIMD8<Double>,
        lanes: Int
    ) -> Int {
        var errors = 0
        for lane in 0..<lanes {
            let ok =
                ieee754BitIdenticalOrBothNaN(f8[lane], candFirst[lane])
                && ieee754BitIdenticalOrBothNaN(s8[lane], candSecond[lane])
            if !ok { errors += 1 }
        }
        return errors
    }

    @inline(__always)
    private static func countCrossWidthErrors(
        lanes: Int,
        scalarMatchesLane: (Int) -> Bool,
        lanes2Errors: () -> Int,
        lanes4Errors: () -> Int
    ) -> Int {
        var errors = 0
        for width in SIMDEvaluationWidth.allCases {
            switch width {
            case .scalar:
                for lane in 0..<lanes where !scalarMatchesLane(lane) {
                    errors += 1
                }

            case .vector(.lanes2):
                errors += lanes2Errors()

            case .vector(.lanes4):
                errors += lanes4Errors()

            case .vector(.lanes8):
                break
            }
        }
        return errors
    }

    private static func countUnaryCrossWidthErrors(
        v8: SIMD8<Double>,
        out8: SIMD8<Double>,
        lanes: Int,
        evaluators: UnaryEvaluators
    ) -> Int {
        Self.countCrossWidthErrors(
            lanes: lanes,
            scalarMatchesLane: { lane in
                ieee754BitIdenticalOrBothNaN(out8[lane], evaluators.eval1(v8[lane]))
            },
            lanes2Errors: {
                let r2 = Self.packLanes2(
                    evaluators.eval2(v8.lowHalf.lowHalf),
                    evaluators.eval2(v8.lowHalf.highHalf),
                    evaluators.eval2(v8.highHalf.lowHalf),
                    evaluators.eval2(v8.highHalf.highHalf)
                )
                return Self.countLaneMismatches(out8, r2, lanes: lanes)
            },
            lanes4Errors: {
                let r4 = SIMD8<Double>(
                    lowHalf: evaluators.eval4(v8.lowHalf),
                    highHalf: evaluators.eval4(v8.highHalf)
                )
                return Self.countLaneMismatches(out8, r4, lanes: lanes)
            }
        )
    }

    private static func countBinaryCrossWidthErrors(
        va8: SIMD8<Double>,
        vb8: SIMD8<Double>,
        out8: SIMD8<Double>,
        lanes: Int,
        evaluators: BinaryEvaluators
    ) -> Int {
        Self.countCrossWidthErrors(
            lanes: lanes,
            scalarMatchesLane: { lane in
                ieee754BitIdenticalOrBothNaN(out8[lane], evaluators.eval1(va8[lane], vb8[lane]))
            },
            lanes2Errors: {
                let r2 = Self.packLanes2(
                    evaluators.eval2(va8.lowHalf.lowHalf, vb8.lowHalf.lowHalf),
                    evaluators.eval2(va8.lowHalf.highHalf, vb8.lowHalf.highHalf),
                    evaluators.eval2(va8.highHalf.lowHalf, vb8.highHalf.lowHalf),
                    evaluators.eval2(va8.highHalf.highHalf, vb8.highHalf.highHalf)
                )
                return Self.countLaneMismatches(out8, r2, lanes: lanes)
            },
            lanes4Errors: {
                let r4 = SIMD8<Double>(
                    lowHalf: evaluators.eval4(va8.lowHalf, vb8.lowHalf),
                    highHalf: evaluators.eval4(va8.highHalf, vb8.highHalf)
                )
                return Self.countLaneMismatches(out8, r4, lanes: lanes)
            }
        )
    }

    private static func countTernaryCrossWidthErrors(
        vx8: SIMD8<Double>,
        vl8: SIMD8<Double>,
        vu8: SIMD8<Double>,
        out8: SIMD8<Double>,
        lanes: Int,
        evaluators: TernaryEvaluators
    ) -> Int {
        Self.countCrossWidthErrors(
            lanes: lanes,
            scalarMatchesLane: { lane in
                ieee754BitIdenticalOrBothNaN(out8[lane], evaluators.eval1(vx8[lane], vl8[lane], vu8[lane]))
            },
            lanes2Errors: {
                let r2 = Self.packLanes2(
                    evaluators.eval2(vx8.lowHalf.lowHalf, vl8.lowHalf.lowHalf, vu8.lowHalf.lowHalf),
                    evaluators.eval2(vx8.lowHalf.highHalf, vl8.lowHalf.highHalf, vu8.lowHalf.highHalf),
                    evaluators.eval2(vx8.highHalf.lowHalf, vl8.highHalf.lowHalf, vu8.highHalf.lowHalf),
                    evaluators.eval2(vx8.highHalf.highHalf, vl8.highHalf.highHalf, vu8.highHalf.highHalf)
                )
                return Self.countLaneMismatches(out8, r2, lanes: lanes)
            },
            lanes4Errors: {
                let r4 = SIMD8<Double>(
                    lowHalf: evaluators.eval4(vx8.lowHalf, vl8.lowHalf, vu8.lowHalf),
                    highHalf: evaluators.eval4(vx8.highHalf, vl8.highHalf, vu8.highHalf)
                )
                return Self.countLaneMismatches(out8, r4, lanes: lanes)
            }
        )
    }

    private static func countDualCrossWidthErrors(
        v8: SIMD8<Double>,
        f8: SIMD8<Double>,
        s8: SIMD8<Double>,
        lanes: Int,
        evaluators: DualEvaluators
    ) -> Int {
        Self.countCrossWidthErrors(
            lanes: lanes,
            scalarMatchesLane: { lane in
                let pair = evaluators.eval1(v8[lane])
                return ieee754BitIdenticalOrBothNaN(f8[lane], pair.first)
                    && ieee754BitIdenticalOrBothNaN(s8[lane], pair.second)
            },
            lanes2Errors: {
                let ll = evaluators.eval2(v8.lowHalf.lowHalf)
                let lh = evaluators.eval2(v8.lowHalf.highHalf)
                let hl = evaluators.eval2(v8.highHalf.lowHalf)
                let hh = evaluators.eval2(v8.highHalf.highHalf)
                return Self.countDualLaneMismatches(
                    f8: f8,
                    s8: s8,
                    candFirst: Self.packLanes2(ll.first, lh.first, hl.first, hh.first),
                    candSecond: Self.packLanes2(ll.second, lh.second, hl.second, hh.second),
                    lanes: lanes
                )
            },
            lanes4Errors: {
                let lo = evaluators.eval4(v8.lowHalf)
                let hi = evaluators.eval4(v8.highHalf)
                return Self.countDualLaneMismatches(
                    f8: f8,
                    s8: s8,
                    candFirst: SIMD8(lowHalf: lo.first, highHalf: hi.first),
                    candSecond: SIMD8(lowHalf: lo.second, highHalf: hi.second),
                    lanes: lanes
                )
            }
        )
    }
}
