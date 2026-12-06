#if os(Linux)
    import CSLEEFBridge
    import Foundation
    import SwiftSIMDMath
    public import SwiftSIMDMathTestSupport

    extension SIMDBenchRunner {
        @inline(never)
        private static func makeBinaryCLoop(
            _ cFn:
                @escaping (Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void,
            _ secondV: SIMD8<Double>
        ) -> (Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void {
            let secondArr = simdToArray(secondV)
            return { count, inPtr, outPtr in
                secondArr.withUnsafeBufferPointer { bPtr in
                    guard let bBase = bPtr.baseAddress else { return }
                    cFn(count, inPtr, bBase, outPtr)
                }
            }
        }

        @inline(never)
        private static func makeTernaryCLoop(
            _ cFn:
                @escaping (
                    Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                    UnsafeMutablePointer<Double>
                ) -> Void,
            _ secondV: SIMD8<Double>,
            _ thirdV: SIMD8<Double>
        ) -> (Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void {
            let secondArr = simdToArray(secondV)
            let thirdArr = simdToArray(thirdV)
            return { count, inPtr, outPtr in
                secondArr.withUnsafeBufferPointer { bPtr in
                    thirdArr.withUnsafeBufferPointer { cPtr in
                        guard let bBase = bPtr.baseAddress, let cBase = cPtr.baseAddress else { return }
                        cFn(count, inPtr, bBase, cBase, outPtr)
                    }
                }
            }
        }

        public static func runBinaryBenchmark(
            _ op: SIMDBinaryOperation,
            isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            let b = minMaxB
            switch op {
            case .pow:
                let expV = powExp
                return runComparison(
                    label: op.rawValue, baseline: .sleef, iters: 250_000, isQuick: isQuick, initV: powBase,
                    swift: { SIMDMath.pow($0, expV) }, cLoop: makeBinaryCLoop(sleef_bench_pow, expV)
                )

            case .atan2:
                return runComparison(
                    label: op.rawValue, baseline: .sleef, iters: 500_000, isQuick: isQuick, initV: trigInput,
                    swift: { SIMDMath.atan2($0, b) }, cLoop: makeBinaryCLoop(sleef_bench_atan2, b)
                )

            case .hypot:
                return runComparison(
                    label: op.rawValue, baseline: .sleef, iters: 1_000_000, isQuick: isQuick, initV: expInput,
                    swift: { SIMDMath.hypot($0, b) }, cLoop: makeBinaryCLoop(sleef_bench_hypot, b)
                )

            case .min:
                return runComparison(
                    label: op.rawValue, baseline: .sleef, iters: 5_000_000, isQuick: isQuick, initV: expInput,
                    swift: { SIMDMath.min($0, b) }, cLoop: makeBinaryCLoop(sleef_bench_min, b)
                )

            case .max:
                return runComparison(
                    label: op.rawValue, baseline: .sleef, iters: 5_000_000, isQuick: isQuick, initV: expInput,
                    swift: { SIMDMath.max($0, b) }, cLoop: makeBinaryCLoop(sleef_bench_max, b)
                )

            case .minimum:
                return runComparison(
                    label: op.rawValue, baseline: .neon, iters: 5_000_000, isQuick: isQuick, initV: expInput,
                    swift: { SIMDMath.minimum($0, b) }, cLoop: makeBinaryCLoop(sleef_bench_minimum, b)
                )

            case .maximum:
                return runComparison(
                    label: op.rawValue, baseline: .neon, iters: 5_000_000, isQuick: isQuick, initV: expInput,
                    swift: { SIMDMath.maximum($0, b) }, cLoop: makeBinaryCLoop(sleef_bench_maximum, b)
                )

            case .step:
                return runComparison(
                    label: op.rawValue, baseline: .neon, iters: 5_000_000, isQuick: isQuick, initV: expInput,
                    swift: { SIMDMath.step($0, edge: b) }, cLoop: makeBinaryCLoop(sleef_bench_step, b)
                )
            }
        }

        public static func runTernaryBenchmark(
            _ op: SIMDTernaryOperation,
            isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            let lo = SIMD8<Double>(repeating: -3.0)
            let hi = SIMD8<Double>(repeating: 4.0)
            let t = unitTurns
            switch op {
            case .clamp:
                return runComparison(
                    label: op.rawValue, baseline: .neon, iters: 5_000_000, isQuick: isQuick, initV: expInput,
                    swift: { SIMDMath.clamp($0, min: lo, max: hi) },
                    cLoop: makeTernaryCLoop(sleef_bench_clamp, lo, hi)
                )

            case .clampPropagating:
                return runComparison(
                    label: op.rawValue, baseline: .neon, iters: 5_000_000, isQuick: isQuick, initV: expInput,
                    swift: { SIMDMath.clampPropagating($0, min: lo, max: hi) },
                    cLoop: makeTernaryCLoop(sleef_bench_clampPropagating, lo, hi)
                )

            case .mix:
                return runComparison(
                    label: op.rawValue, baseline: .neon, iters: 5_000_000, isQuick: isQuick, initV: expInput,
                    swift: { SIMDMath.mix($0, minMaxB, t: t) },
                    cLoop: makeTernaryCLoop(sleef_bench_mix, minMaxB, t)
                )

            case .smoothstep:
                return runComparison(
                    label: op.rawValue, baseline: .neon, iters: 2_000_000, isQuick: isQuick, initV: expInput,
                    swift: { SIMDMath.smoothstep($0, edge0: lo, edge1: hi) },
                    cLoop: makeTernaryCLoop(sleef_bench_smoothstep, lo, hi)
                )
            }
        }

        public static func runDualUnaryBenchmark(
            _ op: SIMDDualUnaryOperation,
            isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            switch op {
            case .sincos:
                return runComparison(
                    label: op.rawValue, baseline: .sleef, iters: 500_000, isQuick: isQuick, initV: trigInput,
                    maxInitAbsTol: 1.0e-13,
                    swift: { x in
                        let (s, c) = SIMDMath.sincos(x)
                        return s + c
                    },
                    cLoop: sleef_bench_sincos
                )

            case .sincospi:
                return runComparison(
                    label: op.rawValue, baseline: .sleef, iters: 500_000, isQuick: isQuick, initV: trigInput,
                    maxInitAbsTol: 1.0e-13,
                    swift: { x in
                        let (s, c) = SIMDMath.sincospi(x)
                        return s + c
                    },
                    cLoop: sleef_bench_sincospi
                )
            }
        }
    }
#endif
