public import SwiftSIMDMathTestSupport

// MARK: - Compile-Time Exhaustive Category-Level Parallel MPFR Audit Dispatch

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

    static func bitIdenticalOrBothNaN(_ lhs: Double, _ rhs: Double) -> Bool {
        if lhs.isNaN, rhs.isNaN { return true }
        return lhs.bitPattern == rhs.bitPattern
    }
}
