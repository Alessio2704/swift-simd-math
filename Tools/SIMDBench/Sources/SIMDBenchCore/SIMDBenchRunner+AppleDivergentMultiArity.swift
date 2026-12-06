#if canImport(simd)
    import Foundation
    import SwiftSIMDMath
    public import SwiftSIMDMathTestSupport
    import simd

    extension SIMDBenchRunner {
        public static func runDivergentBinaryBenchmark(
            _ op: SIMDBinaryOperation,
            isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            let expT = SIMDBenchDivergentTables.expTable
            let bT = SIMDBenchDivergentTables.binaryBTable
            switch op {
            case .pow:
                return runBufferComparison(
                    label: op.rawValue, iters: 250_000, isQuick: isQuick,
                    aTable: SIMDBenchDivergentTables.powBaseTable, bTable: SIMDBenchDivergentTables.powExpTable,
                    swift: { SIMDMath.pow($0, $1) }, apple: { simd.pow($0, $1) })

            case .atan2:
                return runBufferComparison(
                    label: op.rawValue, iters: 500_000, isQuick: isQuick,
                    aTable: SIMDBenchDivergentTables.trigTable, bTable: bT,
                    swift: { SIMDMath.atan2($0, $1) }, apple: { simd.atan2($0, $1) })

            case .hypot:
                return runBufferComparison(
                    label: op.rawValue, iters: 1_000_000, isQuick: isQuick, aTable: expT, bTable: bT,
                    swift: { SIMDMath.hypot($0, $1) }, apple: { simd.hypot($0, $1) })

            case .min:
                return runBufferComparison(
                    label: op.rawValue, iters: 5_000_000, isQuick: isQuick, aTable: expT, bTable: bT,
                    swift: { a, b in SIMDMath.min(a, b) },
                    apple: { a, b in
                        SIMD8(lowHalf: simd.min(a.lowHalf, b.lowHalf), highHalf: simd.min(a.highHalf, b.highHalf))
                    })

            case .max:
                return runBufferComparison(
                    label: op.rawValue, iters: 5_000_000, isQuick: isQuick, aTable: expT, bTable: bT,
                    swift: { a, b in SIMDMath.max(a, b) },
                    apple: { a, b in
                        SIMD8(lowHalf: simd.max(a.lowHalf, b.lowHalf), highHalf: simd.max(a.highHalf, b.highHalf))
                    })

            case .minimum:
                return runBufferComparison(
                    label: op.rawValue, iters: 5_000_000, isQuick: isQuick, aTable: expT, bTable: bT,
                    swift: { a, b in SIMDMath.minimum(a, b) },
                    apple: { a, b in
                        SIMD8(lowHalf: simd.min(a.lowHalf, b.lowHalf), highHalf: simd.min(a.highHalf, b.highHalf))
                    })

            case .maximum:
                return runBufferComparison(
                    label: op.rawValue, iters: 5_000_000, isQuick: isQuick, aTable: expT, bTable: bT,
                    swift: { a, b in SIMDMath.maximum(a, b) },
                    apple: { a, b in
                        SIMD8(lowHalf: simd.max(a.lowHalf, b.lowHalf), highHalf: simd.max(a.highHalf, b.highHalf))
                    })

            case .step:
                return runBufferComparison(
                    label: op.rawValue, iters: 5_000_000, isQuick: isQuick, aTable: expT, bTable: bT,
                    swift: { x, edge in SIMDMath.step(x, edge: edge) },
                    apple: { x, edge in
                        SIMD8(
                            lowHalf: simd.step(x.lowHalf, edge: edge.lowHalf),
                            highHalf: simd.step(x.highHalf, edge: edge.highHalf))
                    })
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
                return runBufferComparison(
                    label: op.rawValue, iters: 5_000_000, isQuick: isQuick, aTable: expT, bTable: loT, cTable: hiT,
                    swift: { x, lo, hi in SIMDMath.clamp(x, min: lo, max: hi) },
                    apple: { x, lo, hi in
                        SIMD8(
                            lowHalf: simd.clamp(x.lowHalf, min: lo.lowHalf, max: hi.lowHalf),
                            highHalf: simd.clamp(x.highHalf, min: lo.highHalf, max: hi.highHalf))
                    })

            case .clampPropagating:
                return runBufferComparison(
                    label: op.rawValue, iters: 5_000_000, isQuick: isQuick, aTable: expT, bTable: loT, cTable: hiT,
                    swift: { x, lo, hi in SIMDMath.clampPropagating(x, min: lo, max: hi) },
                    apple: { x, lo, hi in
                        SIMD8(
                            lowHalf: simd.clamp(x.lowHalf, min: lo.lowHalf, max: hi.lowHalf),
                            highHalf: simd.clamp(x.highHalf, min: lo.highHalf, max: hi.highHalf))
                    })

            case .mix:
                return runBufferComparison(
                    label: op.rawValue, iters: 5_000_000, isQuick: isQuick,
                    aTable: expT, bTable: SIMDBenchDivergentTables.binaryBTable, cTable: tT,
                    swift: { a, b, t in SIMDMath.mix(a, b, t: t) },
                    apple: { a, b, t in
                        SIMD8(
                            lowHalf: simd.mix(a.lowHalf, b.lowHalf, t: t.lowHalf),
                            highHalf: simd.mix(a.highHalf, b.highHalf, t: t.highHalf))
                    })

            case .smoothstep:
                return runBufferComparison(
                    label: op.rawValue, iters: 2_000_000, isQuick: isQuick, aTable: expT, bTable: loT, cTable: hiT,
                    swift: { x, e0, e1 in SIMDMath.smoothstep(x, edge0: e0, edge1: e1) },
                    apple: { x, e0, e1 in
                        SIMD8(
                            lowHalf: simd.smoothstep(x.lowHalf, edge0: e0.lowHalf, edge1: e1.lowHalf),
                            highHalf: simd.smoothstep(x.highHalf, edge0: e0.highHalf, edge1: e1.highHalf))
                    })
            }
        }

        public static func runDivergentDualUnaryBenchmark(
            _ op: SIMDDualUnaryOperation,
            isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            let trigT = SIMDBenchDivergentTables.trigTable
            switch op {
            case .sincos:
                return runBufferComparison(
                    label: op.rawValue, iters: 500_000, isQuick: isQuick, table: trigT, maxInitAbsTol: 1.0e-13,
                    swift: { x in
                        let (s, c) = SIMDMath.sincos(x)
                        return s + c
                    },
                    apple: { x in
                        let r = simd.sincos(x)
                        return r.sin + r.cos
                    })

            case .sincospi:
                return runBufferComparison(
                    label: op.rawValue, iters: 500_000, isQuick: isQuick, table: trigT, maxInitAbsTol: 1.0e-13,
                    swift: { x in
                        let (s, c) = SIMDMath.sincospi(x)
                        return s + c
                    },
                    apple: { x in
                        let r = simd.sincospi(x)
                        return r.sin + r.cos
                    })
            }
        }
    }
#endif
