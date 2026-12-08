#if canImport(simd)
    import Foundation
    import SwiftSIMDMath
    public import SwiftSIMDMathTestSupport
    import simd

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
            case .lanes2: return runAppleBinary2(op, mode: mode, isQuick: isQuick)
            case .lanes4: return runAppleBinary4(op, mode: mode, isQuick: isQuick)
            case .lanes8: return runAppleBinary8(op, mode: mode, isQuick: isQuick)
            }
        }

        @inline(__always)
        private static func runAppleBinary8(
            _ op: SIMDBinaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let n = op.rawValue
            let expT = SIMDBenchDivergentTables.expTable
            let bT = SIMDBenchDivergentTables.binaryBTable
            @inline(__always)
            func run(
                iters: Int = 5_000_000, a: SIMD8<Double> = expInput, b: SIMD8<Double> = minMaxB,
                aT: [SIMD8<Double>] = expT, bT: [SIMD8<Double>] = bT,
                _ s: (SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>,
                _ r: (SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>
            ) -> SIMDBenchmarkOutcome {
                runWidthBinary(
                    WidthBenchSpec(n, mode: mode, iters: iters, isQuick: isQuick),
                    aInit: a, bInit: b, aTable: aT, bTable: bT, swift: s, apple: r
                )
            }
            return switch op {
            case .pow:
                run(
                    iters: 250_000, a: powBase, b: powExp,
                    aT: SIMDBenchDivergentTables.powBaseTable, bT: SIMDBenchDivergentTables.powExpTable,
                    { SIMDMath.pow($0, $1) }, { simd.pow($0, $1) }
                )

            case .atan2:
                run(
                    iters: 500_000, a: trigInput, aT: SIMDBenchDivergentTables.trigTable,
                    { SIMDMath.atan2($0, $1) }, { simd.atan2($0, $1) }
                )

            case .hypot: run(iters: 1_000_000, { SIMDMath.hypot($0, $1) }, { simd.hypot($0, $1) })

            case .min:
                run(
                    { SIMDMath.min($0, $1) },
                    { a, b in SIMD8(lowHalf: simd.min(a.lowHalf, b.lowHalf), highHalf: simd.min(a.highHalf, b.highHalf))
                    }
                )

            case .max:
                run(
                    { SIMDMath.max($0, $1) },
                    { a, b in SIMD8(lowHalf: simd.max(a.lowHalf, b.lowHalf), highHalf: simd.max(a.highHalf, b.highHalf))
                    }
                )

            case .minimum:
                run(
                    { SIMDMath.minimum($0, $1) },
                    { a, b in SIMD8(lowHalf: simd.min(a.lowHalf, b.lowHalf), highHalf: simd.min(a.highHalf, b.highHalf))
                    }
                )

            case .maximum:
                run(
                    { SIMDMath.maximum($0, $1) },
                    { a, b in SIMD8(lowHalf: simd.max(a.lowHalf, b.lowHalf), highHalf: simd.max(a.highHalf, b.highHalf))
                    }
                )

            case .step:
                run(
                    { SIMDMath.step($0, edge: $1) },
                    { x, edge in
                        SIMD8(
                            lowHalf: simd.step(x.lowHalf, edge: edge.lowHalf),
                            highHalf: simd.step(x.highHalf, edge: edge.highHalf)
                        )
                    }
                )
            }
        }
    }
#endif
