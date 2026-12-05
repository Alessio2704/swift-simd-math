import SwiftSIMDMath
public import SwiftSIMDMathTestSupport

extension SIMDBenchRunner {
    public static func runAll(isQuick: Bool = false, retryBelowRatio: Double = 0.0) -> [SIMDBenchmarkOutcome] {
        var outcomes: [SIMDBenchmarkOutcome] = []
        outcomes.reserveCapacity(SIMDOperationCategory.totalOperationCount)
        for category in SIMDOperationCategory.allCases {
            switch category {
            case .unary:
                for op in SIMDUnaryOperation.allCases {
                    outcomes.append(
                        withRetry(retryBelowRatio: retryBelowRatio, isQuick: isQuick) {
                            runUnaryBenchmark(op, isQuick: isQuick)
                        })
                }

            case .binary:
                for op in SIMDBinaryOperation.allCases {
                    outcomes.append(
                        withRetry(retryBelowRatio: retryBelowRatio, isQuick: isQuick) {
                            runBinaryBenchmark(op, isQuick: isQuick)
                        })
                }

            case .ternary:
                for op in SIMDTernaryOperation.allCases {
                    outcomes.append(
                        withRetry(retryBelowRatio: retryBelowRatio, isQuick: isQuick) {
                            runTernaryBenchmark(op, isQuick: isQuick)
                        })
                }

            case .dualUnary:
                for op in SIMDDualUnaryOperation.allCases {
                    outcomes.append(
                        withRetry(retryBelowRatio: retryBelowRatio, isQuick: isQuick) {
                            runDualUnaryBenchmark(op, isQuick: isQuick)
                        })
                }
            }
        }
        return outcomes
    }

    private static func withRetry(
        retryBelowRatio: Double,
        isQuick: Bool,
        run: () -> SIMDBenchmarkOutcome
    ) -> SIMDBenchmarkOutcome {
        let first = run()
        if !isQuick, retryBelowRatio > 0.0, first.ratio < retryBelowRatio {
            return run()
        }
        return first
    }

    public static func benchmarkedOperationNames(for category: SIMDOperationCategory) -> [String] {
        switch category {
        case .unary:
            let _: (SIMDUnaryOperation, Bool) -> SIMDBenchmarkOutcome = Self.runUnaryBenchmark
            return SIMDUnaryOperation.allCases.map(\.rawValue)

        case .binary:
            let _: (SIMDBinaryOperation, Bool) -> SIMDBenchmarkOutcome = Self.runBinaryBenchmark
            return SIMDBinaryOperation.allCases.map(\.rawValue)

        case .ternary:
            let _: (SIMDTernaryOperation, Bool) -> SIMDBenchmarkOutcome = Self.runTernaryBenchmark
            return SIMDTernaryOperation.allCases.map(\.rawValue)

        case .dualUnary:
            let _: (SIMDDualUnaryOperation, Bool) -> SIMDBenchmarkOutcome = Self.runDualUnaryBenchmark
            return SIMDDualUnaryOperation.allCases.map(\.rawValue)
        }
    }
}
