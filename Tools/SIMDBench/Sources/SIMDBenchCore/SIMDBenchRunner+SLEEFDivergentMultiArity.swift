#if os(Linux)
    import CSLEEFBridge
    import Foundation
    import SwiftSIMDMath
    public import SwiftSIMDMathTestSupport

    extension SIMDBenchRunner {
        @inline(never)
        private static func makeBinaryBufCLoop(
            _ cFn:
                @escaping (
                    Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>
                ) -> Void,
            _ bTable: [SIMD8<Double>]
        ) -> (Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void {
            let bFlat = SIMDBenchDivergentTables.flatten(bTable)
            return { iters, mask, aPtr, outPtr in
                bFlat.withUnsafeBufferPointer { bPtr in
                    guard let bBase = bPtr.baseAddress else { return }
                    cFn(iters, mask, aPtr, bBase, outPtr)
                }
            }
        }

        @inline(never)
        private static func makeTernaryBufCLoop(
            _ cFn:
                @escaping (
                    Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                    UnsafeMutablePointer<Double>
                ) -> Void,
            _ bTable: [SIMD8<Double>],
            _ cTable: [SIMD8<Double>]
        ) -> (Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void {
            let bFlat = SIMDBenchDivergentTables.flatten(bTable)
            let cFlat = SIMDBenchDivergentTables.flatten(cTable)
            return { iters, mask, aPtr, outPtr in
                bFlat.withUnsafeBufferPointer { bPtr in
                    cFlat.withUnsafeBufferPointer { cPtr in
                        guard let bBase = bPtr.baseAddress, let cBase = cPtr.baseAddress else { return }
                        cFn(iters, mask, aPtr, bBase, cBase, outPtr)
                    }
                }
            }
        }

        public static func runDivergentBinaryBenchmark(
            _ op: SIMDBinaryOperation,
            isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            let expT = SIMDBenchDivergentTables.expTable
            let bT = SIMDBenchDivergentTables.binaryBTable
            switch op {
            case .pow:
                let powB = SIMDBenchDivergentTables.powExpTable
                return runLinuxBufferComparison(
                    label: op.rawValue, baseline: .sleef, iters: 250_000, isQuick: isQuick,
                    aTable: SIMDBenchDivergentTables.powBaseTable, bTable: powB,
                    swift: { SIMDMath.pow($0, $1) }, cLoop: makeBinaryBufCLoop(sleef_bench_buf_pow, powB)
                )

            case .atan2:
                return runLinuxBufferComparison(
                    label: op.rawValue, baseline: .sleef, iters: 500_000, isQuick: isQuick,
                    aTable: SIMDBenchDivergentTables.trigTable, bTable: bT,
                    swift: { SIMDMath.atan2($0, $1) }, cLoop: makeBinaryBufCLoop(sleef_bench_buf_atan2, bT)
                )

            case .hypot:
                return runLinuxBufferComparison(
                    label: op.rawValue, baseline: .sleef, iters: 1_000_000, isQuick: isQuick,
                    aTable: expT, bTable: bT,
                    swift: { SIMDMath.hypot($0, $1) }, cLoop: makeBinaryBufCLoop(sleef_bench_buf_hypot, bT)
                )

            case .min:
                return runLinuxBufferComparison(
                    label: op.rawValue, baseline: .sleef, iters: 5_000_000, isQuick: isQuick,
                    aTable: expT, bTable: bT,
                    swift: { SIMDMath.min($0, $1) }, cLoop: makeBinaryBufCLoop(sleef_bench_buf_min, bT)
                )

            case .max:
                return runLinuxBufferComparison(
                    label: op.rawValue, baseline: .sleef, iters: 5_000_000, isQuick: isQuick,
                    aTable: expT, bTable: bT,
                    swift: { SIMDMath.max($0, $1) }, cLoop: makeBinaryBufCLoop(sleef_bench_buf_max, bT)
                )

            case .minimum:
                return runLinuxBufferComparison(
                    label: op.rawValue, baseline: .neon, iters: 5_000_000, isQuick: isQuick,
                    aTable: expT, bTable: bT,
                    swift: { SIMDMath.minimum($0, $1) }, cLoop: makeBinaryBufCLoop(sleef_bench_buf_minimum, bT)
                )

            case .maximum:
                return runLinuxBufferComparison(
                    label: op.rawValue, baseline: .neon, iters: 5_000_000, isQuick: isQuick,
                    aTable: expT, bTable: bT,
                    swift: { SIMDMath.maximum($0, $1) }, cLoop: makeBinaryBufCLoop(sleef_bench_buf_maximum, bT)
                )

            case .step:
                return runLinuxBufferComparison(
                    label: op.rawValue, baseline: .neon, iters: 5_000_000, isQuick: isQuick,
                    aTable: expT, bTable: bT,
                    swift: { SIMDMath.step($0, edge: $1) }, cLoop: makeBinaryBufCLoop(sleef_bench_buf_step, bT)
                )
            }
        }

        public static func runDivergentTernaryBenchmark(
            _ op: SIMDTernaryOperation,
            isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            let expT = SIMDBenchDivergentTables.expTable
            let loT = SIMDBenchDivergentTables.ternaryLoTable
            let hiT = SIMDBenchDivergentTables.ternaryHiTable
            let tT = SIMDBenchDivergentTables.ternaryTTable
            switch op {
            case .clamp:
                return runLinuxBufferComparison(
                    label: op.rawValue, iters: 5_000_000, isQuick: isQuick,
                    aTable: expT, bTable: loT, cTable: hiT,
                    swift: { SIMDMath.clamp($0, min: $1, max: $2) },
                    cLoop: makeTernaryBufCLoop(sleef_bench_buf_clamp, loT, hiT)
                )

            case .clampPropagating:
                return runLinuxBufferComparison(
                    label: op.rawValue, iters: 5_000_000, isQuick: isQuick,
                    aTable: expT, bTable: loT, cTable: hiT,
                    swift: { SIMDMath.clampPropagating($0, min: $1, max: $2) },
                    cLoop: makeTernaryBufCLoop(sleef_bench_buf_clampPropagating, loT, hiT)
                )

            case .mix:
                let bT = SIMDBenchDivergentTables.binaryBTable
                return runLinuxBufferComparison(
                    label: op.rawValue, iters: 5_000_000, isQuick: isQuick,
                    aTable: expT, bTable: bT, cTable: tT,
                    swift: { SIMDMath.mix($0, $1, t: $2) },
                    cLoop: makeTernaryBufCLoop(sleef_bench_buf_mix, bT, tT)
                )

            case .smoothstep:
                return runLinuxBufferComparison(
                    label: op.rawValue, iters: 2_000_000, isQuick: isQuick,
                    aTable: expT, bTable: loT, cTable: hiT,
                    swift: { SIMDMath.smoothstep($0, edge0: $1, edge1: $2) },
                    cLoop: makeTernaryBufCLoop(sleef_bench_buf_smoothstep, loT, hiT)
                )
            }
        }

        public static func runDivergentDualUnaryBenchmark(
            _ op: SIMDDualUnaryOperation,
            isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            let trigT = SIMDBenchDivergentTables.trigTable
            switch op {
            case .sincos:
                return runLinuxBufferComparison(
                    label: op.rawValue, baseline: .sleef, iters: 500_000, isQuick: isQuick,
                    table: trigT, maxInitAbsTol: 1.0e-13,
                    swift: { x in
                        let (s, c) = SIMDMath.sincos(x)
                        return s + c
                    },
                    cLoop: sleef_bench_buf_sincos
                )

            case .sincospi:
                return runLinuxBufferComparison(
                    label: op.rawValue, baseline: .sleef, iters: 500_000, isQuick: isQuick,
                    table: trigT, maxInitAbsTol: 1.0e-13,
                    swift: { x in
                        let (s, c) = SIMDMath.sincospi(x)
                        return s + c
                    },
                    cLoop: sleef_bench_buf_sincospi
                )
            }
        }
    }
#endif
