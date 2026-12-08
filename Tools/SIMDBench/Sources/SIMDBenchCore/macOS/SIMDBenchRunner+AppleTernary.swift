#if canImport(simd)
    import Foundation
    import SwiftSIMDMath
    public import SwiftSIMDMathTestSupport
    import simd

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
            case .lanes2: return runAppleTernary2(op, mode: mode, isQuick: isQuick)
            case .lanes4: return runAppleTernary4(op, mode: mode, isQuick: isQuick)
            case .lanes8: return runAppleTernary8(op, mode: mode, isQuick: isQuick)
            }
        }

        @inline(__always)
        private static func runAppleTernary2(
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
                _ r: (SIMD2<Double>, SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>
            ) -> SIMDBenchmarkOutcome {
                runWidthTernary(
                    WidthBenchSpec(n, mode: mode, iters: iters, isQuick: isQuick),
                    inputs: (expInput, b, c), tables: (expT, bT, cT), swift: s, apple: r
                )
            }
            return switch op {
            case .clamp: run({ SIMDMath.clamp($0, min: $1, max: $2) }, { simd.clamp($0, min: $1, max: $2) })

            case .clampPropagating:
                run({ SIMDMath.clampPropagating($0, min: $1, max: $2) }, { simd.clamp($0, min: $1, max: $2) })

            case .mix:
                run(
                    b: minMaxB, c: unitTurns, bT: SIMDBenchDivergentTables.binaryBTable, cT: tT,
                    { SIMDMath.mix($0, $1, t: $2) }, { simd.mix($0, $1, t: $2) }
                )

            case .smoothstep:
                run(
                    iters: 2_000_000,
                    { SIMDMath.smoothstep($0, edge0: $1, edge1: $2) },
                    { simd.smoothstep($0, edge0: $1, edge1: $2) }
                )
            }
        }

        @inline(__always)
        private static func runAppleTernary4(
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
                _ r: (SIMD4<Double>, SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>
            ) -> SIMDBenchmarkOutcome {
                runWidthTernary(
                    WidthBenchSpec(n, mode: mode, iters: iters, isQuick: isQuick),
                    inputs: (expInput, b, c), tables: (expT, bT, cT), swift: s, apple: r
                )
            }
            return switch op {
            case .clamp: run({ SIMDMath.clamp($0, min: $1, max: $2) }, { simd.clamp($0, min: $1, max: $2) })

            case .clampPropagating:
                run({ SIMDMath.clampPropagating($0, min: $1, max: $2) }, { simd.clamp($0, min: $1, max: $2) })

            case .mix:
                run(
                    b: minMaxB, c: unitTurns, bT: SIMDBenchDivergentTables.binaryBTable, cT: tT,
                    { SIMDMath.mix($0, $1, t: $2) }, { simd.mix($0, $1, t: $2) }
                )

            case .smoothstep:
                run(
                    iters: 2_000_000,
                    { SIMDMath.smoothstep($0, edge0: $1, edge1: $2) },
                    { simd.smoothstep($0, edge0: $1, edge1: $2) }
                )
            }
        }

        private static func runAppleTernary8(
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
                _ r: (SIMD8<Double>, SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>
            ) -> SIMDBenchmarkOutcome {
                runWidthTernary(
                    WidthBenchSpec(n, mode: mode, iters: iters, isQuick: isQuick),
                    inputs: (expInput, b, c), tables: (expT, bT, cT), swift: s, apple: r
                )
            }
            return switch op {
            case .clamp:
                run(
                    { SIMDMath.clamp($0, min: $1, max: $2) },
                    { x, l, h in
                        SIMD8(
                            lowHalf: simd.clamp(x.lowHalf, min: l.lowHalf, max: h.lowHalf),
                            highHalf: simd.clamp(x.highHalf, min: l.highHalf, max: h.highHalf)
                        )
                    }
                )

            case .clampPropagating:
                run(
                    { SIMDMath.clampPropagating($0, min: $1, max: $2) },
                    { x, l, h in
                        SIMD8(
                            lowHalf: simd.clamp(x.lowHalf, min: l.lowHalf, max: h.lowHalf),
                            highHalf: simd.clamp(x.highHalf, min: l.highHalf, max: h.highHalf)
                        )
                    }
                )

            case .mix:
                run(
                    b: minMaxB, c: unitTurns, bT: SIMDBenchDivergentTables.binaryBTable, cT: tT,
                    { SIMDMath.mix($0, $1, t: $2) },
                    { a, b, t in
                        SIMD8(
                            lowHalf: simd.mix(a.lowHalf, b.lowHalf, t: t.lowHalf),
                            highHalf: simd.mix(a.highHalf, b.highHalf, t: t.highHalf)
                        )
                    }
                )

            case .smoothstep:
                run(
                    iters: 2_000_000,
                    { SIMDMath.smoothstep($0, edge0: $1, edge1: $2) },
                    { x, e0, e1 in
                        SIMD8(
                            lowHalf: simd.smoothstep(x.lowHalf, edge0: e0.lowHalf, edge1: e1.lowHalf),
                            highHalf: simd.smoothstep(x.highHalf, edge0: e0.highHalf, edge1: e1.highHalf)
                        )
                    }
                )
            }
        }
    }
#endif
