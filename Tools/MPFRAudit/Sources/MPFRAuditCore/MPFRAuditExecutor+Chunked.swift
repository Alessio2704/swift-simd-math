import SwiftSIMDMathTestSupport

// MARK: - Intra-Op Chunked Parallelism & Zero-Allocation SIMD8 Loaders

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
    package static let parallelChunkSize = 131_072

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

    static func buildScorecard(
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
