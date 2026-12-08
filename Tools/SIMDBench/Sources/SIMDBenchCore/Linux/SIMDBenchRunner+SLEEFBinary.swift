#if os(Linux)
    import CSLEEFBridge
    import Foundation
    import SwiftSIMDMath
    public import SwiftSIMDMathTestSupport

    extension SIMDBenchRunner {
        public static func runBinaryBenchmark(
            _ op: SIMDBinaryOperation, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            runWidthBinaryBenchmark(op, width: .lanes8, mode: .coherent, isQuick: isQuick)
        }

        public static func runDivergentBinaryBenchmark(
            _ op: SIMDBinaryOperation, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            runWidthBinaryBenchmark(op, width: .lanes8, mode: .divergent, isQuick: isQuick)
        }

        public static func runWidthBinaryBenchmark(
            _ op: SIMDBinaryOperation, width: SIMDVectorWidth, mode: SIMDBenchMode, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            switch width {
            case .lanes2: return runSLEEFBinary2(op, mode: mode, isQuick: isQuick)
            case .lanes4: return runSLEEFBinary4(op, mode: mode, isQuick: isQuick)
            case .lanes8: return runSLEEFBinary8(op, mode: mode, isQuick: isQuick)
            }
        }

        private static func runSLEEFBinary2(
            _ op: SIMDBinaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let n = op.rawValue
            let expT = SIMDBenchDivergentTables.expTable
            let bT = SIMDBenchDivergentTables.binaryBTable
            @inline(__always)
            func run(
                baseline: SIMDBaselineKind = .sleef, iters: Int = 5_000_000,
                a: SIMD8<Double> = expInput, b: SIMD8<Double> = minMaxB,
                aT: [SIMD8<Double>] = expT, bT: [SIMD8<Double>] = bT,
                _ s: (SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>,
                _ c: (Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void,
                _ cb: (
                    Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>
                ) -> Void
            ) -> SIMDBenchmarkOutcome {
                runLinuxBinary(
                    WidthBenchSpec(n, mode: mode, iters: iters, isQuick: isQuick),
                    baseline: baseline, aInit: a, bInit: b, aTable: aT, bTable: bT,
                    swift: s, cLoop: c, cBufLoop: cb
                )
            }
            return switch op {
            case .pow:
                run(
                    iters: 250_000, a: powBase, b: powExp,
                    aT: SIMDBenchDivergentTables.powBaseTable, bT: SIMDBenchDivergentTables.powExpTable,
                    { SIMDMath.pow($0, $1) }, sleef_bench_pow, sleef_bench_buf_pow
                )

            case .atan2:
                run(
                    iters: 500_000, a: trigInput, aT: SIMDBenchDivergentTables.trigTable,
                    { SIMDMath.atan2($0, $1) }, sleef_bench_atan2, sleef_bench_buf_atan2
                )

            case .hypot: run(iters: 1_000_000, { SIMDMath.hypot($0, $1) }, sleef_bench_hypot, sleef_bench_buf_hypot)
            case .min: run({ SIMDMath.min($0, $1) }, sleef_bench_min, sleef_bench_buf_min)
            case .max: run({ SIMDMath.max($0, $1) }, sleef_bench_max, sleef_bench_buf_max)

            case .minimum:
                run(baseline: .neon, { SIMDMath.minimum($0, $1) }, sleef_bench_minimum, sleef_bench_buf_minimum)

            case .maximum:
                run(baseline: .neon, { SIMDMath.maximum($0, $1) }, sleef_bench_maximum, sleef_bench_buf_maximum)

            case .step: run(baseline: .neon, { SIMDMath.step($0, edge: $1) }, sleef_bench_step, sleef_bench_buf_step)
            }
        }

        private static func runSLEEFBinary4(
            _ op: SIMDBinaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let n = op.rawValue
            let expT = SIMDBenchDivergentTables.expTable
            let bT = SIMDBenchDivergentTables.binaryBTable
            @inline(__always)
            func run(
                baseline: SIMDBaselineKind = .sleef, iters: Int = 5_000_000,
                a: SIMD8<Double> = expInput, b: SIMD8<Double> = minMaxB,
                aT: [SIMD8<Double>] = expT, bT: [SIMD8<Double>] = bT,
                _ s: (SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>,
                _ c: (Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void,
                _ cb: (
                    Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>
                ) -> Void
            ) -> SIMDBenchmarkOutcome {
                runLinuxBinary(
                    WidthBenchSpec(n, mode: mode, iters: iters, isQuick: isQuick),
                    baseline: baseline, aInit: a, bInit: b, aTable: aT, bTable: bT,
                    swift: s, cLoop: c, cBufLoop: cb
                )
            }
            return switch op {
            case .pow:
                run(
                    iters: 250_000, a: powBase, b: powExp,
                    aT: SIMDBenchDivergentTables.powBaseTable, bT: SIMDBenchDivergentTables.powExpTable,
                    { SIMDMath.pow($0, $1) }, sleef_bench_pow, sleef_bench_buf_pow
                )

            case .atan2:
                run(
                    iters: 500_000, a: trigInput, aT: SIMDBenchDivergentTables.trigTable,
                    { SIMDMath.atan2($0, $1) }, sleef_bench_atan2, sleef_bench_buf_atan2
                )

            case .hypot: run(iters: 1_000_000, { SIMDMath.hypot($0, $1) }, sleef_bench_hypot, sleef_bench_buf_hypot)
            case .min: run({ SIMDMath.min($0, $1) }, sleef_bench_min, sleef_bench_buf_min)
            case .max: run({ SIMDMath.max($0, $1) }, sleef_bench_max, sleef_bench_buf_max)

            case .minimum:
                run(baseline: .neon, { SIMDMath.minimum($0, $1) }, sleef_bench_minimum, sleef_bench_buf_minimum)

            case .maximum:
                run(baseline: .neon, { SIMDMath.maximum($0, $1) }, sleef_bench_maximum, sleef_bench_buf_maximum)

            case .step: run(baseline: .neon, { SIMDMath.step($0, edge: $1) }, sleef_bench_step, sleef_bench_buf_step)
            }
        }

        private static func runSLEEFBinary8(
            _ op: SIMDBinaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let n = op.rawValue
            let expT = SIMDBenchDivergentTables.expTable
            let bT = SIMDBenchDivergentTables.binaryBTable
            @inline(__always)
            func run(
                baseline: SIMDBaselineKind = .sleef, iters: Int = 5_000_000,
                a: SIMD8<Double> = expInput, b: SIMD8<Double> = minMaxB,
                aT: [SIMD8<Double>] = expT, bT: [SIMD8<Double>] = bT,
                _ s: (SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>,
                _ c: (Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void,
                _ cb: (
                    Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>
                ) -> Void
            ) -> SIMDBenchmarkOutcome {
                runLinuxBinary(
                    WidthBenchSpec(n, mode: mode, iters: iters, isQuick: isQuick),
                    baseline: baseline, aInit: a, bInit: b, aTable: aT, bTable: bT,
                    swift: s, cLoop: c, cBufLoop: cb
                )
            }
            return switch op {
            case .pow:
                run(
                    iters: 250_000, a: powBase, b: powExp,
                    aT: SIMDBenchDivergentTables.powBaseTable, bT: SIMDBenchDivergentTables.powExpTable,
                    { SIMDMath.pow($0, $1) }, sleef_bench_pow, sleef_bench_buf_pow
                )

            case .atan2:
                run(
                    iters: 500_000, a: trigInput, aT: SIMDBenchDivergentTables.trigTable,
                    { SIMDMath.atan2($0, $1) }, sleef_bench_atan2, sleef_bench_buf_atan2
                )

            case .hypot: run(iters: 1_000_000, { SIMDMath.hypot($0, $1) }, sleef_bench_hypot, sleef_bench_buf_hypot)
            case .min: run({ SIMDMath.min($0, $1) }, sleef_bench_min, sleef_bench_buf_min)
            case .max: run({ SIMDMath.max($0, $1) }, sleef_bench_max, sleef_bench_buf_max)

            case .minimum:
                run(baseline: .neon, { SIMDMath.minimum($0, $1) }, sleef_bench_minimum, sleef_bench_buf_minimum)

            case .maximum:
                run(baseline: .neon, { SIMDMath.maximum($0, $1) }, sleef_bench_maximum, sleef_bench_buf_maximum)

            case .step: run(baseline: .neon, { SIMDMath.step($0, edge: $1) }, sleef_bench_step, sleef_bench_buf_step)
            }
        }
    }
#endif
