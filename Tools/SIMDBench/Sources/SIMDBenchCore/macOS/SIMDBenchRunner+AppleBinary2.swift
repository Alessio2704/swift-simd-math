#if canImport(simd)
    import Foundation
    import SwiftSIMDMath
    import SwiftSIMDMathTestSupport
    import simd

    extension SIMDBenchRunner {
        @inline(never)
        static func runAppleBinary2(
            _ op: SIMDBinaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let n = op.rawValue
            let expT = SIMDBenchDivergentTables.expTable
            let bT = SIMDBenchDivergentTables.binaryBTable
            @inline(__always)
            func run(
                iters: Int = 5_000_000, a: SIMD8<Double> = expInput, b: SIMD8<Double> = minMaxB,
                aT: [SIMD8<Double>] = expT, bT: [SIMD8<Double>] = bT,
                _ s: (SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>,
                _ r: (SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>
            ) -> SIMDBenchmarkOutcome {
                let spec = WidthBenchSpec(n, mode: mode, iters: iters, isQuick: isQuick)
                if mode == .divergent {
                    return runWidthBinaryDivergent(spec, aTable: aT, bTable: bT, swift: s, apple: r)
                }
                return runWidthBinaryCoherent(spec, aInit: a, bInit: b, swift: s, apple: r)
            }
            return switch op {
            case .pow:
                run(
                    iters: 250_000, a: powBase, b: powExp,
                    aT: SIMDBenchDivergentTables.powBaseTable, bT: SIMDBenchDivergentTables.powExpTable,
                    { SIMDMath.pow($0, $1) }, { simd.pow($0, $1) }
                )

            case .atan2:
                benchAtan2(n, mode: mode, isQuick: isQuick)

            case .hypot: run(iters: 1_000_000, { SIMDMath.hypot($0, $1) }, { simd.hypot($0, $1) })
            case .min: run({ SIMDMath.min($0, $1) }, { simd.min($0, $1) })
            case .max: run({ SIMDMath.max($0, $1) }, { simd.max($0, $1) })
            case .minimum: run({ SIMDMath.minimum($0, $1) }, { simd.min($0, $1) })
            case .maximum: run({ SIMDMath.maximum($0, $1) }, { simd.max($0, $1) })
            case .step: run({ SIMDMath.step($0, edge: $1) }, { simd.step($0, edge: $1) })
            }
        }

        @inline(never)
        private static func benchAtan2(
            _ label: String, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let spec = WidthBenchSpec(label, mode: mode, iters: 500_000, isQuick: isQuick)
            if mode == .divergent {
                return runWidthBinaryDivergent(
                    spec, aTable: SIMDBenchDivergentTables.trigTable, bTable: SIMDBenchDivergentTables.binaryBTable,
                    swift: { (a: SIMD2<Double>, b: SIMD2<Double>) in SIMDMath.atan2(a, b) },
                    apple: { (a: SIMD2<Double>, b: SIMD2<Double>) in simd.atan2(a, b) }
                )
            }
            return runWidthBinaryCoherent(
                spec, aInit: trigInput, bInit: minMaxB,
                swift: { (a: SIMD2<Double>, b: SIMD2<Double>) in SIMDMath.atan2(a, b) },
                apple: { (a: SIMD2<Double>, b: SIMD2<Double>) in simd.atan2(a, b) }
            )
        }
    }
#endif
