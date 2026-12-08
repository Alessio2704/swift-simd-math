#if os(Linux)
    import CSLEEFBridge
    import Foundation
    import SwiftSIMDMath
    public import SwiftSIMDMathTestSupport

    extension SIMDBenchRunner {
        public static func runTernaryBenchmark(
            _ op: SIMDTernaryOperation, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            runWidthTernaryBenchmark(op, width: .lanes8, mode: .coherent, isQuick: isQuick)
        }

        public static func runDivergentTernaryBenchmark(
            _ op: SIMDTernaryOperation, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            runWidthTernaryBenchmark(op, width: .lanes8, mode: .divergent, isQuick: isQuick)
        }

        public static func runWidthTernaryBenchmark(
            _ op: SIMDTernaryOperation, width: SIMDVectorWidth, mode: SIMDBenchMode, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            switch width {
            case .lanes2: return runSLEEFTernary2(op, mode: mode, isQuick: isQuick)
            case .lanes4: return runSLEEFTernary4(op, mode: mode, isQuick: isQuick)
            case .lanes8: return runSLEEFTernary8(op, mode: mode, isQuick: isQuick)
            }
        }

        private static func runSLEEFTernary2(
            _ op: SIMDTernaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let n = op.rawValue
            let lo = SIMD8<Double>(repeating: -3.0)
            let hi = SIMD8<Double>(repeating: 4.0)
            let expT = SIMDBenchDivergentTables.expTable
            let loT = SIMDBenchDivergentTables.ternaryLoTable
            let hiT = SIMDBenchDivergentTables.ternaryHiTable
            let tT = SIMDBenchDivergentTables.ternaryTTable
            @inline(__always)
            func run(
                iters: Int = 5_000_000, b: SIMD8<Double> = lo, c: SIMD8<Double> = hi,
                bT: [SIMD8<Double>] = loT, cT: [SIMD8<Double>] = hiT,
                _ s: (SIMD2<Double>, SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>,
                _ cl: (
                    Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                    UnsafeMutablePointer<Double>
                ) -> Void,
                _ cb: (
                    Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                    UnsafeMutablePointer<Double>
                ) -> Void
            ) -> SIMDBenchmarkOutcome {
                runLinuxTernary(
                    WidthBenchSpec(n, mode: mode, iters: iters, isQuick: isQuick),
                    inputs: (expInput, b, c), tables: (expT, bT, cT), swift: s, cLoop: cl, cBufLoop: cb
                )
            }
            return switch op {
            case .clamp: run({ SIMDMath.clamp($0, min: $1, max: $2) }, sleef_bench_clamp, sleef_bench_buf_clamp)

            case .clampPropagating:
                run(
                    { SIMDMath.clampPropagating($0, min: $1, max: $2) },
                    sleef_bench_clampPropagating, sleef_bench_buf_clampPropagating
                )

            case .mix:
                run(
                    b: minMaxB, c: unitTurns, bT: SIMDBenchDivergentTables.binaryBTable, cT: tT,
                    { SIMDMath.mix($0, $1, t: $2) }, sleef_bench_mix, sleef_bench_buf_mix
                )

            case .smoothstep:
                run(
                    iters: 2_000_000, { SIMDMath.smoothstep($0, edge0: $1, edge1: $2) },
                    sleef_bench_smoothstep, sleef_bench_buf_smoothstep
                )
            }
        }

        private static func runSLEEFTernary4(
            _ op: SIMDTernaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let n = op.rawValue
            let lo = SIMD8<Double>(repeating: -3.0)
            let hi = SIMD8<Double>(repeating: 4.0)
            let expT = SIMDBenchDivergentTables.expTable
            let loT = SIMDBenchDivergentTables.ternaryLoTable
            let hiT = SIMDBenchDivergentTables.ternaryHiTable
            let tT = SIMDBenchDivergentTables.ternaryTTable
            @inline(__always)
            func run(
                iters: Int = 5_000_000, b: SIMD8<Double> = lo, c: SIMD8<Double> = hi,
                bT: [SIMD8<Double>] = loT, cT: [SIMD8<Double>] = hiT,
                _ s: (SIMD4<Double>, SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>,
                _ cl: (
                    Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                    UnsafeMutablePointer<Double>
                ) -> Void,
                _ cb: (
                    Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                    UnsafeMutablePointer<Double>
                ) -> Void
            ) -> SIMDBenchmarkOutcome {
                runLinuxTernary(
                    WidthBenchSpec(n, mode: mode, iters: iters, isQuick: isQuick),
                    inputs: (expInput, b, c), tables: (expT, bT, cT), swift: s, cLoop: cl, cBufLoop: cb
                )
            }
            return switch op {
            case .clamp: run({ SIMDMath.clamp($0, min: $1, max: $2) }, sleef_bench_clamp, sleef_bench_buf_clamp)

            case .clampPropagating:
                run(
                    { SIMDMath.clampPropagating($0, min: $1, max: $2) },
                    sleef_bench_clampPropagating, sleef_bench_buf_clampPropagating
                )

            case .mix:
                run(
                    b: minMaxB, c: unitTurns, bT: SIMDBenchDivergentTables.binaryBTable, cT: tT,
                    { SIMDMath.mix($0, $1, t: $2) }, sleef_bench_mix, sleef_bench_buf_mix
                )

            case .smoothstep:
                run(
                    iters: 2_000_000, { SIMDMath.smoothstep($0, edge0: $1, edge1: $2) },
                    sleef_bench_smoothstep, sleef_bench_buf_smoothstep
                )
            }
        }

        private static func runSLEEFTernary8(
            _ op: SIMDTernaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let n = op.rawValue
            let lo = SIMD8<Double>(repeating: -3.0)
            let hi = SIMD8<Double>(repeating: 4.0)
            let expT = SIMDBenchDivergentTables.expTable
            let loT = SIMDBenchDivergentTables.ternaryLoTable
            let hiT = SIMDBenchDivergentTables.ternaryHiTable
            let tT = SIMDBenchDivergentTables.ternaryTTable
            @inline(__always)
            func run(
                iters: Int = 5_000_000, b: SIMD8<Double> = lo, c: SIMD8<Double> = hi,
                bT: [SIMD8<Double>] = loT, cT: [SIMD8<Double>] = hiT,
                _ s: (SIMD8<Double>, SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>,
                _ cl: (
                    Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                    UnsafeMutablePointer<Double>
                ) -> Void,
                _ cb: (
                    Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                    UnsafeMutablePointer<Double>
                ) -> Void
            ) -> SIMDBenchmarkOutcome {
                runLinuxTernary(
                    WidthBenchSpec(n, mode: mode, iters: iters, isQuick: isQuick),
                    inputs: (expInput, b, c), tables: (expT, bT, cT), swift: s, cLoop: cl, cBufLoop: cb
                )
            }
            return switch op {
            case .clamp: run({ SIMDMath.clamp($0, min: $1, max: $2) }, sleef_bench_clamp, sleef_bench_buf_clamp)

            case .clampPropagating:
                run(
                    { SIMDMath.clampPropagating($0, min: $1, max: $2) },
                    sleef_bench_clampPropagating, sleef_bench_buf_clampPropagating
                )

            case .mix:
                run(
                    b: minMaxB, c: unitTurns, bT: SIMDBenchDivergentTables.binaryBTable, cT: tT,
                    { SIMDMath.mix($0, $1, t: $2) }, sleef_bench_mix, sleef_bench_buf_mix
                )

            case .smoothstep:
                run(
                    iters: 2_000_000, { SIMDMath.smoothstep($0, edge0: $1, edge1: $2) },
                    sleef_bench_smoothstep, sleef_bench_buf_smoothstep
                )
            }
        }
    }
#endif
