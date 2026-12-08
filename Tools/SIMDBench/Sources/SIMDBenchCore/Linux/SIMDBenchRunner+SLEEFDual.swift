#if os(Linux)
    import CSLEEFBridge
    import Foundation
    import SwiftSIMDMath
    public import SwiftSIMDMathTestSupport

    extension SIMDBenchRunner {
        public static func runDualUnaryBenchmark(
            _ op: SIMDDualUnaryOperation, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            runWidthDualUnaryBenchmark(op, width: .lanes8, mode: .coherent, isQuick: isQuick)
        }

        public static func runDivergentDualUnaryBenchmark(
            _ op: SIMDDualUnaryOperation, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            runWidthDualUnaryBenchmark(op, width: .lanes8, mode: .divergent, isQuick: isQuick)
        }

        public static func runWidthDualUnaryBenchmark(
            _ op: SIMDDualUnaryOperation, width: SIMDVectorWidth, mode: SIMDBenchMode, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            switch width {
            case .lanes2: return runSLEEFDual2(op, mode: mode, isQuick: isQuick)
            case .lanes4: return runSLEEFDual4(op, mode: mode, isQuick: isQuick)
            case .lanes8: return runSLEEFDual8(op, mode: mode, isQuick: isQuick)
            }
        }

        private static func runSLEEFDual2(
            _ op: SIMDDualUnaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let spec = WidthBenchSpec(op.rawValue, mode: mode, iters: 500_000, isQuick: isQuick, maxInitAbsTol: 1.0e-13)
            let trigT = SIMDBenchDivergentTables.trigTable
            return switch op {
            case .sincos:
                runLinuxUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD2<Double>) in
                        let (s, c) = SIMDMath.sincos(x)
                        return s + c
                    },
                    cLoop: sleef_bench_sincos, cBufLoop: sleef_bench_buf_sincos
                )

            case .sincospi:
                runLinuxUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD2<Double>) in
                        let (s, c) = SIMDMath.sincospi(x)
                        return s + c
                    },
                    cLoop: sleef_bench_sincospi, cBufLoop: sleef_bench_buf_sincospi
                )
            }
        }

        private static func runSLEEFDual4(
            _ op: SIMDDualUnaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let spec = WidthBenchSpec(op.rawValue, mode: mode, iters: 500_000, isQuick: isQuick, maxInitAbsTol: 1.0e-13)
            let trigT = SIMDBenchDivergentTables.trigTable
            return switch op {
            case .sincos:
                runLinuxUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD4<Double>) in
                        let (s, c) = SIMDMath.sincos(x)
                        return s + c
                    },
                    cLoop: sleef_bench_sincos, cBufLoop: sleef_bench_buf_sincos
                )

            case .sincospi:
                runLinuxUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD4<Double>) in
                        let (s, c) = SIMDMath.sincospi(x)
                        return s + c
                    },
                    cLoop: sleef_bench_sincospi, cBufLoop: sleef_bench_buf_sincospi
                )
            }
        }

        private static func runSLEEFDual8(
            _ op: SIMDDualUnaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let spec = WidthBenchSpec(op.rawValue, mode: mode, iters: 500_000, isQuick: isQuick, maxInitAbsTol: 1.0e-13)
            let trigT = SIMDBenchDivergentTables.trigTable
            return switch op {
            case .sincos:
                runLinuxUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD8<Double>) in
                        let (s, c) = SIMDMath.sincos(x)
                        return s + c
                    },
                    cLoop: sleef_bench_sincos, cBufLoop: sleef_bench_buf_sincos
                )

            case .sincospi:
                runLinuxUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD8<Double>) in
                        let (s, c) = SIMDMath.sincospi(x)
                        return s + c
                    },
                    cLoop: sleef_bench_sincospi, cBufLoop: sleef_bench_buf_sincospi
                )
            }
        }
    }
#endif
