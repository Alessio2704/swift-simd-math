#if os(Linux)
    import Foundation
    public import SwiftSIMDMathTestSupport

    extension SIMDBenchRunner {
        public static func runUnaryBenchmark(
            _ op: SIMDUnaryOperation, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            runWidthUnaryBenchmark(op, width: .lanes8, mode: .coherent, isQuick: isQuick)
        }

        public static func runDivergentUnaryBenchmark(
            _ op: SIMDUnaryOperation, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            runWidthUnaryBenchmark(op, width: .lanes8, mode: .divergent, isQuick: isQuick)
        }

        public static func runWidthUnaryBenchmark(
            _ op: SIMDUnaryOperation, width: SIMDVectorWidth, mode: SIMDBenchMode, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            switch width {
            case .lanes2: return runSLEEFUnary2(op, mode: mode, isQuick: isQuick)
            case .lanes4: return runSLEEFUnary4(op, mode: mode, isQuick: isQuick)
            case .lanes8: return runSLEEFUnary8(op, mode: mode, isQuick: isQuick)
            }
        }
    }
#endif
