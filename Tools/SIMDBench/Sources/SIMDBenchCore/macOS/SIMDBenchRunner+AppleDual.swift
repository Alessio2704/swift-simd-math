#if canImport(simd)
    import Foundation
    import SwiftSIMDMath
    public import SwiftSIMDMathTestSupport
    import simd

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
            case .lanes2: return runAppleDual2(op, mode: mode, isQuick: isQuick)
            case .lanes4: return runAppleDual4(op, mode: mode, isQuick: isQuick)
            case .lanes8: return runAppleDual8(op, mode: mode, isQuick: isQuick)
            }
        }

        @inline(__always)
        private static func runAppleDual2(
            _ op: SIMDDualUnaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let spec = WidthBenchSpec(op.rawValue, mode: mode, iters: 500_000, isQuick: isQuick, maxInitAbsTol: 1.0e-13)
            let trigT = SIMDBenchDivergentTables.trigTable
            return switch op {
            case .sincos:
                runWidthUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD2<Double>) in
                        let (s, c) = SIMDMath.sincos(x)
                        return s + c
                    },
                    apple: { (x: SIMD2<Double>) in
                        let r = simd.sincos(x)
                        return r.sin + r.cos
                    }
                )

            case .sincospi:
                runWidthUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD2<Double>) in
                        let (s, c) = SIMDMath.sincospi(x)
                        return s + c
                    },
                    apple: { (x: SIMD2<Double>) in
                        let r = simd.sincospi(x)
                        return r.sin + r.cos
                    }
                )
            }
        }

        @inline(__always)
        private static func runAppleDual4(
            _ op: SIMDDualUnaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let spec = WidthBenchSpec(op.rawValue, mode: mode, iters: 500_000, isQuick: isQuick, maxInitAbsTol: 1.0e-13)
            let trigT = SIMDBenchDivergentTables.trigTable
            return switch op {
            case .sincos:
                runWidthUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD4<Double>) in
                        let (s, c) = SIMDMath.sincos(x)
                        return s + c
                    },
                    apple: { (x: SIMD4<Double>) in
                        let r = simd.sincos(x)
                        return r.sin + r.cos
                    }
                )

            case .sincospi:
                runWidthUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD4<Double>) in
                        let (s, c) = SIMDMath.sincospi(x)
                        return s + c
                    },
                    apple: { (x: SIMD4<Double>) in
                        let r = simd.sincospi(x)
                        return r.sin + r.cos
                    }
                )
            }
        }

        private static func runAppleDual8(
            _ op: SIMDDualUnaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let spec = WidthBenchSpec(op.rawValue, mode: mode, iters: 500_000, isQuick: isQuick, maxInitAbsTol: 1.0e-13)
            let trigT = SIMDBenchDivergentTables.trigTable
            return switch op {
            case .sincos:
                runWidthUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD8<Double>) in
                        let (s, c) = SIMDMath.sincos(x)
                        return s + c
                    },
                    apple: { (x: SIMD8<Double>) in
                        let r = simd.sincos(x)
                        return r.sin + r.cos
                    }
                )

            case .sincospi:
                runWidthUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD8<Double>) in
                        let (s, c) = SIMDMath.sincospi(x)
                        return s + c
                    },
                    apple: { (x: SIMD8<Double>) in
                        let r = simd.sincospi(x)
                        return r.sin + r.cos
                    }
                )
            }
        }
    }
#endif
